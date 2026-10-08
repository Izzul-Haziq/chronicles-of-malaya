extends Control

@onready var class_button: Button = %ClassButton
func _ready() -> void:
	if FirebaseManager.Role == 0:
		class_button.text = "Join Class"
		##TODO check if in class
	elif FirebaseManager.Role == 1:
		class_button.disabled = false
		class_button.text = "Manage Class"
		class_button.pressed.connect(_is_teacher)

func _is_teacher():
	SceneTransition.change_scene_to_packed(Global.QUIZ_MANAGE)

func _on_ch_quiz_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.QUIZ_MENU, 2.5)


func _on_back_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.MAIN_MENU, 2.0)
