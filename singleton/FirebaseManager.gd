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
	var auth = Firebase.Auth.auth ##TODO this might cause some error, need retry
	uid = auth.localid
	if auth.localid:
		#var collection : FirestoreCollection = Firebase.Firestore.collection("users")
		#var document = await collection.get_doc(auth.localid)
		var document = null
		var try : int = 0
		while !document and try <= 5:
			document = await _get_data("users", auth.localid)
			try += 1
			print("pull data try: ", try)
		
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

func _get_data(col : String, doc : String):
	var collection : FirestoreCollection = Firebase.Firestore.collection(col)
	var document = await collection.get_doc(doc)
	return document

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
var uid : String

func parse_data(user_data : Dictionary) -> void:
	Role = user_data["Role"]
	Username = user_data["Username"]
	Email = user_data["Email"]
	Register_Time.merge(user_data["Register_Timestamp"]) 

##TODO add func called frequently to check new quiz result

###############################################
########### Quiz Related ##################
##############################################
const QUIZZES := "quizzes"
const RESULTS := "results"
const TEACHER_FIELD := "teacherId"    # change if your quiz docs use another name (e.g. creatorId)


# ---------------------------------------------------------------- READ

# Whole quiz: quiz fields + "questions" array. Returns {} if it doesn't exist.
func get_quiz(quiz_id: String) -> Dictionary:
	var col: FirestoreCollection = Firebase.Firestore.collection(QUIZZES)
	var doc = await col.get_doc(quiz_id)
	if not doc is FirestoreDocument:
		push_error("FirestoreService: quiz '%s' not found" % quiz_id)
		return {}

	var quiz := FsCodec.doc_to_dict(doc)
	quiz["id"] = quiz_id

	var q_docs: Array = await _query_question_docs(quiz_id)
	var questions: Array = []
	for q_doc in q_docs:
		var q := FsCodec.doc_to_dict(q_doc)
		q["id"] = q_doc.doc_name
		questions.append(q)
	quiz["questions"] = questions
	return quiz


# Quiz documents only (no questions), for browse screens.
func list_quizzes(teacher_id: String) -> Array:
	var query := FirestoreQuery.new()
	query.from(QUIZZES)
	query.where(TEACHER_FIELD, FirestoreQuery.OPERATOR.EQUAL, teacher_id)
	var docs : Array = await _run_query(query)
	if not docs is Array:
		push_error("FirebaseManager: list_quizzes failed for '%s'" % teacher_id)
		return []
	var list := _docs_to_dicts(docs)
	list.sort_custom(func(a, b): return _time_unix(a, "updated_at") > _time_unix(b, "updated_at"))   # newest first
	return list


# ------------------------------------------------------ CREATE / UPDATE

# Upsert. quiz = { "id": "" or existing, ...fields..., "questions": [ {...} ] }
# Returns the quiz id on success, "" on failure.
func upload_quiz(quiz: Dictionary) -> String:
	var data := quiz.duplicate(true)
	var questions: Array = data.get("questions", [])
	data.erase("questions")
	data.erase("updated_at")          # server sets this, never send the old value

	var quiz_id: String = data.get("id", "")
	data.erase("id")
	if quiz_id == "":
		quiz_id = _new_id()

	# 1. quiz document
	var quiz_col: FirestoreCollection = Firebase.Firestore.collection(QUIZZES)
	if not await _upsert_doc(quiz_col, quiz_id, data):
		push_error("FirestoreService: failed to save quiz '%s'" % quiz_id)
		return ""

	# 2. questions
	var q_col: FirestoreCollection = Firebase.Firestore.collection("%s/%s/questions" % [QUIZZES, quiz_id])
	var kept_ids: Array = []
	for i in questions.size():
		var q: Dictionary = questions[i].duplicate(true)
		var q_id: String = q.get("id", "")
		q.erase("id")
		if q_id == "":
			q_id = _new_id()
		q["order"] = i + 1
		if not await _upsert_doc(q_col, q_id, q):
			push_error("FirestoreService: failed to save question '%s'" % q_id)
			return ""
		kept_ids.append(q_id)

	# 3. remove questions deleted in the editor
	await _delete_questions_except(quiz_id, kept_ids)

	# 4. stamp update time last
	if not await _stamp_server_time(quiz_col, quiz_id, "updated_at"):
		push_warning("FirestoreService: quiz '%s' saved but updated_at was not stamped" % quiz_id)
	return quiz_id


# ------------------------------------------------------------- DELETE

