extends Node

func load_quizzes_list(teacherId : String, tries := 3):
	LoadingOverlay.is_loading(true)
	for i in tries:
		var quizzes = await FirebaseManager.list_quizzes(teacherId)
		if !quizzes.is_empty():
			LoadingOverlay.is_loading(false)
			print(quizzes)
			if "failed" in quizzes:
				return false
			return quizzes
		elif quizzes.is_empty():
			LoadingOverlay.is_loading(false)
			return quizzes
		await get_tree().create_timer(1.0 * (i + 1)).timeout     # wait 1s, 2s, 3s
	LoadingOverlay.is_loading(false)
	return false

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
func enter_quiz_game(quiz_id : String):
	_current_quiz_game = quiz_id
	SceneTransition.change_scene_to_packed(QUIZ_GAME)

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
func show_result(r_dict : Dictionary):
	_result_dict = r_dict
	SceneTransition.change_scene_to_packed(RESULT_SCREEN)

func submit_quiz_result(result_dict : Dictionary, tries: int = 3):
	LoadingOverlay.is_loading(true)
	for i in tries:
		if await FirebaseManager.add_result(result_dict):
			LoadingOverlay.is_loading(false)
			return true
		await get_tree().create_timer(1.0 * (i + 1)).timeout     # wait 1s, 2s, 3s
	LoadingOverlay.is_loading(false)
	return false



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
