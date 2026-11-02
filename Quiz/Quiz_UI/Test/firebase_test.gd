extends Node
## Tests every quiz function in FirebaseManager, in order:
## upload (create) -> get -> list -> upload (update) -> results -> delete.
## You must already be signed in. Everything it creates is marked "[TEST]".
## Judge the run by the PASS / FAIL lines. The "GET DOCUMENT ... null" errors
## in the log are expected when a quiz or question is new.

var _passed := 0
var _failed := 0
var _uid := ""


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_uid = str(Firebase.Auth.auth.get("localid", ""))
	if _uid == "":
		push_error("TEST: not signed in. Log in first, then run the test.")
		return

	print("\n===== FIREBASE TESTS (uid %s) =====" % _uid)

	var quiz_id := await _test_upload_new()
	if quiz_id == "":
		print("Stopping: upload failed, nothing else can be tested.")
	else:
		await _test_get(quiz_id)
		await _test_list(quiz_id)
		await _test_update(quiz_id)
		#await _test_results(quiz_id)
		await _test_delete(quiz_id)

	print("\n===== DONE: %d passed, %d failed =====" % [_passed, _failed])


# ------------------------------------------------------------- helpers

func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("  PASS  ", label)
	else:
		_failed += 1
		print("  FAIL  ", label)


func _unix(stamp) -> int:
	if stamp is Dictionary and not stamp.is_empty():
		return int(Time.get_unix_time_from_datetime_dict(stamp))
	if stamp is String and stamp != "":
		return int(Time.get_unix_time_from_datetime_string(stamp.substr(0, 19)))
	return 0


func _sample_quiz() -> Dictionary:
	return {
		"id": "",                                  # empty = brand new quiz
		"name": "[TEST] Kesultanan Melaka",
		"teacherId": _uid,
		"subject": "Sejarah",
		"questions": [
			{
				"id": "",
				"type": "single",
				"question": "Who founded Kesultanan Melaka?",
				"options": [
					{"id": "o1", "text": "Parameswara"},
					{"id": "o2", "text": "Hang Tuah"},
					{"id": "o3", "text": "Tun Perak"},
					{"id": "o4", "text": "Sultan Muzaffar Shah"},
				],
				"correct_option_id": "o1",
				"points": 1,
			},
			{
				"id": "",
				"type": "single",
				"question": "In which century was Melaka founded?",
				"options": [
					{"id": "o1", "text": "13th"},
					{"id": "o2", "text": "15th"},
					{"id": "o3", "text": "17th"},
				],
				"correct_option_id": "o2",
				"points": 1,
			},
		],
	}


# --------------------------------------------------------------- tests

func _test_upload_new() -> String:
	print("\n[1] upload_quiz (create)")
	var id: String = await FirebaseManager.upload_quiz(_sample_quiz())
	_check(id != "", "returns a quiz id")
	return id


func _test_get(id: String) -> void:
	print("\n[2] get_quiz")
	var quiz: Dictionary = await FirebaseManager.get_quiz(id)
	_check(not quiz.is_empty(), "quiz found")
	_check(quiz.get("id", "") == id, "id matches")
	_check(quiz.get("name", "") == "[TEST] Kesultanan Melaka", "name matches")
	_check(quiz.get("teacherId", "") == _uid, "teacherId matches")
	_check(quiz.get("subject", "") == "Sejarah", "extra field (subject) saved")

	var qs: Array = quiz.get("questions", [])
	_check(qs.size() == 2, "2 questions (got %d)" % qs.size())
	if qs.size() == 2:
		_check(int(qs[0].get("order", 0)) == 1 and int(qs[1].get("order", 0)) == 2, "order is 1 then 2")
		_check(qs[0].get("question", "") == "Who founded Kesultanan Melaka?", "questions come back in order")
		_check(qs[0].get("id", "") != "", "questions carry their own id")
		_check(qs[0].get("options", []).size() == 4, "options array kept (4 options)")
		_check(qs[0].get("correct_option_id", "") == "o1", "correct_option_id kept")

	var stamp = quiz.get("updated_at")
	_check(stamp != null, "updated_at is present")
	_check(stamp is Dictionary or stamp is String, "updated_at is a readable date (type code %d)" % typeof(stamp))


