extends Node

func load_quizzes_list(teacherId : String, tries := 3) -> Variant:
	LoadingOverlay.is_loading(true)
	var quizzes = null
	for i in tries:
		quizzes = await FirebaseManager.list_quizzes(teacherId)
		if quizzes != null:
			LoadingOverlay.is_loading(false)
			print(quizzes)
			return quizzes
		print("list_quizzes failed, retry %d/%d" % [i + 1, tries])
		await get_tree().create_timer(1.0 * (i + 1)).timeout
	LoadingOverlay.is_loading(false)
	return null

func load_quiz_with_retry(quiz_id: String, tries := 3) -> Dictionary:
	LoadingOverlay.is_loading(true)
	for i in tries:
		var quiz: Dictionary = await FirebaseManager.get_quiz(quiz_id)
		if not quiz.is_empty():
			LoadingOverlay.is_loading(false)
			return quiz
		await get_tree().create_timer(1.0 * (i + 1)).timeout     # wait 1s, 2s, 3s
	LoadingOverlay.is_loading(false)
	return {}
	

var _current_quiz_game : String
var QUIZ_GAME = preload("uid://bi357ay4m8ue")
## 1-based attempt number of the quiz being played; 0 = unknown.
var current_attempt : int = 0

func enter_quiz_game(quiz_id : String, used_before : int = -1):
	_current_quiz_game = quiz_id
	# Known at entry: this is attempt (used + 1). -1 means the count failed.
	current_attempt = (used_before + 1) if used_before >= 0 else 0
	SceneTransition.change_scene_to_packed(QUIZ_GAME)

## Reads the attempt number for the result being submitted, then clears it so a
## second submission cannot reuse a stale value.
func consume_attempt() -> int:
	var n := current_attempt
	current_attempt = 0
	return n

func get_quiz_game():
	var the_id = _current_quiz_game
	_current_quiz_game = ""
	return the_id

var _current_edit_quiz : String
var QUIZ_EDIT = preload("uid://bncbsspfdemfl")
func enter_edit_quiz(quiz_id : String):
	if FirebaseManager.Role == 0:
		return
	_current_edit_quiz = quiz_id
	SceneTransition.change_scene_to_packed(QUIZ_EDIT)

func get_edit_quiz():
	var the_id = _current_edit_quiz
	_current_edit_quiz = ""
	return the_id
	

var _result_dict : Dictionary
func get_result():
	var the_dict = _result_dict.duplicate(true)
	_result_dict.clear()
	return the_dict

var RESULT_SCREEN = load("uid://cbgs838c0gb48")
var _result_back : PackedScene = null

## `back` is where the result screen's Return button goes. Omitted after a quiz,
## so it falls back to the quiz menu; passed when the screen is opened from the
## attempt history, so Return goes back to that list.
func show_result(r_dict : Dictionary, back : PackedScene = null):
	_result_dict = r_dict
	_result_back = back
	SceneTransition.change_scene_to_packed(RESULT_SCREEN)

## Consumed once, like get_result().
func get_result_back() -> PackedScene:
	var back := _result_back
	_result_back = null
	return back

func submit_quiz_result(result_dict: Dictionary, tries: int = 3) -> String:
	LoadingOverlay.is_loading(true)
	for i in tries:
		var result_id := await FirebaseManager.add_result(result_dict)
		if result_id != "":
			# The attempt count just changed; the next visit must recount.
			invalidate_attempt_cache()
			LoadingOverlay.is_loading(false)
			return result_id
		await get_tree().create_timer(1.0 * (i + 1)).timeout
	LoadingOverlay.is_loading(false)
	return ""

## How many results this student already has for this quiz, capped at `ceiling`.
## limit() means a 3-attempt quiz costs at most 3 reads, not the whole history.
## Returns -1 when the query fails, so callers can choose to allow play.
func attempts_used(quiz_id: String, ceiling: int) -> int:
	var query := FirestoreQuery.new()
	query.from("results")
	query.where("quizId", FirestoreQuery.OPERATOR.EQUAL, quiz_id, FirestoreQuery.OPERATOR.AND)
	query.where("studentId", FirestoreQuery.OPERATOR.EQUAL, FirebaseManager.uid)
	query.limit(maxi(ceiling, 1))
	var docs = await FirebaseManager._run_query(query)
	if docs == null:
		return -1
	return docs.size()


# ---------------------------------------------------------------------------
# Batched attempt counts
#
# A quiz list used to run one query per card. One query for the whole student is
# cheaper AND lets every card render its final state on the first frame, so there
# is no placeholder text and no window where Enter is tappable before the attempt
# limit is known.
# ---------------------------------------------------------------------------

var _attempt_counts: Dictionary = {}     # quiz_id -> number of attempts
var _attempts_ready: bool = false


## True when attempts_used_cached() can answer without the network.
func attempt_cache_ready() -> bool:
	return _attempts_ready


## Loads every result for the signed-in student once. Returns false when the read
## failed (offline), in which case cards fall back to attempts_used().
func load_my_attempt_counts(force: bool = false) -> bool:
	if _attempts_ready and not force:
		return true
	var results = await FirebaseManager.list_my_results()
	if results == null:
		return false
	_attempt_counts.clear()
	for r in results:
		var quiz_id := str(r.get("quizId", ""))
		if quiz_id == "":
			continue
		_attempt_counts[quiz_id] = int(_attempt_counts.get(quiz_id, 0)) + 1
	_attempts_ready = true
	return true


func attempts_used_cached(quiz_id: String) -> int:
	return int(_attempt_counts.get(quiz_id, 0))


## Call after submitting, so the next visit recounts.
func invalidate_attempt_cache() -> void:
	_attempts_ready = false
	_attempt_counts.clear()

#
#signal quiz_ready
#
#var quiz_id := ""
#var questions: Array = []
#var selected := {}   # question_id -> Array of option ids
#
#func start_quiz(p_quiz_id: String) -> void:
	#quiz_id = p_quiz_id
	#selected.clear()
	#questions = (await FirebaseManager.get_questions(p_quiz_id)).duplicate(true)
	#for q in questions:
		#q.options.shuffle()      # shuffle the copy, never the cached original
	#quiz_ready.emit()
#
#func set_selected(question_id: String, ids: Array) -> void:
	#selected[question_id] = ids
#
#func calculate_score() -> int:
	#var score := 0
	#for q in questions:
		#var picked: Array = selected.get(q.id, [])
		#if picked == [q.correct_option_id]:
			#score += int(q.points)
	#return score
#
#func submit_result(student_id: String, teacher_id: String) -> bool:
	#return await FirebaseManager.add_result({
		#"quizId": quiz_id,
		#"studentId": student_id,
		#"teacherId": CreatorID,
		#"score": calculate_score(),
	#})
