extends Node

var UserData : Dictionary

signal Data_Updated
signal SignUp_Data
signal Log_in_success

func _ready():
	Firebase.Auth.login_succeeded.connect(pull_userdata)
	SignUp_Data.connect(pull_userdata)
	if Firebase.Auth.check_auth_file():
		LoadingOverlay.Authenticationing.emit(true)
		print("Auth file exist")
	else:
		print("Auth file not found")
	

func pull_userdata(_Auths = "null"):
	LoadingOverlay.Authenticationing.emit(false)
	LoadingOverlay.FetchingSending_data.emit(true)
	Log_in_success.emit()
	var auth = Firebase.Auth.auth
	if auth.localid:
		var collection : FirestoreCollection = Firebase.Firestore.collection("users")
		var document = await collection.get_doc(auth.localid)
		if document:
			for key in document.keys():
				var value = document.get_value(key)
				print(key, " : ", value)
				UserData.set(key, value)
			#UserData = document
		elif document:
			print(document.error)
		else:
			print("No User found")
	print(UserData)
	Data_Updated.emit()
	LoadingOverlay.FetchingSending_data.emit(false)

func logout_account():
	Firebase.Auth.logout()
	UserData.clear()
	print("Logged out and userdata wipped")
	#TransationMenu.change_scene_to_file("res://Authentication/Auth_Menu/auth_menu.tscn", 2)
