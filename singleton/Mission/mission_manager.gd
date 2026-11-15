extends Node
## Story progression: Chapter -> Beat -> Objective, backed by res://data/story.tres.
##
## The tree is data (Resources), not code, so adding a chapter is an Inspector edit.
## Note that res:// content is packed into the APK either way — any content change
## still needs a re-export. Resources are for authoring, not deployment: typed
## fields, no syntax to get wrong, editable without hand-writing JSON.
##
## Two behaviours worth knowing:
##
## 1. Objectives are ORDER-FREE. report_progress() searches every objective in the
##    current chapter, not just the one the player is "supposed" to be on. Walking
##    up to Nilam before examining the well records `well` instead of discarding
##    it — the old code dropped such calls, and because the interactable also set
##    interact_once, the object could never fire again. That was a softlock.
##
## 2. The CURRENT BEAT is derived, never stored: it is the first Beat in order that
##    still has an unsatisfied required objective. Nothing has to be kept in step,
##    so a loaded save cannot disagree with itself.
##
## Persistence is local (user://progress.cfg). No Firebase here — this node stays
## offline-safe and testable. Mirror it to Firestore from a connector once the
## `progress` collection has rules.
signal mission_updated(mission, current)      # kept: game_ui.gd listens to this
signal chapter_completed(chapter)
signal all_missions_completed

signal beat_started(beat)
signal beat_completed(beat)
signal objective_completed(objective)
signal flags_changed
## Emitted whenever something worth persisting changed. Saves are coalesced.
signal progress_changed

## Fixed path, not an @export: an autoload has no Inspector, so nothing could ever
## fill an export in.
const STORY_PATH := "res://data/story.tres"

const SAVE_PATH := "user://progress.cfg"
const SAVE_SECTION := "progress"

## Bumped whenever the story tree changes shape. A save written by an older
## version is discarded instead of being reinterpreted against a different
## chapter — that mismatch is what "corrupt save" actually looks like.
##
## 3: per-chapter saves (chapters map) + per-chapter stats (best %, timestamps,
##    playtime). 2 and earlier were a single flat chapter.
const SAVE_VERSION := 3

## Array[StoryChapter] from story.tres.
var chapters: Array = []
## Named booleans: "intro_seen", "in_melaka", "seen:/root/...".
var flags: Dictionary = {}

## Per-chapter bookkeeping that is not part of the story tree: best result, when
## it was started/finished, and time played. Keyed by chapter id.
##   { best_percent, started_at, last_played_at, completed_at, play_seconds }
var chapter_stats: Dictionary = {}

## The account that owns `user://progress.cfg` on this device, or "" when nobody
## who has ever signed in wrote it. Local only — it is *not* part of the pushed
## document, so one student's chapter can never be merged into another's.
var save_owner: String = ""

var _save_queued: bool = false
## Wall-clock anchor for playtime, 0 when not playing.
var _play_started_ms: int = 0
## Set once the tree is built, so autosave during load cannot write garbage.
var _ready_ok: bool = false
## Beats/chapters already announced, so completion signals fire exactly once.
var _announced: Dictionary = {}


func _ready() -> void:
	chapters = load_story()
	load_progress()
	_ready_ok = true
	_refresh_signals()


## Reads the story resource. Returns [] and warns rather than crashing: a project
## with a missing story.tres should still boot to the main menu.
func load_story() -> Array:
	if not ResourceLoader.exists(STORY_PATH):
		push_error("MissionManager: %s is missing" % STORY_PATH)
		return []
	var book := load(STORY_PATH) as StoryBook
	if book == null:
		push_error("MissionManager: %s is not a StoryBook" % STORY_PATH)
		return []
	return book.chapters


func _notification(what: int) -> void:
	# Android can kill the process without warning; write on the way out.
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		stop_play_session()
		save_progress()


# ---------------------------------------------------------------- current state

func is_finished() -> bool:
	return get_current_chapter() == null


func get_current_chapter():
	for c in chapters:
		if not c.is_complete():
			return c
	return null


func get_current_beat():
	var chapter = get_current_chapter()
	if chapter == null:
		return null
	return chapter.next_beat()


func chapter_by_id(chapter_id: String):
	for c in chapters:
		if c != null and c.id == chapter_id:
			return c
	return null


