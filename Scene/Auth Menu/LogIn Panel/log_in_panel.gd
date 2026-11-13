extends Panel

signal auth_finished
@onready var view_password: CheckButton = %ViewPassword
@onready var email_line_edit: LineEdit = %EmailLineEdit
@onready var password_line_edit: LineEdit = %PasswordLineEdit

func _ready():
	Firebase.Auth.login_failed.connect(on_login_failed)
	view_password.toggled.connect(_password_view)
	_password_view(true)
	email_line_edit.text_changed.connect(_on_text_changed)
	
	label_info.meta_clicked.connect(_on_meta_clicked)

func _password_view(toggle):
	view_password.button_pressed = toggle
	password_line_edit.secret = toggle

func _on_text_changed(new_text: String) -> void:
	# Save the user's current cursor position
	var current_caret = email_line_edit.caret_column
	
	# Force the text to lowercase
	email_line_edit.text = new_text.to_lower()
	
	# Restore the cursor position so it doesn't jump to the beginning/end
	email_line_edit.caret_column = current_caret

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

@onready var label_info: RichTextLabel = %LabelInfo
func _on_meta_clicked(meta: Variant) -> void:
	# Opens the URL passed from the BBCode in the OS browser
	#OS.shell_open(str(meta))
	Global.open_cct(str(meta))
