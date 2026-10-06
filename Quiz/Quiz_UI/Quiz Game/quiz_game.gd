extends Control

@onready var card_track: Card_Track = $Card_Track

var q_id : String = "5e786a81c70b92b3f002"

var Quiz : Dictionary

var Questions : Array
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	await get_quiz_dict()
	Questions = Quiz["questions"]
	
	for q in Questions:
		init_card(q)

func get_quiz_dict():
	LoadingOverlay.is_loading(true)
	Quiz = await FirebaseManager.get_quiz(q_id)
	LoadingOverlay.is_loading(false)

var questions_card_node = preload("uid://bk2b5dcjwvcd4")
func init_card(question_dict : Dictionary):
	var initialized_card : questions_card = questions_card_node.instantiate()
	initialized_card.setup(question_dict)
	
	card_track.add_card(initialized_card)
	
