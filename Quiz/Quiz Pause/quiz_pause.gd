extends Control
@onready var resume_button: Button = %ResumeButton
@onready var settings_button: Button = %SettingsButton
@onready var main_menu_button: Button = %MainMenuButton
@onready var settings: Control = %Settings

func _ready() -> void:
	hide()
	main_menu_button.pressed.connect(ConfirmScreen.show_confirm.bind(main_menu, "Adakah anda pasti anda mahu keluar?"))
	settings_button.pressed.connect(settings.show)
	resume_button.pressed.connect(resume)

func main_menu():
	SceneTransition.change_scene_to_packed(Global.QUIZ_MAIN)
	pass

func resume():
	hide()

func pause():
	show()
