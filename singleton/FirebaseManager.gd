extends Node

# ---------------------------------------------------------------- SIGNALS
signal Data_Updated
signal SignUp_Data
signal Log_in_success
signal code_updated

# ---------------------------------------------------------------- STATE
var UserData : Dictionary

var userAuthExist : bool = false

# Role is the account type: 0 student, 1 teacher, 2 academic coordinator,
# 3 admin. Anything else — missing, unreadable, or a value this build does not
# know — is ROLE_UNKNOWN and must never be treated as a student.
const ROLE_STUDENT := 0
const ROLE_TEACHER := 1
const ROLE_COORDINATOR := 2
const ROLE_ADMIN := 3
const ROLE_UNKNOWN := -1

# Parsed user data — initialised so clear_parsed_data() can never crash.
var Role : int = ROLE_UNKNOWN
var Username : String = ""
var Email : String = ""
var Register_Time : Dictionary[String, int] = {}
var uid : String = ""
var TeacherID : Array = []

var Current_Join_Code : String = ""

## Where the current Role came from: "server" (read this session), "cache" (last
## verified role, restored while offline) or "" (unknown — nothing has resolved).
## The game may only be played when Role == 0, so an unknown account is stopped
## rather than assumed to be a student.
var RoleSource : String = ""
## True when users/{uid} was actually read this session.
var ProfileKnown : bool = false

const ROLE_CACHE_PATH := "user://account_role.cfg"
const ROLE_CACHE_SECTION := "account"

# Cached crypto instance — one allocation for the whole session.
var _crypto := Crypto.new()

var _doc_cache : Dictionary = {}   # doc_id -> FirestoreDocument

# NOTE: This flag is not per-query. It's safe only because the current codebase
# runs one query at a time. If you ever add concurrent queries, replace this
# with a per-query error trap (connect + disconnect Firebase.Firestore.error
# around each query, using a bound Callable to capture a local flag).
var _last_query_failed : bool = false

func _ready() -> void:
	Firebase.Auth.login_succeeded.connect(pull_userdata)
	SignUp_Data.connect(pull_userdata)
	Firebase.Firestore.error.connect(_on_firestore_error)      # ← ADD THIS LINE
	if Firebase.Auth.check_auth_file():
		userAuthExist = true
		LoadingOverlay.Authenticationing.emit(true)
		print("Auth file exist")
	else:
		print("Auth file not found")
	VersionChecker.check()

func _on_firestore_error(err) -> void:
	_last_query_failed = true
	printerr("=== FIRESTORE ERROR ===")
	printerr(err)
	var a = Firebase.Firestore.auth
	var id_masked = "<none>"
	if a is Dictionary and a.get("idtoken") is String:
		id_masked = str(a.idtoken).substr(0, 8) + "…"
	printerr("Firestore.auth idtoken: ", id_masked)
	printerr("Auth.auth.localid: ", Firebase.Auth.auth.get("localid") if Firebase.Auth.auth else "<none>")
	printerr("=======================")

# ---------------------------------------------------------------- AUTH
var _userdata_loaded: bool = false
func pull_userdata(_auths = null) -> void:
	if _userdata_loaded:
		return
	# Wait for version check to resolve if it hasn't yet
	if not VersionChecker.resolved:
		await VersionChecker.version_resolved

	# If version is blocked (maintenance / forced update / below minimum),
	# do NOT touch Firestore. The auth menu will show the block UI.
	if VersionChecker.blocked:
		push_warning("pull_userdata: version blocked — skipping Firestore read")
		LoadingOverlay.Authenticationing.emit(false)
		LoadingOverlay.FetchingSending_data.emit(false)
		return
	
	_doc_cache.clear()
	_ensure_firestore_auth()
	_userdata_loaded = true
	LoadingOverlay.Authenticationing.emit(false)
	LoadingOverlay.FetchingSending_data.emit(true)

	var auth = Firebase.Auth.auth
	if auth == null or not auth.localid:
		push_error("pull_userdata: not authenticated")
		LoadingOverlay.FetchingSending_data.emit(false)
		return

	uid = auth.localid
	# Restore the last verified role immediately so the menu can route without
	# waiting for the network. The read below overwrites it when it succeeds.
	_load_role_cache()
	Log_in_success.emit()

	# Retry with backoff (0.25s, 0.5s, 1s, 2s) — 4 attempts max
	var document = null
	for attempt in 4:
		document = await _get_data("users", uid)
		if document is FirestoreDocument:
			break
		var delay := 0.25 * pow(2, attempt)
		await get_tree().create_timer(delay).timeout
		print("pull data retry %d (%.2fs)" % [attempt + 1, delay])

	if document is FirestoreDocument:
		for key in document.keys():
			UserData[key] = document.get_value(key)
		ProfileKnown = true
		RoleSource = "server"
		print(UserData)
		parse_data(UserData)
	else:
		# Offline, or the profile could not be read. Do NOT parse the empty
		# dictionary: that would set Role = ROLE_UNKNOWN and discard the last verified role,
		# which is the only thing that can tell a teacher from a student offline.
		push_error("pull_userdata: no user document for uid %s" % uid)
		ProfileKnown = false
		if not _load_role_cache():
			RoleSource = ""
	
	Data_Updated.emit()
	LoadingOverlay.FetchingSending_data.emit(false)


