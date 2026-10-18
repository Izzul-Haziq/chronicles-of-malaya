extends PanelContainer
class_name edit_questions_card

@onready var question_edit: TextEdit = %QuestionEdit
@onready var image_diagram: TextureRect = %ImageDiagram
@onready var answer_container: VBoxContainer = %AnswerContainer
@onready var type_check: CheckBox = %TypeCheck
@onready var delete: Button = %Delete
@export var add_opt: Button

var id : String = ""
var type : String = "single"
var question : String = ""
var options : Array = []
var correct_option_id : Array = []
var points : int = 1
var image_url : String = ""
var explanantion : String = ""
var next_opt : int = 1

var Question_dict : Dictionary

func setup(Q_dict:Dictionary={}):
	if Q_dict == {}:
		return
	id = Q_dict["id"]
	type = Q_dict["type"]
	question = Q_dict["question"]
	options = Q_dict["options"]
	correct_option_id = Q_dict["correct_option_id"]
	points = Q_dict["points"]
	image_url = Q_dict["image_url"]
	next_opt = Q_dict["next_opt"]

func _ready() -> void:
	type_check.connect("toggled", _question_type_update)
	type_check.button_pressed = false if type == "single" else true
	_question_type_update(type_check.button_pressed) ##TODO this is weird
	
	question_edit.text = question
	show_options()
	set_selected_ids()
	
	add_opt.pressed.connect(_add_edit_opt)
	
	answer_container.child_entered_tree.connect(_limit_answer_opt)
	answer_container.child_exiting_tree.connect(_limit_answer_opt)
	

func _limit_answer_opt(_the_node : Node):
	var child_count = answer_container.get_child_count()
	var is_exiting = _the_node.is_queued_for_deletion() #Random ahh patch, whatever work
	if child_count > 4 or child_count == 4 and !is_exiting:
		add_opt.disabled = true
	else:
		add_opt.disabled = false
	print(child_count, is_exiting)

signal question_type_change(q_type:String, B_group:ButtonGroup)
var group : ButtonGroup
func _question_type_update(type_bool : bool):
	if type_bool:
		type = "multiple"
	else:
		type = "single"
	group = ButtonGroup.new() if type == "single" else null
	question_type_change.emit(type, group)

var Options_node : Array[Edit_Answer_Option]
func _add_edit_opt():
	var empty_opt : Dictionary
	empty_opt = {
		"id" : "o%d" % next_opt,
		"text" : "",
	}
	init_options(empty_opt, group)
	next_opt += 1

func show_options():
	for answers in options:
		init_options(answers, group)

var Edit_Opt = preload("uid://dsjwydia5m4ci")
func init_options(answer_option : Dictionary, button_group:ButtonGroup):
	var init_Opt : Edit_Answer_Option = Edit_Opt.instantiate()
	var opt_id = answer_option["id"]
	var text = answer_option["text"]
	init_Opt.setup(opt_id, text, type, button_group)
	
	answer_container.add_child(init_Opt)
	#Options_node.append(init_Opt)
	
	question_type_change.connect(init_Opt.update_type)

func set_selected_ids():
	for Opt : Edit_Answer_Option in answer_container.get_children():
		if Opt.option_id in correct_option_id:
			Opt.button.button_pressed = true

func get_selected_ids() -> Array:
	var ids: Array = []
	for opt : Edit_Answer_Option in answer_container.get_children():
		if opt.is_selected():
			ids.append(opt.option_id)
	return ids

func submit():
	question = question_edit.text
	correct_option_id = get_selected_ids()
	
	options.clear()
	for opt : Edit_Answer_Option in answer_container.get_children():
		var dict = {
			"id" : opt.option_id,
			"text" : opt.answer_edit.text
		}
		options.append(dict)
	
	
	Question_dict.set("id", id)
	Question_dict.set("type", type)
	Question_dict.set("question", question)
	Question_dict.set("options", options)
	Question_dict.set("correct_option_id", correct_option_id)
	Question_dict.set("points", points)
	Question_dict.set("image_url", image_url)
	Question_dict.set("explanation", explanantion)
	Question_dict.set("next_opt", next_opt)
	
	return Question_dict
	