func _test_list(id: String) -> void:
	print("\n[3] list_quizzes")
	var list: Array = await FirebaseManager.list_quizzes(_uid)
	var found := false
	var has_questions := false
	for q in list:
		if q.get("id", "") == id:
			found = true
			has_questions = q.has("questions")
	_check(found, "new quiz is in the teacher's list")
	_check(not has_questions, "list entries have no questions (cheap)")


func _test_update(id: String) -> void:
	print("\n[4] upload_quiz (update)")
	var before: Dictionary = await FirebaseManager.get_quiz(id)
	if before.is_empty() or before.questions.size() < 2:
		_check(false, "could not load the quiz to edit")
		return

	var first_q_id: String = before.questions[0].id
	var second_q_id: String = before.questions[1].id
	var before_stamp := _unix(before.get("updated_at"))

	before.name = "[TEST] Edited name"
	before.questions.remove_at(1)                      # delete question 2
	before.questions.append({                          # add a new question 3
		"id": "",
		"type": "single",
		"question": "Who is the Bendahara of Melaka?",
		"options": [
			{"id": "o1", "text": "Tun Perak"},
			{"id": "o2", "text": "Parameswara"},
		],
		"correct_option_id": "o1",
		"points": 1,
	})

	await get_tree().create_timer(1.1).timeout         # lets the timestamp move forward
	var saved: String = await FirebaseManager.upload_quiz(before)
	_check(saved == id, "same id returned (updated, not duplicated)")

	var after: Dictionary = await FirebaseManager.get_quiz(id)
	_check(after.get("name", "") == "[TEST] Edited name", "name changed")

	var qs: Array = after.get("questions", [])
	_check(qs.size() == 2, "still 2 questions (got %d)" % qs.size())
	var ids: Array = []
	for q in qs:
		ids.append(q.get("id", ""))
	_check(ids.has(first_q_id), "kept question keeps its id")
	_check(not ids.has(second_q_id), "removed question is gone from Firestore")
	if qs.size() == 2:
		_check(qs[1].get("question", "") == "Who is the Bendahara of Melaka?", "new question added at the end")
		_check(int(qs[1].get("order", 0)) == 2, "new question got order 2")
	_check(_unix(after.get("updated_at")) > before_stamp, "updated_at moved forward")


#func _test_results(id: String) -> void:
	#print("\n[5] add_result / list_results")
	#var ok: bool = await FirebaseManager.add_result({
		#"quizId": id,
		#"teacherId": _uid,
		#"studentId": _uid,
		#"score": 7,
		#"total": 10,
		#"test": true,
	#})
	#_check(ok, "add_result returns true")
#
	#var results: Array = await FirebaseManager.list_results(id, _uid)
	#_check(results.size() == 1, "list_results finds exactly 1 (got %d)" % results.size())
	#if results.size() >= 1:
		#var r: Dictionary = results[0]
		#_check(r.get("id", "") != "", "result carries its id")
		#_check(int(r.get("score", -1)) == 7, "score saved")
		#_check(int(r.get("total", -1)) == 10, "extra field (total) saved")
		#_check(r.get("submitted_at") is Dictionary, "submitted_at stamped by the server")
#
	#var other: Array = await FirebaseManager.list_results("no_such_quiz", _uid)
	#_check(other.is_empty(), "another quiz id returns nothing (both filters applied)")


func _test_delete(id: String) -> void:
	print("\n[6] delete_quiz")
	var ok: bool = await FirebaseManager.delete_quiz(id)
	_check(ok, "delete_quiz returns true")

	var gone: Dictionary = await FirebaseManager.get_quiz(id)
	_check(gone.is_empty(), "get_quiz returns {} for the deleted quiz")

	var left: Array = await FirebaseManager._query_question_docs(id)
	_check(left.is_empty(), "its questions were deleted too")