## Called by a chapter scene on entry. A finished chapter starts over, so
## re-entering it replays the story instead of dropping the player at the end
## with every trigger already used up.
## Returns true when the chapter was reset.
func begin_chapter(chapter_id: String) -> bool:
	var chapter = chapter_by_id(chapter_id)
	if chapter == null:
		return false

	# Record the first entry even when there is nothing to reset.
	var stats := ensure_stats(chapter.id)
	if int(stats.started_at) == 0:
		stats.started_at = int(Time.get_unix_time_from_system())
	stats.last_played_at = int(Time.get_unix_time_from_system())

	if not chapter.is_complete():
		return false
	restart_chapter(chapter_id)
	return true


## Wipes one chapter's objectives and its `reset_flags`, leaving other chapters
## alone. Use this for a "Replay chapter" button.
func restart_chapter(chapter_id: String) -> void:
	var chapter = chapter_by_id(chapter_id)
	if chapter == null:
		return

	# Capture the finished result BEFORE zeroing, so the report keeps it.
	var stats := ensure_stats(chapter.id)
	stats.best_percent = maxi(int(stats.best_percent), chapter.percent())
	if chapter.is_complete() and int(stats.completed_at) == 0:
		stats.completed_at = int(Time.get_unix_time_from_system())

	for objective in chapter.all_objectives():
		objective.have = 0

	# Triggers remember "already seen" by flag, so a replay must forget them or
	# every conversation would stay silent.
	for flag_name in chapter.reset_flags:
		flags.erase(flag_name)

	# Rebuild the announcement set: this chapter can fire completions again.
	_announced.clear()
	for c in chapters:
		for b in c.beats:
			if b.is_complete():
				_announced[b.id] = true
		if c.is_complete():
			_announced[c.id] = true

	flags_changed.emit()
	_refresh_signals()
	_queue_save()


## Kept for game_ui.gd, which only needs "what am I doing now".
## Returns the next unsatisfied required objective, or null.
func get_current():
	var beat = get_current_beat()
	if beat == null:
		return null
	return beat.next_objective()


func get_chapter_title() -> String:
	var chapter = get_current_chapter()
	if chapter == null:
		return ""
	var index: int = chapters.find(chapter) + 1
	return "Chapter %d: %s" % [index, chapter.title]


func get_beat_title() -> String:
	var beat = get_current_beat()
	return beat.title if beat != null else ""


## HUD line: the next thing to do, with a counter when it needs more than one.
func get_objective_text() -> String:
	var objective = get_current()
	if objective == null:
		return "All chapters complete!"
	if objective.required_amount <= 1:
		return objective.text
	return "%s (%d/%d)" % [objective.text, objective.have, objective.required_amount]


## Where the player would resume. While a chapter is in progress this is the
## current chapter/beat; once everything is finished it falls back to the LAST
## chapter and beat, so the save file still records a meaningful location instead
## of empty strings.
func _resume_beat():
	var beat = get_current_beat()
	if beat != null:
		return beat
	if chapters.is_empty():
		return null
	var chapter = chapters[-1]
	if chapter.beats.is_empty():
		return null
	return chapter.beats[-1]


func _resume_chapter():
	var chapter = get_current_chapter()
	if chapter != null:
		return chapter
	if chapters.is_empty():
		return null
	return chapters[-1]


## Where the chapter scene should put the player on resume.
func get_resume_marker() -> String:
	var beat = _resume_beat()
	return beat.resume_marker if beat != null else ""


## "" or "melaka" — the chapter scene decides what to do with it.
func get_resume_env() -> String:
	var beat = _resume_beat()
	return beat.resume_env if beat != null else ""


# ---------------------------------------------------------------- progress

## Records progress against `target_id`. Order-free: any objective in the current
## chapter matches, including ones that belong to a later Beat.
func report_progress(target_id: String, amount: int = 1) -> void:
	if target_id == "":
		return
	var chapter = get_current_chapter()
	if chapter == null:
		return

	var touched := false
	for objective in chapter.all_objectives():
		if objective.target_id != target_id:
			continue
		if objective.is_satisfied():
			continue
		objective.have = mini(objective.have + amount, objective.required_amount)
		touched = true
		mission_updated.emit(objective, objective.have)
		if objective.is_satisfied():
			objective_completed.emit(objective)
		break                       # one objective per target; ids must be unique

	if not touched:
		# Unknown target, or already satisfied. Silent on purpose: dialogue can
		# call report_progress() on every replay without spamming the log.
		return

	_after_change(chapter)