## Re-runs the profile read. _userdata_loaded is set before the read and never
## cleared on failure, so a plain second call would return immediately.
func reload_userdata() -> void:
	_userdata_loaded = false
	await pull_userdata()


# ---------------------------------------------------------------- ROLE CACHE
# Role lives only in users/{uid}. Offline the app cannot read it, so the last
# verified value is kept on disk. This is a convenience cache, NOT authority: a
# tampered cache can let a teacher into the game screens, but it cannot let them
# submit a result — `results` creation is checked by firestore.rules against the
# real document.

func _save_role_cache() -> void:
	# Only a definitive role is worth caching; 2 means "unknown / pending".
	if uid == "" or (Role != 0 and Role != 1):
		return
	var cfg := ConfigFile.new()
	cfg.set_value(ROLE_CACHE_SECTION, "uid", uid)
	cfg.set_value(ROLE_CACHE_SECTION, "role", Role)
	cfg.set_value(ROLE_CACHE_SECTION, "username", Username)
	if Role == 0:
		cfg.set_value(ROLE_CACHE_SECTION, "teacher_ids", TeacherID.duplicate())
	var err := cfg.save(ROLE_CACHE_PATH)
	if err != OK:
		push_warning("Could not save the role cache (%d)" % err)


## Restores the last verified role for THIS uid. Returns false when there is no
## usable cache, leaving Role untouched.
func _load_role_cache() -> bool:
	if uid == "":
		return false
	var cfg := ConfigFile.new()
	if cfg.load(ROLE_CACHE_PATH) != OK:
		return false
	# A shared device may hold another account's cache.
	if str(cfg.get_value(ROLE_CACHE_SECTION, "uid", "")) != uid:
		return false
	var cached = cfg.get_value(ROLE_CACHE_SECTION, "role", ROLE_UNKNOWN)
	if not (cached is int) or (int(cached) != 0 and int(cached) != 1):
		return false
	
	Role = int(cached)
	RoleSource = "cache"
	
	var cached_name := str(cfg.get_value(ROLE_CACHE_SECTION, "username", ""))
	if cached_name != "":
		Username = cached_name
		UserData["Username"] = cached_name
	
	# The game needs TeacherID to list quizzes, so restore it for a student.
	if Role == 0:
		TeacherID.clear()
		var tids = cfg.get_value(ROLE_CACHE_SECTION, "teacher_ids", [])
		if tids is Array:
			for t in tids:
				TeacherID.append(str(t))
		UserData["TeacherID"] = TeacherID.duplicate()
	
	return true


func _get_data(col: String, doc: String):
	var collection : FirestoreCollection = Firebase.Firestore.collection(col)
	return await collection.get_doc(doc, true)   # cache-first


# ---------------------------------------------------------------- story progress
# progress/{uid} — one document per student, written by ProgressSync, read by the
# dashboard's #/progress page and the printable report.

const PROGRESS := "progress"


## Upserts the whole progress document for the signed-in student.
## Reuses `_upsert_doc`, which is create-if-missing + PATCH-if-present.
func push_progress(data: Dictionary) -> bool:
	if uid == "":
		push_warning("push_progress: not signed in")
		return false
	if not _ensure_firestore_auth():
		push_warning("push_progress: Firestore auth unavailable")
		return false

	var col : FirestoreCollection = Firebase.Firestore.collection(PROGRESS)
	var existing = await col.get_doc(uid, true)      # cache-first: cheap after the first
	var is_new: bool = not (existing is FirestoreDocument)
	return await _upsert_doc(col, uid, data, is_new)


