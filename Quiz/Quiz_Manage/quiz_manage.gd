extends Control
@onready var quiz_container: VBoxContainer = %QuizContainer

func _ready() -> void:
	load_quiz_card()

func load_quiz_card():
	LoadingOverlay.is_loading(true)
	var Quiz : Array = await FirebaseManager.list_quizzes(FirebaseManager.uid)
	
	for q in Quiz:
		_initialize_quiz_card(q)
	
	LoadingOverlay.is_loading(false)

var QUIZ_CARD = preload("uid://bbd3cirsf6oie")
func _initialize_quiz_card(quiz_dict : Dictionary):
	var init_quiz_card : quiz_card = QUIZ_CARD.instantiate()
	init_quiz_card.setup(quiz_dict)
	
	quiz_container.add_child(init_quiz_card)


func _on_back_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.QUIZ_MAIN)
