extends Control

var quiz_data : Dictionary

var questions : Array

# Called when the node enters the scene tree for the first time.
@onready var upload: Button = $upload
func _ready() -> void:
	upload.connect("pressed", _test_get_result)
	
	
	
	return
	#quiz_data.set("CreatorID", "mDTqNgHdxVNeiZe4qUGx5uLiE822")
	##quiz_data.set("Date_Created", "date?") #TODO need global function to handle this data
	#
	#quiz_data.set("Description", "Test quiz")
	#quiz_data.set("Question_Amount", 1)
	#quiz_data.set("Quiz_Name", "Test 1")
	#quiz_data.set("Visibility", 0)
	#
	#var questions_1 : Dictionary = {
		#"correct_option_id": "b",
		#"explanation": "Francis Light memperoleh Pulau Pinang daripada Sultan Kedah pada tahun 1786 sebagai pangkalan perdagangan British.",
		#"image_url": null,
		#"options": [
			#{"id": "a", "text": "Stamford Raffles"},
			#{"id": "b", "text": "Francis Light"},
			#{"id": "c", "text": "J.W.W. Birch"},
			#{"id": "d", "text": "Frank Swettenham"},
		#],
		#"order": 2,
		#"points": 1,
		#"question": "Siapakah yang mewakili Syarikat Hindia Timur British dalam perolehan Pulau Pinang daripada Sultan Kedah pada tahun 1786?",
		#"type": "single",
	#}
	#
	#questions.append(questions_1)
	#
	#quiz_data.set("questions", questions)
	#
	#setup_question_card()
	#setup_question_card()
	#setup_question_card()
	#
	#FirebaseManager.upload_quiz(quiz_data)

var questions_card_node = preload("uid://bk2b5dcjwvcd4")
func setup_question_card():
	for q in questions:
		init_card(q)

@onready var card_track: Card_Track = $Card_Track
func init_card(question_dict : Dictionary):
	var initialized_card : questions_card = questions_card_node.instantiate()
	initialized_card.setup(question_dict)
	
	card_track.add_card(initialized_card)
	#add_child(initialized_card)

func _test_get_result():
	var results = await FirebaseManager.list_results("63678d3430a8510d5b90", Firebase.Auth.auth.localid)
	print(results)

func _test_questions() -> void:
	quiz_data = await FirebaseManager.get_quiz("0b50097d53773cf8624a")
	questions = quiz_data["questions"]
	setup_question_card()

func _test_upload() -> void:
	var uid: String = Firebase.Auth.auth.localid
	var quiz := {
		"id": "",                              # empty = brand new quiz
		"name": "Kesultanan Melaka",
		"teacherId": uid,#"PUT_YOUR_UID_HERE",      # your signed-in user ID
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
				"explanation" : "idk",
				"image_url" : "",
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
				"explanation" : "idk",
				"image_url" : "",
			},
		],
	}

	var saved_id: String = await FirebaseManager.upload_quiz(quiz)
	print("Saved quiz id: ", saved_id)          # "" means it failed
	
	var quiz2: Dictionary = await FirebaseManager.get_quiz(saved_id)
	quiz2.name = "Kesultanan Melaka (edited)"
	quiz2.questions.remove_at(1)                # delete the second question
	await FirebaseManager.upload_quiz(quiz2)