## Latest progress document for `student_uid` (defaults to the signed-in user),
## or {} when there is none. Timestamps are dropped, not converted — the report
## only needs the numbers we wrote ourselves.
func pull_progress(student_uid: String = "") -> Dictionary:
	var target := student_uid if student_uid != "" else uid
	if target == "":
		return {}
	if not _ensure_firestore_auth():
		return {}

	var col : FirestoreCollection = Firebase.Firestore.collection(PROGRESS)
	var doc = await col.get_doc(target, false)       # network, so a fresh device sees it
	if not (doc is FirestoreDocument):
		return {}

	_strip_timestamp_fields(doc)
	var out := {}
	for key in doc.keys():
		out[key] = doc.get_value(key)
	return out


func logout_account() -> void:
	_userdata_loaded = false
	Firebase.Auth.logout()
	UserData.clear()
	clear_parsed_data()
	Current_Join_Code = ""
	# Stop ProgressSync: without this it would keep pushing the signed-out
	# student's progress at the next account's document.
	uid = ""
	print("Logged out and userdata wiped")
	SceneTransition.change_scene_to_packed(Global.AUTH_MENU)


# ---------------------------------------------------------------- USER DATA

func parse_data(user_data : Dictionary) -> void:
	var r = user_data.get("Role", ROLE_UNKNOWN)
	Role = int(r) if r != null else ROLE_UNKNOWN

	Username = user_data.get("Username", "")
	Email    = user_data.get("Email", "")

	Register_Time.clear()
	var rt = user_data.get("Register_Timestamp")
	if rt is Dictionary:
		Register_Time.merge(rt)

	TeacherID.clear()
	if Role == 0:
		var tids = user_data.get("TeacherID")
		if tids is Array:
			for t in tids:
				TeacherID.append(t)

	# Keep the offline cache in step with the server. Only 0 and 1 are cached.
	_save_role_cache()


func clear_parsed_data() -> void:
	Role = ROLE_UNKNOWN
	Username = ""
	Email = ""
	Register_Time.clear()
	uid = ""
	TeacherID.clear()
	_doc_cache.clear()
	RoleSource = ""
	ProfileKnown = false


func user_data_update() -> bool:
	_ensure_firestore_auth()
	var users_col : FirestoreCollection = Firebase.Firestore.collection("users")
	var user_doc = await users_col.get_doc(uid, true)   # cache-first
	if not user_doc is FirestoreDocument:
		return false

	if Role == 0:
		var tids = UserData.get("TeacherID")
		if tids != null:
			user_doc["TeacherID"] = tids

	_strip_timestamp_fields(user_doc)                   # ← ADD THIS LINE
	var new_doc = await users_col.update(user_doc)
	if not new_doc is FirestoreDocument:
		return false

	parse_data(UserData)
	return true


# ---------------------------------------------------------------- QUIZ

const MAX_CONCURRENT_WRITES := 3
const QUIZZES       := "quizzes"
const RESULTS       := "results"
const RESULT_DETAILS = "resultDetails"
const QUIZ_REPORTS  := "quizReports"
const TEACHER_FIELD := "teacherId"


# ---------- READ ----------

func get_quiz(quiz_id: String) -> Dictionary:
	_ensure_firestore_auth()
	var col : FirestoreCollection = Firebase.Firestore.collection(QUIZZES)
	var doc = await col.get_doc(quiz_id, true)
	if not doc is FirestoreDocument:
		push_error("FirestoreService: quiz '%s' not found" % quiz_id)
		return {}

	var quiz := FsCodec.doc_to_dict(doc)
	quiz["id"] = quiz_id

	var q_docs = await _query_question_docs(quiz_id)
	if q_docs == null:
		push_error("FirestoreService: failed to load questions for '%s'" % quiz_id)
		return {}

	var questions : Array = []
	for q_doc in q_docs:
		var q := FsCodec.doc_to_dict(q_doc)
		q["id"] = q_doc.doc_name
		questions.append(q)
	quiz["questions"] = questions
	return quiz


func list_quizzes(teacher_id: String) -> Variant:    # ← was Array
	_ensure_firestore_auth()
	var query := FirestoreQuery.new()
	query.from(QUIZZES)
	query.where(TEACHER_FIELD, FirestoreQuery.OPERATOR.EQUAL, teacher_id)
	query.order_by("updated_at", FirestoreQuery.DIRECTION.DESCENDING)
	var docs = await _run_query(query)
	if docs == null:
		push_error("FirebaseManager: list_quizzes failed for '%s'" % teacher_id)
		return null
	return _docs_to_dicts(docs)


# ---------- CREATE / UPDATE ----------

