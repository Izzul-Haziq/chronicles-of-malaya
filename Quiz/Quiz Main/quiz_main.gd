extends Control

@onready var join_button: Button = %JoinButton
@onready var quizzes_button: Button = %QuizzesButton
@onready var class_join: PanelContainer = %ClassJoin
func _ready() -> void:
	join_button.pressed.connect(class_join.class_join_popup.show)
	join_button.pressed.connect(button_update)
	button_update()

func button_update():
	if FirebaseManager.Role == 0:
		if !FirebaseManager.UserData.get("TeacherID").is_empty():
			join_button.disabled = true
			join_button.text = "Assigned"
			quizzes_button.disabled = false
			quizzes_button.pressed.connect(_is_student)
		else:
			join_button.text = "Join Class"
			join_button.disabled = false
			quizzes_button.disabled = true
		##TODO check if in class
	elif FirebaseManager.Role == 1:
		join_button.hide()
		quizzes_button.disabled = false
		quizzes_button.text = "Manage Class"
		quizzes_button.pressed.connect(_is_teacher)

func _is_teacher():
	SceneTransition.change_scene_to_packed(Global.QUIZ_MANAGE)

func _is_student():
	SceneTransition.change_scene_to_packed(Global.QUIZZES)

func _on_ch_quiz_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.QUIZ_MENU, 2.5)


func _on_back_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.MAIN_MENU, 2.0)
