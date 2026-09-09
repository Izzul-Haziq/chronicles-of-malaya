extends Control

@onready var main_panel: Panel = $"Main Panel"
@onready var sign_up_panel: Panel = $"SignUp Panel"
@onready var log_in_panel: Panel = $"LogIn Panel"
@onready var back_button: Button = $"Back Button"

func _ready() -> void:
	sign_up_panel.auth_finished.connect(change_scene)
	log_in_panel.auth_finished.connect(change_scene)
	
	if Firebase.Auth.check_auth_file():
		change_scene()
	else:
		Firebase.Auth.login_succeeded.connect(log_in_panel.on_login_succeeded)

func change_scene() -> void:
	SceneTransition.change_scene_to_packed(Global.MAIN_MENU)

func _on_sign_up_button_pressed() -> void:
	main_panel.hide()
	back_button.show()
	sign_up_panel.show()


func _on_log_in_button_pressed() -> void:
	main_panel.hide()
	log_in_panel.show()
	back_button.show()



func _on_back_button_pressed() -> void:
	log_in_panel.hide()
	sign_up_panel.hide()
	back_button.hide()
	main_panel.show()
	pass # Replace with function body.


func _on_button_pressed() -> void:
	FirebaseManager.logout_account()
	pass # Replace with function body.