func upload_quiz(quiz: Dictionary) -> String:
	_ensure_firestore_auth()
	# Defensive auth guard (see Part 3 §B3 for why)
	if Firebase.Auth.auth == null or not Firebase.Auth.auth.localid:
		push_error("upload_quiz: called before authentication completed")
		return ""

	var data := quiz.duplicate(true)
	var questions : Array = data.get("questions", [])
	data.erase("questions")
	data.erase("updated_at")

	var raw_id = data.get("id")
	data.erase("id")
	var quiz_id : String = raw_id if raw_id is String and raw_id != "" else ""
	var is_new_quiz := quiz_id == ""
	if is_new_quiz:
		quiz_id = _new_id()

	var quiz_col : FirestoreCollection = Firebase.Firestore.collection(QUIZZES)
	if not await _upsert_doc(quiz_col, quiz_id, data, is_new_quiz):
		push_error("FirestoreService: failed to save quiz '%s'" % quiz_id)
		return ""

	var q_col : FirestoreCollection = Firebase.Firestore.collection("%s/%s/questions" % [QUIZZES, quiz_id])

	# Build the task list first, then process in bounded batches.
	var kept_ids : Array = []
	var tasks : Array = []
	for i in questions.size():
		var q : Dictionary = questions[i].duplicate(true)
		var raw_qid = q.get("id")
		var q_id : String = raw_qid if raw_qid is String and raw_qid != "" else ""
		var is_new_q := q_id == ""
		if is_new_q:
			q_id = _new_id()
		q.erase("id")
		q["order"] = i + 1
		kept_ids.append(q_id)
		tasks.append({ "id": q_id, "data": q, "is_new": is_new_q })

	var write_start := Time.get_ticks_msec()
	
	# Process in batches of MAX_CONCURRENT_WRITES to avoid TCP saturation.
	var total_failures := 0
	var index := 0
	while index < tasks.size():
		_ensure_firestore_auth()
		var batch_end = min(index + MAX_CONCURRENT_WRITES, tasks.size())
		var barrier := _SaveBarrier.new(batch_end - index)
		for i in range(index, batch_end):
			var t = tasks[i]
			_save_question_bg.call_deferred(q_col, t.id, t.data, t.is_new, barrier)
		if barrier.remaining > 0:
			await barrier.all_done
		total_failures += barrier.failures
		index = batch_end

	if total_failures > 0:
		push_error("FirestoreService: %d question(s) failed to save" % total_failures)
		await _cleanup_orphan_quiz(quiz_id)   # don't leave a half-uploaded quiz
		return ""
	
	print("[timing] question writes: %d ms" % (Time.get_ticks_msec() - write_start))
	
	# Orphan check only makes sense on an EDIT — a new quiz had no prior questions.
	# --- orphan check ---
	var phase_t := Time.get_ticks_msec()
	if not is_new_quiz:
		await _delete_questions_except(quiz_id, kept_ids)
		print("[timing] orphan check: %d ms" % (Time.get_ticks_msec() - phase_t))

	# Stamp update time LAST and sequentially (see Part 3 §B5 caveat)
	# --- stamp ---
	phase_t = Time.get_ticks_msec()
	if not await _stamp_server_time(quiz_col, quiz_id, "updated_at"):
		push_warning("FirestoreService: quiz '%s' saved but updated_at was not stamped" % quiz_id)
	print("[timing] stamp: %d ms" % (Time.get_ticks_msec() - phase_t))
	
	return quiz_id


# ---------- DELETE ----------

func delete_quiz(quiz_id: String) -> bool:
	if quiz_id == "":
		push_error("delete_quiz: refusing to delete with empty quiz_id")
		return false
	# Query first (needed to know which question docs exist)
	_ensure_firestore_auth()
	await _delete_questions_except(quiz_id, [])
	var col : FirestoreCollection = Firebase.Firestore.collection(QUIZZES)
	var doc = await col.get_doc(quiz_id, false)
	if not doc is FirestoreDocument:
		return false
	return await _safe_delete_doc(col, doc)

# ---------- RESULTS ----------

func add_result(data: Dictionary) -> String:
	_ensure_firestore_auth()
	var result_id := _new_id()

	# The snapshot goes beside the result, not on it: Firestore cannot select
	# fields, so anything on the result is downloaded by every dashboard query.
	data = data.duplicate(true)
	var answers : Array = data.get("answers", [])
	data.erase("answers")

	var col : FirestoreCollection = Firebase.Firestore.collection(RESULTS)
	var created = await col.add(result_id, data)
	if not created is FirestoreDocument:
		return ""
	created.add_field_transform(ServerTimestampTransform.new(result_id, true, "submitted_at"))
	var res = await col.commit(created)
	if not (res is Dictionary and res.has("writeResults")):
		return ""

	# The result exists now, which is what the rules require.
	if not answers.is_empty():
		var detail_col : FirestoreCollection = Firebase.Firestore.collection(RESULT_DETAILS)
		var detail = await detail_col.add(result_id, {"quizId": data.get("quizId", ""), "answers": answers})
		if not detail is FirestoreDocument:
			push_warning("add_result: snapshot for %s was not stored" % result_id)

	return result_id