## Called after any progress edit: refresh the chapter's stats, emit the right
## completion signals, then save.
##
## `reported` is the chapter the change happened in, captured before the change
## could complete it — `get_current_chapter()` has already moved on to the next
## chapter by then.
func _after_change(reported = null) -> void:
	var chapter = get_current_chapter()

	if chapter != null:
		for b in chapter.beats:
			if b.is_complete() and not _announced.has(b.id):
				_announced[b.id] = true
				beat_completed.emit(b)

	if chapter != null and chapter.is_complete() and not _announced.has(chapter.id):
		_announced[chapter.id] = true
		chapter_completed.emit(chapter)
		if chapters.all(func(c): return c.is_complete()):
			all_missions_completed.emit()

	_touch_chapter_stats(reported)
	_refresh_signals()
	_queue_save()


func _refresh_signals() -> void:
	beat_started.emit(get_current_beat())
	mission_updated.emit(get_current_beat(), 0)


# ---------------------------------------------------------------- flags
# Named booleans that outlive a scene. Replaces the in-memory `interacted` var,
# so re-entering a chapter does not replay dialogue the player already saw.

func has_flag(flag_name: String) -> bool:
	return flags.get(flag_name, false) == true


func set_flag(flag_name: String, value: bool = true) -> void:
	if flag_name == "":
		return
	if flags.get(flag_name, false) == value:
		return
	flags[flag_name] = value
	flags_changed.emit()
	_queue_save()


func clear_flag(flag_name: String) -> void:
	if not flags.has(flag_name):
		return
	flags.erase(flag_name)
	flags_changed.emit()
	_queue_save()


# ---------------------------------------------------------------- save / load

## Shape written to disk AND pushed to Firestore.
##
## Ids, not indices, and keyed per chapter so adding chapter 2 cannot disturb
## chapter 1's saved progress.
func get_save_data() -> Dictionary:
	return {
		"schema": SAVE_VERSION,
		"updated_at": int(Time.get_unix_time_from_system()),
		"flags": flags.duplicate(),
		"chapters": _chapters_save_dict(),
	}


## Raw, mergeable per-chapter data: objective counts plus the stats block.
func _chapters_save_dict() -> Dictionary:
	var out := {}
	for c in chapters:
		if c == null:
			continue
		var objectives := {}
		for o in c.all_objectives():
			if o.have > 0:
				objectives[o.id] = o.have
		var stats := ensure_stats(c.id)
		out[c.id] = {
			"objectives": objectives,
			"best_percent": int(stats.best_percent),
			"started_at": int(stats.started_at),
			"last_played_at": int(stats.last_played_at),
			"completed_at": int(stats.completed_at),
			"play_seconds": int(stats.play_seconds),
		}
	return out


## Everything the website and the progress report need, in one read: derived
## values (titles, totals) are included so the site does not need story.tres.
func get_report_data() -> Dictionary:
	var out := {}
	var percent_sum := 0
	for c in chapters:
		if c == null:
			continue
		var stats := ensure_stats(c.id)
		var beat = c.next_beat()
		var objectives := {}
		for o in c.all_objectives():
			if o.have > 0:
				objectives[o.id] = o.have
		out[c.id] = {
			# display
			"title": c.title,
			"percent": c.percent(),
			"best_percent": int(stats.best_percent),
			"beats_done": c.done_count(),
			"beats_total": c.beats.size(),
			"objectives_done": c.done_objectives(),
			"objectives_total": c.total_objectives(),
			"current_beat": beat.id if beat != null else "",
			"current_beat_title": beat.title if beat != null else "",
			"started_at": int(stats.started_at),
			"last_played_at": int(stats.last_played_at),
			"completed_at": int(stats.completed_at),
			"play_seconds": int(stats.play_seconds),
			# mergeable
			"objectives": objectives,
		}
		percent_sum += int(stats.best_percent)

	return {
		"schema": SAVE_VERSION,
		"updated_at": int(Time.get_unix_time_from_system()),
		# Mean of the per-chapter bests, rounded rather than truncated.
		"total_percent": roundi(float(percent_sum) / float(maxi(chapters.size(), 1))),
		"flags": flags.duplicate(),
		"chapters": out,
	}


