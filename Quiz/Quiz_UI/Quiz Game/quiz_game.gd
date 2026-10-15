extends Control
class_name Quiz_Game

@onready var card_track: Card_Track = $Card_Track

var q_id : String
var Quiz : Dictionary
var Questions : Array
# Called when the node enters the scene tree for the first time.

func setup(quiz_id : String):
	q_id = quiz_id

func _ready() -> void:
	q_id = await QuizManager.get_quiz_game()
	if !q_id:
		return
	await get_quiz_dict()
	Questions = Quiz["questions"]
	
	for q in Questions:
		init_card(q)

func get_quiz_dict():
	LoadingOverlay.is_loading(true)
	Quiz = await QuizManager.load_quiz_with_retry(q_id)
	LoadingOverlay.is_loading(false)

var questions_card_node = preload("uid://bk2b5dcjwvcd4")
func init_card(question_dict : Dictionary):
	var initialized_card : questions_card = questions_card_node.instantiate()
	initialized_card.setup(question_dict)
	
	card_track.add_card(initialized_card)
	