## Files a report for a saved attempt.
##
## The document id IS the result id: the rules reject a second report for the same
## attempt, which the result screen shows as "already reported". Returns false when
## nothing was written (no result id, offline, or a duplicate).
func report_quiz(result: Dictionary, reason: String, note: String) -> bool:
	_ensure_firestore_auth()
	var result_id := str(result.get("resultId", ""))
	if result_id == "":
		return false

	var payload := {
		"quizId": str(result.get("quizId", "")),
		"teacherId": str(result.get("teacherId", "")),
		"studentId": str(result.get("studentId", uid)),
		# The coordinator resolves the name from the quiz document, so a snapshot
		# is not worth a second read here.
		"quizNameSnapshot": "",
		"reason": reason,
		"note": note.strip_edges().substr(0, 300),
		"status": "open",
	}

	var col : FirestoreCollection = Firebase.Firestore.collection(QUIZ_REPORTS)
	# ONE write. collection.add() already commits (a POST), so a follow-up
	# commit() to attach a ServerTimestampTransform is a PATCH — and the rules let
	# only a coordinator update a report. Doing it that way stored the report and
	# then failed on the timestamp, which read as "could not send" while the
	# coordinator could see it. The timestamp is left out on purpose: the
	# coordinator dates a report from the attempt's own server-stamped
	# submitted_at.
	var doc = await col.add(result_id, payload)
	return doc is FirestoreDocument


func list_results(quiz_id: String, teacher_id: String) -> Variant:   # ← was Array
	_ensure_firestore_auth()
	var query := FirestoreQuery.new()
	query.from(RESULTS)
	query.where("quizId", FirestoreQuery.OPERATOR.EQUAL, quiz_id, FirestoreQuery.OPERATOR.AND)
	query.where("teacherId", FirestoreQuery.OPERATOR.EQUAL, teacher_id)
	# The console has (quizId, teacherId, submitted_at) so order_by would work — but
	# that index lives only in the project, not in firestore.indexes.json, and a
	# deploy of the index file would delete it. Sorting a handful of documents
	# locally removes the dependency for free.
	var docs = await _run_query(query)
	if docs == null:
		return null
	var out := _docs_to_dicts(docs)
	out.sort_custom(func(a, b): return _time_unix(a, "submitted_at") > _time_unix(b, "submitted_at"))
	return out


func list_results_student(quiz_id: String, student_id: String) -> Variant:   # ← was Array
	_ensure_firestore_auth()
	var query := FirestoreQuery.new()
	query.from(RESULTS)
	query.where("quizId",    FirestoreQuery.OPERATOR.EQUAL, quiz_id, FirestoreQuery.OPERATOR.AND)
	query.where("studentId", FirestoreQuery.OPERATOR.EQUAL, student_id)
	# See list_results() above: sorts locally so no index has to exist.
	var docs = await _run_query(query)
	if docs == null:
		return null
	var out := _docs_to_dicts(docs)
	out.sort_custom(func(a, b): return _time_unix(a, "submitted_at") > _time_unix(b, "submitted_at"))
	return out

## The per-question snapshot for one result.
##
## Lives in `resultDetails/{resultId}` — `add_result()` strips `answers` off the
## result document and stores it here under the same id. Returns {} when the read
## fails OR when no snapshot was ever written, which is the case for every result
## recorded before get_answers() existed. The rules let a student read their own.
func get_result_detail(result_id: String) -> Dictionary:
	if result_id == "":
		return {}
	_ensure_firestore_auth()
	var col : FirestoreCollection = Firebase.Firestore.collection(RESULT_DETAILS)
	var doc = await col.get_doc(result_id, true)
	if not doc is FirestoreDocument:
		return {}
	return FsCodec.doc_to_dict(doc)


## Every result this student has, newest first. One query for a whole quiz list:
## the attempt count per quiz is then arithmetic, instead of one query per card.
## The rules allow it — `resource.data.studentId == request.auth.uid` — and a
## single equality filter needs no composite index.
func list_my_results() -> Variant:
	_ensure_firestore_auth()
	var query := FirestoreQuery.new()
	query.from(RESULTS)
	query.where("studentId", FirestoreQuery.OPERATOR.EQUAL, uid)
	var docs = await _run_query(query)
	if docs == null:
		return null
	return _docs_to_dicts(docs)


