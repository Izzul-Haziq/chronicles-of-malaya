extends Panel
@onready var teacher_check_box: CheckBox = %TeacherCheckBox

signal auth_finished
@onready var view_button_check: CheckButton = %ViewButtonCheck
@onready var password_line_edit: LineEdit = %PasswordLineEdit

func _ready() -> void:
	Firebase.Auth.signup_succeeded.connect(on_signup_succeeded)
	Firebase.Auth.signup_failed.connect(on_signup_failed)
	
	hidden.connect(panel_hidden)
	view_button_check.toggled.connect(_password_view)
	_password_view(true)

func _password_view(toggle):
	view_button_check.button_pressed = toggle
	password_line_edit.secret = toggle

func on_signup_succeeded(auths) -> void:
	Firebase.Auth.save_auth(auths)

	var Auth = Firebase.Auth.auth
	if Auth.localid:
		var collection : FirestoreCollection = Firebase.Firestore.collection("users")
		var username = %UsernameLineEdit.text
		var email = %EmailLineEdit.text
		
		var data : Dictionary
		if teacher_check_box.button_pressed:
			data = {
				"Username" : username,
				"Email" : email,
				"Role" : 1,
				"TeacherCode" : "",
			}
		else:
			data = {
				"Username" : username,
				"Email" : email,
				"Role" : 0,
				"Result" : [],
				"TeacherID" : []
			}
		
		var new_user_doc = await collection.add(Auth.localid,data)
		
		var timestamp_transform = ServerTimestampTransform.new(
			Auth.localid,
			true,
			"Register_Timestamp"
		)
		new_user_doc.add_field_transform(timestamp_transform)
		
		await collection.commit(new_user_doc)
		FirebaseManager.SignUp_Data.emit()
		LoadingOverlay.Authenticationing.emit(false)
		
		auth_finished.emit()


func on_signup_failed(error_code, message) -> void:
	print(error_code)
	print(message)
	%StatusLabel.text = "Signup failed. Error %s" % message
	LoadingOverlay.Authenticationing.emit(false)
	Global.disable_UI([%UsernameLineEdit, %EmailLineEdit, %PasswordLineEdit, %SignupButton], false)


func _on_signup_button_pressed() -> void:
	var email = %EmailLineEdit.text
	var password = %PasswordLineEdit.text
	%StatusLabel.text = ""
	Firebase.Auth.signup_with_email_and_password(email, password)
	LoadingOverlay.Authenticationing.emit(true)
	Global.disable_UI([%UsernameLineEdit, %EmailLineEdit, %PasswordLineEdit, %SignupButton], true)

func panel_hidden():
	%StatusLabel.text = ""
