extends Node

var TEST_SCENE = load("uid://ct3rpuc63it2x")
var AUTH_MENU = load("uid://o5oi0a1npxks")
var MAIN_MENU = load("uid://c60voppny3tta")
var CHAPTER_SELECT = load("uid://7ttx2g8octq1")
var QUIZ_MENU = load("uid://csrkilu7mcpx2")
var QUIZ_MAIN = load("uid://c05ovo6m5hglr")
var QUIZ_TEST = load("uid://dlqisbfgjajuv")
var QUIZ_GAME = load("uid://bi357ay4m8ue")
var QUIZ_MANAGE = load("uid://bbjear3n8q8x")
var QUIZZES = load("uid://bqc6saalhctj1")
var CHAPTER_END = load("res://Game/end_UI/chapter_end.tscn")

var mc_name : String = "Aiman"

const TEACHER_BLOCK_SCENE := preload("res://Scene/Teacher Block/teacher_block.tscn")
const ACCOUNT_GATE_SCENE := preload("res://Scene/Account Gate/account_gate.tscn")


# ---------------------------------------------------------------- ACCOUNT GATE
# The game is for students (Role 0). The three staff account types belong on the
# website, and an account whose role could not be read must NOT be assumed to be
# a student — that is the offline hole these functions close.

## True only when the account is known to be a student.
func is_student_account() -> bool:
	return FirebaseManager.Role == FirebaseManager.ROLE_STUDENT


## True for teacher, coordinator and admin: staff work on the website.
func is_staff_account() -> bool:
	return FirebaseManager.Role >= FirebaseManager.ROLE_TEACHER and FirebaseManager.Role <= FirebaseManager.ROLE_ADMIN


## Sends a non-student account to the matching screen. Returns true when it
## redirected, so callers can `if Global.route_account(): return`.
func route_account() -> bool:
	if is_student_account():
		return false
	if is_staff_account():
		SceneTransition.change_scene_to_packed(TEACHER_BLOCK_SCENE)
	else:
		# Unknown / unreadable role: pending, or offline. Never a student.
		SceneTransition.change_scene_to_packed(ACCOUNT_GATE_SCENE)
	return true

func disable_UI(UI, isdisable : bool):
	if UI is Control:
		if UI is LineEdit:
			UI.editable = !isdisable
		elif UI is Button:
			UI.disabled = isdisable
	elif UI is Array:
		for node in UI:
			if node is LineEdit:
				node.editable = !isdisable
			elif node is Button:
				node.disabled = isdisable

func close_app(): ##TODO For safety measure incase need to safe data
	await SceneTransition.fade_out()
	get_tree().quit()

var player : Player
signal player_instantiate(player:Player)
signal player_exiting
func set_player(the_player : Player):
	player = the_player

func delete_player():
	player = null

func _ready() -> void:
	player_instantiate.connect(set_player)
	player_exiting.connect(delete_player)


func open_cct(url: String) -> void:
	if Engine.has_singleton("CustomTabs"):
		Engine.get_singleton("CustomTabs").openUrl(url)
	else:
		OS.shell_open(url)  # editor / desktop fallback


const DASHBOARD_URL := "https://chronicles-of-malaya.web.app/"


## Opens the dashboard's story-progress page for this student. Shown even when
## signed out — the site handles the login itself.
func open_progress_page(chapter_id: String = "") -> void:
	var url := DASHBOARD_URL + "#/progress"
	if chapter_id != "":
		url += "?chapter=" + chapter_id.uri_encode()
	open_cct(url)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if ConfirmScreen.visible:
			ConfirmScreen.cancel_pressed()
		else:
			ConfirmScreen.show_confirm(close_app, "Keluar Game?")


