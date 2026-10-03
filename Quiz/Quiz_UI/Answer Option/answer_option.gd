extends PanelContainer
class_name Answer_Option

@onready var icon_label: Label = %Icon
@onready var answer_text: Label = %AnswerText
@onready var button: Button = %Button

var question_type = "single"
var question_id : String
var question_text : String
var button_group : ButtonGroup

func setup(id:String, text:String, type:String, group:ButtonGroup = null):
	question_id = id
	question_text = text
	question_type = type
	if group:
		button_group = group

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if question_text: answer_text.text = question_text
	
	update_icon(button.button_pressed)
	button.connect("toggled", update_icon)
	
	button.button_group = button_group

func update_icon(toggle: bool) -> void:
	if question_type == "single":
		icon_label.text = "○" if !toggle else "⦿"
	elif question_type == "multiple":
		icon_label.text = "☐" if !toggle else "\u2611"
	else:
		icon_label.text = "-"

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass
