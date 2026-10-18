extends Panel

signal auth_finished
@onready var view_password: CheckButton = %ViewPassword
@onready var password_line_edit: LineEdit = %PasswordLineEdit

func _ready():
	Firebase.Auth.login_failed.connect(on_login_failed)
	view_password.toggled.connect(_password_view)
	_password_view(true)

func _password_view(toggle):
	view_password.button_pressed = toggle
	password_line_edit.secret = toggle

func on_login_succeeded(auth):
	Firebase.Auth.save_auth(auth)
	
	auth_finished.emit()


func on_login_failed(error_code, message):
	print(error_code)
	print(message)
	%StatusLabel.text = message
	Global.disable_UI([%EmailLineEdit, %PasswordLineEdit, %LogInButton], false)


func _on_log_in_button_pressed():
	var email = %EmailLineEdit.text
	var password = %PasswordLineEdit.text
	%StatusLabel.text = ""
	Firebase.Auth.login_with_email_and_password(email, password)
	Global.disable_UI([%EmailLineEdit, %PasswordLineEdit, %LogInButton], true)
