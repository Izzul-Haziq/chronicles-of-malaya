extends Control
@onready var quiz_container: VBoxContainer = %QuizContainer

func _ready() -> void:
	load_quiz_card()
	setup_join_code()

func load_quiz_card():
	LoadingOverlay.is_loading(true)
	var Quiz : Array = await FirebaseManager.list_quizzes(FirebaseManager.uid)
	
	for q in Quiz:
		_initialize_quiz_card(q)
	
	LoadingOverlay.is_loading(false)
	if Quiz.is_empty():
		RetryScreen.show_retry(load_quiz_card)

var QUIZ_CARD = preload("uid://bbd3cirsf6oie")
func _initialize_quiz_card(quiz_dict : Dictionary):
	var init_quiz_card : quiz_card = QUIZ_CARD.instantiate()
	init_quiz_card.setup(quiz_dict)
	
	quiz_container.add_child(init_quiz_card)


func _on_back_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.QUIZ_MAIN)

@onready var the_code_label: Label = %TheCodeLabel
@onready var update_button: Button = %UpdateButton
func setup_join_code():
	await FirebaseManager._user_code_get()
	update_code_text()
	update_button.pressed.connect(FirebaseManager.update_new_join_code)
	FirebaseManager.code_updated.connect(update_code_text)

func update_code_text():
	the_code_label.text = FirebaseManager.Current_Join_Code
	
@onready var create_quiz_button: Button = %CreateQuizButton
