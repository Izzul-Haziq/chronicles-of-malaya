extends Control

@onready var card_track: Card_Track = %Card_Track
@export var info: Button
@export var add_question: Button
@onready var q_name_line_edit: LineEdit = %Q_NameLineEdit
@onready var quiz_data_panel: PanelContainer = %Quiz_Data_panel
@export var save_n_quit: Button

var Quiz_Dict : Dictionary

func setup(quiz_id : String):
	Quiz_Dict = await FirebaseManager.get_quiz(quiz_id)

var quiz_name : String
var questions : Array[Dictionary]

func _ready() -> void:
	if Quiz_Dict != {}:
		q_name_line_edit.text = Quiz_Dict["name"]
		questions = Quiz_Dict["questions"]
		for q in questions:
			initialize_question_card(q)
	
	add_question.pressed.connect(add_card)
	info.pressed.connect(quiz_data_panel.show)
	save_n_quit.pressed.connect(upload)
	

func add_card():
	initialize_question_card({})

var questions_cards : Array[edit_questions_card]
var QUESTION_EDIT_CARD = load("uid://bmas1chm7fgte")
func initialize_question_card(question_dict : Dictionary):
	var initialized_card : edit_questions_card = QUESTION_EDIT_CARD.instantiate()
	initialized_card.setup(question_dict)
	
	card_track.add_card(initialized_card)
	
	questions_cards.append(initialized_card)
	initialized_card.delete.pressed.connect(delete_card.bind(initialized_card))

func delete_card(card_node : edit_questions_card):
	questions_cards.erase(card_node)
	card_track.remove_card(card_node)

func upload():
	LoadingOverlay.is_loading(true)
	questions.clear()
	for q in questions_cards:
		questions.append(q.submit())
	
	Quiz_Dict = {
		"id" : "",
		"name" : q_name_line_edit.text,
		"teacherId" : Firebase.Auth.auth.localid,
		"questions" : questions
	}
	var new_id = await FirebaseManager.upload_quiz(Quiz_Dict)
	LoadingOverlay.is_loading(false)
	print("Quiz success upload : ", new_id)