# Firestore does not delete subcollections with the parent, so questions go first.
func delete_quiz(quiz_id: String) -> bool:
	await _delete_questions_except(quiz_id, [])
	var col: FirestoreCollection = Firebase.Firestore.collection(QUIZZES)
	var doc = await col.get_doc(quiz_id)
	if not doc is FirestoreDocument:
		return false
	await col.delete(doc)
	return true


# ------------------------------------------------------------ RESULTS

func add_result(data: Dictionary) -> bool:
	var result_id := _new_id()
	var col: FirestoreCollection = Firebase.Firestore.collection(RESULTS)
	var created = await col.add(result_id, data)
	if not created is FirestoreDocument:
		return false
	await _stamp_server_time(col, result_id, "submitted_at")
	return true


func list_results(quiz_id: String, teacher_id: String) -> Array:
	var query := FirestoreQuery.new()
	query.from(RESULTS)
	query.where("quizId", FirestoreQuery.OPERATOR.EQUAL, quiz_id, FirestoreQuery.OPERATOR.AND)
	query.where("teacherId", FirestoreQuery.OPERATOR.EQUAL, teacher_id)    # last one stays chain = -1
	var docs: Array = await _run_query(query)       # or your existing await Firebase.Firestore.query(query) line
	if not docs is Array:
		push_error("FirebaseManager: list_results failed for quiz '%s'" % quiz_id)
		return []
	var list := _docs_to_dicts(docs)
	list.sort_custom(func(a, b): return _time_unix(a, "submitted_at") > _time_unix(b, "submitted_at"))
	return list

func list_results_student(quiz_id: String, student_id: String) -> Array:
	var query := FirestoreQuery.new()
	query.from(RESULTS)
	query.where("quizId", FirestoreQuery.OPERATOR.EQUAL, quiz_id, FirestoreQuery.OPERATOR.AND)
	query.where("studentId", FirestoreQuery.OPERATOR.EQUAL, student_id)    # last one stays chain = -1
	var docs: Array = await _run_query(query)       # or your existing await Firebase.Firestore.query(query) line
	if not docs is Array:
		push_error("FirebaseManager: list_results failed for quiz '%s'" % quiz_id)
		return []
	var list := _docs_to_dicts(docs)
	list.sort_custom(func(a, b): return _time_unix(a, "submitted_at") > _time_unix(b, "submitted_at"))
	return list


# ------------------------------------------------------------ HELPERS

func _new_id() -> String:
	return Crypto.new().generate_random_bytes(10).hex_encode()


# Update if the doc exists, create it if not.
func _upsert_doc(col: FirestoreCollection, doc_id: String, data: Dictionary) -> bool:
	var existing = await col.get_doc(doc_id)
	if existing is FirestoreDocument:
		for key in data:
			existing.add_or_update_field(key, data[key])
		var res = await col.update(existing)
		return res is FirestoreDocument
	var created = await col.add(doc_id, data)
	return created is FirestoreDocument


func _stamp_server_time(col: FirestoreCollection, doc_id: String, field: String) -> bool:
	var doc = await col.get_doc(doc_id)
	if not doc is FirestoreDocument:
		return false
	doc.add_field_transform(ServerTimestampTransform.new(doc_id, true, field))
	var res = await col.commit(doc)
	return res is FirestoreDocument


func _query_question_docs(quiz_id: String) -> Array:
	var query := FirestoreQuery.new()
	query.from("questions")
	query.sub_collection_path = "%s/%s" % [QUIZZES, quiz_id]
	query.order_by("order")
	return await _run_query(query)


func _delete_questions_except(quiz_id: String, keep_ids: Array) -> void:
	var col: FirestoreCollection = Firebase.Firestore.collection("%s/%s/questions" % [QUIZZES, quiz_id])
	for doc in await _query_question_docs(quiz_id):
		if not keep_ids.has(doc.doc_name):
			await col.delete(doc)


func _docs_to_dicts(docs: Array) -> Array:
	var out: Array = []
	for doc in docs:
		var d := FsCodec.doc_to_dict(doc)
		d["id"] = doc.doc_name
		out.append(d)
	return out

func _time_unix(d: Dictionary, field: String) -> int:
	var v = d.get(field)
	if v is Dictionary and not v.is_empty():
		return int(Time.get_unix_time_from_datetime_dict(v))
	if v is String and v != "":
		return int(Time.get_unix_time_from_datetime_string(v.substr(0, 19)))   # cut off fraction and Z
	return 0

func _run_query(query: FirestoreQuery) -> Array:
	var docs = await Firebase.Firestore.query(query)
	if not docs is Array:
		push_error("FirebaseManager: query failed")
		return []
	return docs