func load_save_data(data: Dictionary) -> void:
	# Progress is keyed by id, so reordering beats cannot mis-place a save. This is
	# why ids matter: renaming one silently orphans that objective's progress.
	var saved_chapters: Dictionary = data.get("chapters", {})
	chapter_stats = {}

	for c in chapters:
		if c == null:
			continue
		var entry: Dictionary = saved_chapters.get(c.id, {})
		var stored: Dictionary = entry.get("objectives", {})
		for o in c.all_objectives():
			o.have = clampi(int(stored.get(o.id, 0)), 0, o.required_amount)

		chapter_stats[c.id] = {
			"best_percent": int(entry.get("best_percent", c.percent())),
			"started_at": int(entry.get("started_at", 0)),
			"last_played_at": int(entry.get("last_played_at", 0)),
			"completed_at": int(entry.get("completed_at", 0)),
			"play_seconds": int(entry.get("play_seconds", 0)),
		}

	flags = {}
	var stored_flags: Dictionary = data.get("flags", {})
	for key in stored_flags:
		flags[str(key)] = stored_flags[key] == true

	# Mark what is already finished so completion signals do not re-fire.
	_announced.clear()
	for c in chapters:
		for b in c.beats:
			if b.is_complete():
				_announced[b.id] = true
		if c.is_complete():
			_announced[c.id] = true

	_touch_chapter_stats()
	_refresh_signals()
	progress_changed.emit()


func save_progress() -> void:
	if not _ready_ok:
		return
	flip_play_time()
	var data := get_save_data()
	var cfg := ConfigFile.new()
	cfg.set_value(SAVE_SECTION, "schema", data["schema"])
	cfg.set_value(SAVE_SECTION, "owner", save_owner)
	cfg.set_value(SAVE_SECTION, "updated_at", data["updated_at"])
	cfg.set_value(SAVE_SECTION, "flags", data["flags"])
	cfg.set_value(SAVE_SECTION, "chapters", data["chapters"])
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("MissionManager: could not save progress (%d)" % err)


func load_progress() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false

	# A save from a different story layout cannot be trusted: the objective ids
	# and beat markers may no longer mean the same thing. Throw it away.
	var version := int(cfg.get_value(SAVE_SECTION, "schema", -1))
	if version != SAVE_VERSION:
		push_warning("MissionManager: discarding save version %d (current %d)" % [version, SAVE_VERSION])
		wipe_save_file()
		return false

	save_owner = String(cfg.get_value(SAVE_SECTION, "owner", ""))
	load_save_data({
		"chapters": cfg.get_value(SAVE_SECTION, "chapters", {}),
		"flags": cfg.get_value(SAVE_SECTION, "flags", {}),
	})
	return true


# ---------------------------------------------------------------- chapter stats

## The stats block for one chapter, created on first use.
func ensure_stats(chapter_id: String) -> Dictionary:
	if not chapter_stats.has(chapter_id):
		chapter_stats[chapter_id] = {
			"best_percent": 0,
			"started_at": 0,
			"last_played_at": 0,
			"completed_at": 0,
			"play_seconds": 0,
		}
	return chapter_stats[chapter_id]


## Refreshes best % / completed timestamp after any progress change. Best is
## monotonic on purpose: replaying a chapter must not lower the report.
##
## `chapter_or_id` names the chapter the change belongs to — a StoryChapter or
## its id. Without it this falls back to the current chapter (or the last one
## once everything is finished).
func _touch_chapter_stats(chapter_or_id = "") -> void:
	var chapter = null
	if chapter_or_id is StoryChapter:
		chapter = chapter_or_id
	elif String(chapter_or_id) != "":
		chapter = chapter_by_id(String(chapter_or_id))
	else:
		chapter = get_current_chapter()
	if chapter == null:
		# Everything is finished: keep the last chapter's stats fresh instead.
		chapter = _resume_chapter()
	if chapter == null:
		return

	var stats := ensure_stats(chapter.id)
	var now := int(Time.get_unix_time_from_system())
	if int(stats.started_at) == 0:
		stats.started_at = now
	stats.last_played_at = now
	stats.best_percent = maxi(int(stats.best_percent), chapter.percent())
	if chapter.is_complete() and int(stats.completed_at) == 0:
		stats.completed_at = now


