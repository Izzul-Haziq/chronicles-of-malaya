extends PanelContainer
class_name questions_card

#var question_ID : String

@export_enum("single", "multiple") var question_type : String

var question_number : int
var points : int
var correct_option_id : String

var question : String
var image_url : String

var options : Array #id ,text

var explanation : String = ""

func setup(question_dict : Dictionary):
	#question_ID = ID
	question_type = question_dict["type"] #
	question_number = question_dict["order"]
	points = question_dict["points"]
	correct_option_id = question_dict["correct_option_id"]
	question = question_dict["question"]
	options = question_dict["options"]
	explanation = question_dict["explanation"] #
	
	if question_dict["image_url"]: image_url = question_dict["image_url"]

@onready var qnumber: Label = %Qnumber
@onready var image_diagram: TextureRect = %ImageDiagram
@onready var question_text: Label = %QuestionText
@onready var answer_container: VBoxContainer = %AnswerContainer


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	qnumber.text = "Question %d" % question_number
	if image_url: get_image()
	question_text.text = question
	
	show_options()

func get_image():
	pass

var Options_node : Array[Answer_Option]
func show_options():
	var group : ButtonGroup = ButtonGroup.new() if question_type == "single" else null
	
	for answers in options:
		init_options(answers, group)
	
	#for questions in options:
		#init_options(question, options[question], group)
	
	##TODO do shuffle the node child


var Answer_Opt = preload("uid://btnbdbwfwl7ap")
func init_options(answer_option : Dictionary, button_group:ButtonGroup):
	var init_Opt : Answer_Option = Answer_Opt.instantiate()
	var id = answer_option["id"]
	var text = answer_option["text"]
	init_Opt.setup(id, text, question_type, button_group)
	
	answer_container.add_child(init_Opt)
	Options_node.append(init_Opt)

func get_selected_ids() -> Array:
	var ids: Array = []
	for opt in answer_container.get_children():
		if opt.is_selected():
			ids.append(opt.answer_id)
	return ids

func sumbit():
	pass #this called when player submit