func _measure_teacher() -> void:
	print("=== PERF SNAPSHOT (TEACHER) ===")
	if FirebaseManager.uid == "":
		push_error("not logged in")
		return
	if FirebaseManager.Role != 1:
		push_error("this script must run as a TEACHER (Role==1). Current Role: %d" % FirebaseManager.Role)
		return

	# --- Step 1: new quiz, 10 questions ---
	var test_quiz := {
		"title": "perf-test-%d" % Time.get_ticks_msec(),
		"teacherId": FirebaseManager.uid,
		"questions": [],
	}
	for i in 10:
		test_quiz["questions"].append({
			"text": "q%d" % i,
			"answers": ["a", "b", "c"],
			"correct": 0,
		})

	var t := Time.get_ticks_msec()
	var quiz_id = await FirebaseManager.upload_quiz(test_quiz)
	print("upload_quiz (10 Q, new): %d ms — id=%s" % [Time.get_ticks_msec() - t, quiz_id])
	if quiz_id == "":
		push_error("upload_quiz failed — check Firestore error above")
		print("=== END (aborted) ===")
		return

	# --- Step 2: edit the same quiz, preserving question IDs so no orphans are created ---
	var loaded = await FirebaseManager.get_quiz(quiz_id)
	test_quiz["id"] = quiz_id
	test_quiz["questions"] = loaded["questions"]
	t = Time.get_ticks_msec()
	var reuploaded = await FirebaseManager.upload_quiz(test_quiz)
	print("upload_quiz (10 Q, edit, cached): %d ms — id=%s" % [Time.get_ticks_msec() - t, reuploaded])
	if reuploaded == "":
		push_error("re-upload failed — aborting before cleanup")
		print("=== END (aborted) ===")
		return

	# --- Step 3: list quizzes ---
	t = Time.get_ticks_msec()
	var quizzes = await FirebaseManager.list_quizzes(FirebaseManager.uid)
	print("list_quizzes (%d items): %d ms" % [quizzes.size(), Time.get_ticks_msec() - t])

	# --- Step 4: list results ---
	t = Time.get_ticks_msec()
	var results = await FirebaseManager.list_results(quiz_id, FirebaseManager.uid)
	print("list_results (%d items): %d ms" % [results.size(), Time.get_ticks_msec() - t])

	# --- Step 5: delete ---
	t = Time.get_ticks_msec()
	await FirebaseManager.delete_quiz(quiz_id)
	print("delete_quiz: %d ms" % (Time.get_ticks_msec() - t))

	print("=== END ===")
func _measure_student() -> void:
	print("=== PERF SNAPSHOT (STUDENT) ===")
	if FirebaseManager.uid == "":
		push_error("not logged in")
		return
	if FirebaseManager.Role != 0:
		push_error("this script must run as a STUDENT (Role==0). Current Role: %d" % FirebaseManager.Role)
		return

	# Step A: what classes has this student joined?
	var joined_teachers = FirebaseManager.TeacherID
	print("joined teachers: ", joined_teachers)
	if joined_teachers.is_empty():
		push_error("student has not joined any classes — run Join_class first")
		return

	# Step B: pick a quiz from the first joined teacher
	var target_teacher = joined_teachers[0]
	var quizzes = await FirebaseManager.list_quizzes(target_teacher)
	print("available quizzes from teacher %s: %d" % [target_teacher, quizzes.size()])
	if quizzes.is_empty():
		push_error("no quizzes from that teacher — need a quiz to submit a result for")
		return
	var target_quiz = quizzes[0]
	var quiz_id: String = target_quiz["id"]
	var quiz_teacher_id: String = target_quiz["teacherId"]

	# Step C: submit a result — MUST include the quiz's real teacherId and our real studentId
	var t := Time.get_ticks_msec()
	var ok = await FirebaseManager.add_result({
		"quizId": quiz_id,
		"teacherId": quiz_teacher_id,                # ← the QUIZ's teacher, not us
		"studentId": FirebaseManager.uid,            # ← our real uid
		"score": 100,
	})
	print("add_result: %d ms — %s" % [Time.get_ticks_msec() - t, "ok" if ok else "FAILED"])

	# Step D: list our own results for that quiz
	t = Time.get_ticks_msec()
	var results = await FirebaseManager.list_results_student(quiz_id, FirebaseManager.uid)
	print("list_results_student (%d items): %d ms" % [results.size(), Time.get_ticks_msec() - t])

	# Step E: re-join the class (should be idempotent — no duplicate in TeacherID)
	var code = await FirebaseManager._user_code_get()    # if student somehow has a code, skip
	if code == "":
		print("(skip re-join test — need a fresh code from teacher)")
	else:
		await FirebaseManager.Join_class(code)
		print("re-join: TeacherID size = %d (should not have grown)" % FirebaseManager.TeacherID.size())

	print("=== END ===")
