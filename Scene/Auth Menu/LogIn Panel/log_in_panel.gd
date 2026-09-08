extends Panel


func _ready():
	if !Firebase.Auth.check_auth_file():
		Firebase.Auth.login_succeeded.connect(on_login_succeeded)
	Firebase.Auth.login_failed.connect(on_login_failed)

func on_login_succeeded(auth):
	Firebase.Auth.save_auth(auth)
	#TransationMenu.change_scene_to_file("res://Menu/Main_Menu/main_menu.tscn")


func on_login_failed(error_code, message):
	print(error_code)
	print(message)
	%StateLabel.text = message
	Global.disable_UI([%EmailLineEdit, %PasswordLineEdit, %LogInButton], false)


func _on_log_in_button_pressed():
	var email = %EmailLineEdit.text
	var password = %PasswordLineEdit.text
	Firebase.Auth.login_with_email_and_password(email, password)
	Global.disable_UI([%EmailLineEdit, %PasswordLineEdit, %LogInButton], true)
