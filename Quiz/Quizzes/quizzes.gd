extends Control
@onready var quiz_container: VBoxContainer = %QuizContainer

func _ready() -> void:
	var teach_id : Array = FirebaseManager.UserData.get("TeacherID")
	if teach_id[0]:
		load_quiz_card(teach_id[0])

func load_quiz_card(teacherId):
	LoadingOverlay.is_loading(true)
	var Quiz = await QuizManager.load_quizzes_list(teacherId)
	print(Quiz)
	if Quiz == null:                                 # ← was: !Quiz is Array and Quiz == false
		print("Quiz card failed load")
		RetryScreen.show_retry(load_quiz_card.bind(teacherId))
		LoadingOverlay.is_loading(false)
		return

	for q in Quiz:
		_initialize_quiz_card(q)

	print("Quiz card successfully load (%d quizzes)" % Quiz.size())
	LoadingOverlay.is_loading(false)

var QUIZ_CARD = preload("uid://bbd3cirsf6oie")
func _initialize_quiz_card(quiz_dict : Dictionary):
	var Quiz_visibility = quiz_dict.get("visible", true)
	if !Quiz_visibility:
		return
	var init_quiz_card : quiz_card = QUIZ_CARD.instantiate()
	init_quiz_card.setup(quiz_dict)
	
	quiz_container.add_child(init_quiz_card)
	return


func _on_back_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.QUIZ_MAIN, 2.0)
