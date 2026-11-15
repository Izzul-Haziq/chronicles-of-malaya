extends Node

## Mirrors MissionManager's progress into Firestore (`progress/{uid}`).
##
## Deliberately separate from MissionManager, which stays offline-safe and
## testable: nothing here runs unless a student is signed in and online.
##
## Conflict policy is **merge by max**, not "newest wins". Progress only ever
## goes up per objective, so taking the larger count per objective can never lose
## work, and it needs no trustworthy clock (a phone's clock is not one).

signal pushed(ok: bool)

## How long to wait after a change before writing, so a burst of objectives in
## one conversation becomes a single document write.
const PUSH_DEBOUNCE := 5.0

var _dirty: bool = false
var _since_change: float = 0.0
var _busy: bool = false


func _ready() -> void:
	MissionManager.progress_changed.connect(_on_progress_changed)
	# pull_userdata() emits this once the student is signed in and has a uid.
	FirebaseManager.Log_in_success.connect(_on_login)


func _process(delta: float) -> void:
	if not _dirty or _busy:
		return
	if FirebaseManager.uid == "":
		# Signed out: nothing to sync to. `_on_login` pushes once there is a uid,
		# so there is no reason to count down (or retry) before then.
		return
	_since_change += delta
	if _since_change < PUSH_DEBOUNCE:
		return
	_since_change = 0.0
	await push_now()


func _on_progress_changed() -> void:
	_dirty = true


func _on_login() -> void:
	# Fresh sign-in: remote may have progress this device has never seen.
	await sync_on_login()


# ---------------------------------------------------------------- public API

## Pulls the cloud document, merges it into the local save, and pushes the union
## back. Safe to call when offline (it just fails).
func sync_on_login() -> void:
	var me := FirebaseManager.uid
	if me == "":
		return

	var remote: Dictionary = await FirebaseManager.pull_progress()

	# The save file on this device may belong to a different student. Never merge
	# across accounts: that would hand one student's chapter to another and then
	# write it into their cloud document.
	if account_action(MissionManager.save_owner, me, not remote.is_empty()) == "discard":
		MissionManager.discard_for_new_account(me)
		if not remote.is_empty():
			MissionManager.load_save_data(remote)
		await push_now()
		return

	# Same account, or a device that only ever played offline: keep the local
	# progress and merge it with the cloud copy.
	MissionManager.take_ownership(me)
	if not remote.is_empty():
		MissionManager.load_save_data(merge(MissionManager.get_save_data(), remote))
	await push_now()


## What to do with the save on this device when `signing_in_uid` signs in.
##
##   "keep"    — it is theirs, or nobody's and the cloud has nothing to lose
##   "discard" — it belongs to someone else; the cloud copy wins
##
## Pure, so the rule can be tested without Firestore.
static func account_action(owner_uid: String, signing_in_uid: String, remote_exists: bool) -> String:
	if signing_in_uid == "":
		return "keep"
	if owner_uid == signing_in_uid:
		return "keep"
	# Unstamped: a device that played before ever signing in. Adopt that progress
	# only when the account has no cloud copy yet — otherwise the cloud copy is
	# authoritative and the local file is leftovers from whoever used the phone.
	if owner_uid == "":
		return "discard" if remote_exists else "keep"
	return "discard"


## Sends the current progress. Returns true when Firestore accepted it.
func push_now() -> bool:
	if _busy or FirebaseManager.uid == "":
		return false
	_busy = true
	var payload: Dictionary = MissionManager.get_report_data()
	var ok: bool = await FirebaseManager.push_progress(payload)
	_busy = false
	# A failed push stays dirty, so _process retries once the network is back.
	_dirty = not ok
	if ok:
		_since_change = 0.0
	pushed.emit(ok)
	return ok


# ---------------------------------------------------------------- merge

## Pure: combines two save documents and returns a new one.
##
## Only the mergeable fields are handled here (objective counts, flags, stats).
## Display values such as percent and titles are recomputed by MissionManager
## after `load_save_data()`, so this never has to know the story tree.
static func merge(local: Dictionary, remote: Dictionary) -> Dictionary:
	if remote.is_empty():
		return local.duplicate(true)
	if local.is_empty():
		return remote.duplicate(true)

	var out := {
		"schema": int(local.get("schema", remote.get("schema", 0))),
		"updated_at": maxi(int(local.get("updated_at", 0)), int(remote.get("updated_at", 0))),
		"flags": {},
		"chapters": {},
	}

	out.flags = _merge_flags(local.get("flags", {}), remote.get("flags", {}))
	out.chapters = _merge_chapters(local.get("chapters", {}), remote.get("chapters", {}))
	return out


static func _merge_flags(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for key in a:
		out[key] = a[key] == true
	for key in b:
		# True wins: a flag means "this happened", which is monotonic.
		out[key] = out.get(key, false) == true or b[key] == true
	return out


static func _merge_chapters(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	var ids := {}
	for id in a:
		ids[id] = true
	for id in b:
		ids[id] = true

	for id in ids:
		var la: Dictionary = a.get(id, {})
		var rb: Dictionary = b.get(id, {})
		if la.is_empty() or rb.is_empty():
			out[id] = (la if rb.is_empty() else rb).duplicate(true)
			continue

		out[id] = {
			"objectives": _merge_objectives(la.get("objectives", {}), rb.get("objectives", {})),
			"best_percent": maxi(int(la.get("best_percent", 0)), int(rb.get("best_percent", 0))),
			# Earliest non-zero: when they actually started / first finished.
			"started_at": _earliest(la.get("started_at", 0), rb.get("started_at", 0)),
			"completed_at": _earliest(la.get("completed_at", 0), rb.get("completed_at", 0)),
			# Latest: the most recent time either device was played.
			"last_played_at": maxi(int(la.get("last_played_at", 0)), int(rb.get("last_played_at", 0))),
			# Max, not sum: summing would double-count every re-sync.
			"play_seconds": maxi(int(la.get("play_seconds", 0)), int(rb.get("play_seconds", 0))),
		}
	return out


static func _merge_objectives(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for id in a:
		out[id] = int(a[id])
	for id in b:
		out[id] = maxi(int(out.get(id, 0)), int(b[id]))
	return out


## The earliest non-zero timestamp, or 0 when both are unset.
static func _earliest(a: Variant, b: Variant) -> int:
	var ia := int(a)
	var ib := int(b)
	if ia == 0:
		return ib
	if ib == 0:
		return ia
	return mini(ia, ib)
