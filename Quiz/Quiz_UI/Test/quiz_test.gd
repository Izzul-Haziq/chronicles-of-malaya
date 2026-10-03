extends Control

var quiz_data : Dictionary

var questions : Dictionary[String,Dictionary]

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	quiz_data.set("CreatorID", "mDTqNgHdxVNeiZe4qUGx5uLiE822")
	#quiz_data.set("Date_Created", "date?") #TODO need global function to handle this data
	
	quiz_data.set("Description", "Test quiz")
	quiz_data.set("Question_Amount", 1)
	quiz_data.set("Quiz_Name", "Test 1")
	quiz_data.set("Visibility", 0)
	
	var questions_1 : Dictionary = {
		"correct_option_id": "b",
		"explanation": "Francis Light memperoleh Pulau Pinang daripada Sultan Kedah pada tahun 1786 sebagai pangkalan perdagangan British.",
		"image_url": null,
		"options": [
			{"id": "a", "text": "Stamford Raffles"},
			{"id": "b", "text": "Francis Light"},
			{"id": "c", "text": "J.W.W. Birch"},
			{"id": "d", "text": "Frank Swettenham"},
		],
		"order": 2,
		"points": 1,
		"question": "Siapakah yang mewakili Syarikat Hindia Timur British dalam perolehan Pulau Pinang daripada Sultan Kedah pada tahun 1786?",
		"type": "single",
	}
	
	questions.set("lwI0quY71eKHaFR7SXnP", questions_1)
	
	quiz_data.set("questions", questions)
	
	setup_question_card()

var questions_card_node = preload("uid://bk2b5dcjwvcd4")
func setup_question_card():
	for q in questions:
		init_card(q, questions[q])

func init_card(ID: String,question_dict : Dictionary):
	var initialized_card : questions_card = questions_card_node.instantiate()
	initialized_card.setup(ID, question_dict)
	
	add_child(initialized_card)