# ---------------------------------------------------------------- playtime
# Wall-clock deltas, flushed on every save and on pause/close, so a long session
# is not lost if Android kills the process.

func start_play_session() -> void:
	if _play_started_ms == 0:
		_play_started_ms = Time.get_ticks_msec()


## Adds the time since the last anchor to the current chapter and re-anchors.
func flip_play_time() -> void:
	if _play_started_ms == 0:
		return
	var elapsed := Time.get_ticks_msec() - _play_started_ms
	_play_started_ms = Time.get_ticks_msec()
	if elapsed <= 0:
		return
	var chapter = get_current_chapter()
	if chapter == null:
		chapter = _resume_chapter()
	if chapter == null:
		return
	var stats := ensure_stats(chapter.id)
	stats.play_seconds = int(stats.play_seconds) + int(elapsed / 1000.0)


func stop_play_session() -> void:
	flip_play_time()
	_play_started_ms = 0


## Deletes user://progress.cfg and nothing else.
func wipe_save_file() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


# ---------------------------------------------------------------- account owner
# `user://progress.cfg` is per *device*, not per account. Without this, the second
# student to sign in on a shared phone would inherit the first one's chapter — and
# worse, it would be pushed into their cloud document.

## Stamps the save as belonging to `uid` and persists that immediately.
func take_ownership(uid: String) -> void:
	if uid == "" or save_owner == uid:
		return
	save_owner = uid
	save_progress()


## Throws away whatever is on this device and starts `uid` clean. Used when a
## different account signs in than the one that wrote the file.
func discard_for_new_account(uid: String) -> void:
	wipe_save_file()
	_clear_progress_in_memory()
	save_owner = uid
	save_progress()
	_refresh_signals()
	progress_changed.emit()


func _clear_progress_in_memory() -> void:
	for c in chapters:
		for o in c.all_objectives():
			o.have = 0
	flags.clear()
	chapter_stats.clear()
	_announced.clear()
	_play_started_ms = 0


## True when there is real progress on disk for this chapter. The chapter card
## uses it to decide whether to ask "continue or start over".
func has_save_for(chapter_id: String) -> bool:
	var chapter = chapter_by_id(chapter_id)
	if chapter == null or not FileAccess.file_exists(SAVE_PATH):
		return false
	for objective in chapter.all_objectives():
		if objective.have > 0:
			return true
	for flag_name in chapter.reset_flags:
		if flags.get(flag_name, false) == true:
			return true
	return chapter.is_complete()


## Coalesces multiple changes in one frame into a single write.
func _queue_save() -> void:
	progress_changed.emit()
	if _save_queued:
		return
	_save_queued = true
	_flush_save.call_deferred()


func _flush_save() -> void:
	_save_queued = false
	save_progress()


## Wipes progress and deletes the save file. `reset()` kept as the old name.
func reset_progress() -> void:
	wipe_save_file()
	for c in chapters:
		for o in c.all_objectives():
			o.have = 0
	flags.clear()
	chapter_stats.clear()
	_play_started_ms = 0
	_announced.clear()
	save_owner = ""
	_refresh_signals()
	progress_changed.emit()


func reset() -> void:
	reset_progress()


# ---------------------------------------------------------------- reporting
# Used by the chapter select cards and any future teacher view.

func get_chapter_progress(chapter_id: String) -> Dictionary:
	for c in chapters:
		if c.id != chapter_id:
			continue
		var stats := ensure_stats(c.id)
		return {
			"done": c.done_count(),
			"total": c.beats.size(),
			"percent": c.percent(),
			"best_percent": int(stats.best_percent),
			"complete": c.is_complete(),
			"started": c.percent() > 0 or int(stats.best_percent) > 0,
			# A finished chapter being played again: the card can say so instead of
			# pretending the student never finished it.
			"replaying": not c.is_complete() and int(stats.completed_at) > 0,
			"completed_at": int(stats.completed_at),
			"last_played_at": int(stats.last_played_at),
			"play_seconds": int(stats.play_seconds),
		}
	return {
		"done": 0, "total": 0, "percent": 0, "best_percent": 0,
		"complete": false, "started": false, "replaying": false,
		"completed_at": 0, "last_played_at": 0, "play_seconds": 0,
	}
