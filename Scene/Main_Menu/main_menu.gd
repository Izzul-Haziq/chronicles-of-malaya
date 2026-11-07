extends Control

func _on_start_button_pressed() -> void:
	#%StartMenu.show()
	%StartMenu.animation_trigger(true)


func _on_settings_button_pressed() -> void:
	%Settings.show()


func _on_exit_button_pressed() -> void:
	Global.close_app()


func _on_logout_button_pressed() -> void:
	FirebaseManager.logout_account()
	

@onready var version_label: Label = %VersionLabel
@onready var test: Button = $test
@onready var username: Label = %Username
@onready var profile: Button = $Profile
func _ready() -> void:
	FirebaseManager.Data_Updated.connect(update_user)
	profile.pressed.connect(OS.shell_open.bind("https://chronicles-of-malaya.web.app/#/student"))
	test.connect("pressed", go_to_test)
	
	var game_version: String = ProjectSettings.get_setting("application/config/version", "1.0.0")
	version_label.text = "Pre-Alpha Ver. " + game_version

func go_to_test():
	#SceneTransition.change_scene_to_packed(Global.QUIZ_GAME)
	Global._measure_teacher()

func update_user():
	username.text = FirebaseManager.Username
