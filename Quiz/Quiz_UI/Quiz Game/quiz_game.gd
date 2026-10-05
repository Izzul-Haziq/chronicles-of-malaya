extends Control

@onready var card_track: Card_Track = $Card_Track

var Quiz : Dictionary

var Questions : Dictionary
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Questions = Quiz["questions"]
	
	for q in Questions:
		init_card(q, Questions[q])

var questions_card_node = preload("uid://bk2b5dcjwvcd4")

func init_card(ID: String,question_dict : Dictionary):
	var initialized_card : questions_card = questions_card_node.instantiate()
	initialized_card.setup(question_dict)
	
	card_track.add_card(initialized_card)
	