## How many results this student already has for this quiz, capped at `ceiling`
## reads. Returns -1 when the query fails, so callers can decide to allow play.
func count_results(quiz_id: String, student_id: String, ceiling: int = 10) -> int:
	_ensure_firestore_auth()
	var query := FirestoreQuery.new()
	query.from(RESULTS)
	query.where("quizId", FirestoreQuery.OPERATOR.EQUAL, quiz_id, FirestoreQuery.OPERATOR.AND)
	query.where("studentId", FirestoreQuery.OPERATOR.EQUAL, student_id)
	query.limit(maxi(ceiling, 1))
	var docs = await _run_query(query)
	if docs == null:
		return -1
	return docs.size()

# ---------- HELPERS ----------

func _new_id() -> String:
	return _crypto.generate_random_bytes(10).hex_encode()

# Addon bug workaround: Utilities.dict2timestamp() produces an ISO-8601 string
# WITHOUT a 'Z' suffix or offset, which Firestore rejects with HTTP 400.
# When a FirestoreDocument is round-tripped via get_doc + update(), every
# timestamp field (updated_at, submitted_at, Register_Timestamp, …) is
# re-serialized through this broken path and the whole write fails.
#
# Fix: erase timestamp fields from the doc before update(). They are managed
# by ServerTimestampTransform in _stamp_server_time / add_result and should
# never be sent as regular field values. Because we're using PATCH, erasing
# a field from the document means it is omitted from both the updateMask and
# the request body — Firestore leaves the stored value untouched.
func _strip_timestamp_fields(doc: FirestoreDocument) -> void:
	for key in doc.keys():
		var val = doc.get_value(key)
		if val is Dictionary and val.has_all(["year", "month", "day", "hour", "minute", "second"]):
			doc._erase(key)

# Create if is_new (1 round-trip); otherwise cache-first get + update.
func _upsert_doc(col: FirestoreCollection, doc_id: String, data: Dictionary, is_new: bool) -> bool:
	if is_new:
		var created = await col.add(doc_id, data)
		if created is FirestoreDocument:
			_doc_cache[doc_id] = created
		return created is FirestoreDocument

	# Cache-first: skip the network GET entirely if we've seen this doc before.
	var existing = _doc_cache.get(doc_id)
	if not existing is FirestoreDocument:
		existing = await col.get_doc(doc_id, true)
		if existing is FirestoreDocument:
			_doc_cache[doc_id] = existing

	if existing is FirestoreDocument:
		for key in data:
			existing.add_or_update_field(key, data[key])
		_strip_timestamp_fields(existing)
		var res = await col.update(existing)
		return res is FirestoreDocument

	return false

# Small barrier: counts completions and emits `all_done` exactly once.
class _SaveBarrier extends RefCounted:
	signal all_done
	var remaining: int
	var failures: int = 0
	var _emitted: bool = false

	func _init(n: int) -> void:
		remaining = n

	func report(ok: bool) -> void:
		if not ok:
			failures += 1
		remaining -= 1
		if remaining <= 0 and not _emitted:
			_emitted = true
			all_done.emit()


# Wrapper coroutine — saves one question and reports to the barrier.
# Called via call_deferred() so the GDScript analyzer doesn't reject it.
func _save_question_bg(col: FirestoreCollection, doc_id: String, data: Dictionary,
					   is_new: bool, barrier: _SaveBarrier) -> void:
	var t := Time.get_ticks_msec()
	var ok = await _upsert_doc_with_retry(col, doc_id, data, is_new)
	print("  q[%s] %s in %d ms" % [doc_id.substr(0, 6), "OK" if ok else "FAIL", Time.get_ticks_msec() - t])
	barrier.report(ok)

# Retry an _upsert_doc once on failure. Handles the tricky case where
# add() timed out but the doc was actually created server-side.
func _upsert_doc_with_retry(col: FirestoreCollection, doc_id: String,
						   data: Dictionary, is_new: bool) -> bool:
	var ok = await _upsert_doc(col, doc_id, data, is_new)
	if ok:
		return true
	# 200 ms settle delay — gives the original request time to complete if
	# the timeout was spurious.
	await get_tree().create_timer(0.2).timeout
	# If we thought it was new, verify it wasn't actually created.
	if is_new:
		var existing = await col.get_doc(doc_id, false)   # force network
		if existing is FirestoreDocument:
			return true
	return await _upsert_doc(col, doc_id, data, is_new)


