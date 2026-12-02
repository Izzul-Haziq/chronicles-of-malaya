extends Control

## Student-only screen. Teachers are sent to the teacher block screen from
## main_menu.gd, so this file has no Role 1 branch at all.

@onready var join_button: Button = %JoinButton
@onready var quizzes_button: Button = %QuizzesButton
@onready var class_join: PanelContainer = %ClassJoin


func _ready() -> void:
	# Student-only screen. If the account is not a known student — a teacher, or a
	# role that could not be read offline — leave before building anything.
	if Global.route_account():
		return

	join_button.pressed.connect(class_join.class_join_popup.show)
	join_button.pressed.connect(button_update)
	# Connected ONCE, here. button_update() runs again after a join, and
	# connecting inside it threw "Signal 'pressed' is already connected".
	quizzes_button.pressed.connect(_is_student)
	button_update()


## Only sets text and disabled state. Never connects signals.
func button_update():
	# FirebaseManager.TeacherID is the parsed array; the raw UserData field can be
	# null, which cannot be tested with is_empty().
	join_button.text = "Sertai Kelas"
	quizzes_button.disabled = FirebaseManager.TeacherID.is_empty()


func _is_student():
	SceneTransition.change_scene_to_packed(Global.QUIZZES)


func _on_ch_quiz_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.QUIZ_MENU, 2.5)


func _on_back_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.MAIN_MENU, 2.0)
