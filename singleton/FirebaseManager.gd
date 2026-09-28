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
	parse_data(UserData)
	LoadingOverlay.FetchingSending_data.emit(false)

func logout_account():
	Firebase.Auth.logout()
	UserData.clear()
	print("Logged out and userdata wipped")
	SceneTransition.change_scene_to_packed(Global.AUTH_MENU)

#############################################################
################## UserData #################################
#############################################################

var Role : int # 0 = Student, 1 = Teacher, 2 = Abnormal
var Username : String
var Email : String
var Register_Time : Dictionary[String,int]

func parse_data(user_data : Dictionary) -> void:
	Role = user_data["Role"]
	Username = user_data["Username"]
	Email = user_data["Email"]
	Register_Time.merge(user_data["Register_Timestamp"]) 

##TODO add func called frequently to check new quiz result