# Delete every question under an incomplete quiz and the quiz doc itself.
# Called if a question fails mid-upload so partial quizzes don't accumulate.
func _cleanup_orphan_quiz(quiz_id: String) -> void:
	push_warning("Cleaning up orphaned quiz %s" % quiz_id)
	var q_col : FirestoreCollection = Firebase.Firestore.collection("%s/%s/questions" % [QUIZZES, quiz_id])
	var docs = await _query_question_docs(quiz_id)
	if docs is Array:                                       # ← ADD
		for doc in docs:
			await _safe_delete_doc(q_col, doc)
	var quiz_col : FirestoreCollection = Firebase.Firestore.collection(QUIZZES)
	var doc = await quiz_col.get_doc(quiz_id, false)
	if doc is FirestoreDocument:
		await _safe_delete_doc(quiz_col, doc)

func _stamp_server_time(col: FirestoreCollection, doc_id: String, field: String) -> bool:
	var doc = await col.get_doc(doc_id, true)            # cache-first
	if not doc is FirestoreDocument:
		return false
	doc.add_field_transform(ServerTimestampTransform.new(doc_id, true, field))
	var res = await col.commit(doc)
	# commit() returns Dictionary (NOT FirestoreDocument) — this was always
	# returning false before. Now it works.
	return res is Dictionary and res.has("writeResults")


func _query_question_docs(quiz_id: String) -> Variant:
	var query := FirestoreQuery.new()
	query.from("questions")
	query.sub_collection_path = "%s/%s" % [QUIZZES, quiz_id]
	query.order_by("order", FirestoreQuery.DIRECTION.ASCENDING)
	var docs = await _run_query(query)
	if docs == null:
		return null                           # ← propagate failure
	for doc in docs:
		if doc is FirestoreDocument:
			_doc_cache[doc.doc_name] = doc
	return docs


func _delete_questions_except(quiz_id: String, keep_ids: Array) -> void:
	if quiz_id == "":
		return
	var col : FirestoreCollection = Firebase.Firestore.collection("%s/%s/questions" % [QUIZZES, quiz_id])
	var queried = await _query_question_docs(quiz_id)
	if queried == null:                            # ← ADD
		push_error("_delete_questions_except: query failed for '%s' — skipping deletes" % quiz_id)
		return
	var to_delete : Array = []
	for doc in queried:
		if not keep_ids.has(doc.doc_name):
			to_delete.append(doc)
	if to_delete.is_empty():
		return
	var index := 0
	while index < to_delete.size():
		var batch_end = min(index + MAX_CONCURRENT_WRITES, to_delete.size())
		var barrier := _SaveBarrier.new(batch_end - index)
		for i in range(index, batch_end):
			_delete_doc_bg.call_deferred(col, to_delete[i], barrier)
		if barrier.remaining > 0:
			await barrier.all_done
		index = batch_end


func _delete_doc_bg(col: FirestoreCollection, doc: FirestoreDocument, barrier: _SaveBarrier) -> void:
	var ok = await _safe_delete_doc(col, doc)
	if not ok:
		await get_tree().create_timer(0.3).timeout
		ok = await _safe_delete_doc(col, doc)
	barrier.report(ok)

# Workaround for addon's FirestoreCollection.delete() returning null on failure
# while declared -> bool, which crashes with "Trying to return Nil from bool".
func _safe_delete_doc(col: FirestoreCollection, doc: FirestoreDocument) -> bool:
	if not doc is FirestoreDocument:
		return false
	var res = await col.delete(doc)
	return res == true

func _docs_to_dicts(docs: Array) -> Array:
	var out : Array = []
	out.resize(docs.size())
	for i in docs.size():
		var doc = docs[i]
		var d := FsCodec.doc_to_dict(doc)
		d["id"] = doc.doc_name
		out[i] = d
	return out


func _time_unix(d: Dictionary, field: String) -> int:
	var v = d.get(field)
	if v is Dictionary and not v.is_empty():
		return int(Time.get_unix_time_from_datetime_dict(v))
	if v is String and v != "":
		return int(Time.get_unix_time_from_datetime_string(v.substr(0, 19)))
	return 0


func _run_query(query: FirestoreQuery) -> Variant:   # ← was Array
	_last_query_failed = false
	var docs = await Firebase.Firestore.query(query)
	if _last_query_failed:
		_last_query_failed = false
		return null                                  # ← signal failure to caller
	return docs


func format_time_short(d: Dictionary, field: String) -> String:
	var unix := _time_unix(d, field)
	if unix == 0:
		return "-"
	unix += int(Time.get_time_zone_from_system().bias) * 60
	var t := Time.get_datetime_dict_from_unix_time(unix)
	return "%02d/%02d/%d %02d:%02d" % [t.day, t.month, t.year, t.hour, t.minute]

# Resync Firebase.Firestore.auth from Firebase.Auth.auth, and propagate
# to every cached FirestoreCollection. Call at the top of every write.
func _ensure_firestore_auth() -> bool:
	var a = Firebase.Auth.auth
	if a == null or not a.has("idtoken"):
		push_error("_ensure_firestore_auth: Firebase.Auth.auth is not populated")
		return false
	if Firebase.Firestore.auth == null or Firebase.Firestore.auth.is_empty() or Firebase.Firestore.auth.get("idtoken") != a.get("idtoken"):
		Firebase.Firestore.auth = a
		for coll in Firebase.Firestore.get_children():
			if coll is FirestoreCollection:
				coll.auth = a
	return true

# ---------------------------------------------------------------- JOIN CODES

const JOINCODES := "joinCodes"
const ALPHABET  := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


func update_new_join_code() -> void:
	_ensure_firestore_auth() 
	if Role != 1:
		print("Not teacher")
		return

	LoadingOverlay.is_loading(true)

	# Bounded retry (was `while true:`)
	var new_code := ""
	for i in 10:
		new_code = _generate_join_code()
		if not await _is_code_exist(new_code):
			break
		new_code = ""
	if new_code == "":
		push_error("update_new_join_code: could not generate a unique code")
		LoadingOverlay.is_loading(false)
		return

	if Current_Join_Code != "":
		await _delete_join_code(Current_Join_Code)

	if not await _add_join_code(new_code):
		push_error("update_new_join_code: failed to store code")
		LoadingOverlay.is_loading(false)
		return

	Current_Join_Code = new_code
	UserData["TeacherCode"] = new_code      # keep the local cache fresh

	if not await _user_code_update():
		push_error("update_new_join_code: failed to save code to user doc")
		LoadingOverlay.is_loading(false)
		return
	code_updated.emit()
	LoadingOverlay.is_loading(false)


func _user_code_update() -> bool:
	var col : FirestoreCollection = Firebase.Firestore.collection("users")
	var doc = await col.get_doc(uid, true)
	if not doc is FirestoreDocument:
		return false
	doc["TeacherCode"] = Current_Join_Code
	_strip_timestamp_fields(doc)                    # ← ADD
	var new_doc = await col.update(doc)
	return new_doc is FirestoreDocument


func _user_code_get() -> String:
	# Use the local cache when it exists; otherwise fetch from Firestore.
	# (Original had inverted logic — fetched only when cache existed.)
	_ensure_firestore_auth() 
	var cached = UserData.get("TeacherCode")
	if cached is String and cached != "":
		Current_Join_Code = cached
		return cached

	var col : FirestoreCollection = Firebase.Firestore.collection("users")
	var doc = await col.get_doc(uid, true)
	if not doc is FirestoreDocument:
		return ""

	var code = doc.get_value("TeacherCode")
	Current_Join_Code = code if code is String else ""
	return Current_Join_Code


func _add_join_code(newcode: String) -> bool:
	var code_collection : FirestoreCollection = Firebase.Firestore.collection(JOINCODES)
	var doc = await code_collection.add(newcode, { TEACHER_FIELD: uid })
	return doc is FirestoreDocument


func _delete_join_code(old_code: String) -> bool:
	var collection : FirestoreCollection = Firebase.Firestore.collection(JOINCODES)
	var doc = await collection.get_doc(old_code)
	if not doc is FirestoreDocument:
		return false
	return await _safe_delete_doc(collection, doc)


func _is_code_exist(new_code: String) -> bool:
	var collection : FirestoreCollection = Firebase.Firestore.collection(JOINCODES)
	var doc = await collection.get_doc(new_code)
	return doc is FirestoreDocument


func _generate_join_code(length: int = 7) -> String:
	var bytes := _crypto.generate_random_bytes(length)
	var code := ""
	for i in length:
		code += ALPHABET[bytes[i] % 32]     # 256 % 32 == 0 → no bias
	return code


func Join_class(code: String) -> bool:
	_ensure_firestore_auth()
	LoadingOverlay.is_loading(true)

	var col : FirestoreCollection = Firebase.Firestore.collection(JOINCODES)
	var doc = await col.get_doc(code)
	if not doc is FirestoreDocument:
		LoadingOverlay.is_loading(false)
		return false

	var join_teacherId = doc[TEACHER_FIELD]

	if not (UserData.get("TeacherID") is Array):
		UserData["TeacherID"] = []
	if not UserData["TeacherID"].has(join_teacherId):   # avoid duplicates
		UserData["TeacherID"].append(join_teacherId)

	await user_data_update()                            # was not awaited
	LoadingOverlay.is_loading(false)
	return true
