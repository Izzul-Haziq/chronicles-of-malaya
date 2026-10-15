extends PanelContainer
class_name Edit_Answer_Option

@onready var button: Button = %Button
@onready var icon_label: Label = %Icon
@onready var answer_edit: LineEdit = %AnswerEdit
@onready var delete: Button = %Delete

var question_type = "single"
var option_id : String
var question_text : String
var button_group : ButtonGroup

func setup(id:String, text:String, type:String, group:ButtonGroup = null):
	option_id = id
	question_text = text
	question_type = type
	if group:
		button_group = group


func _ready() -> void:
	if question_text: answer_edit.text = question_text
	
	update_icon(button.button_pressed)
	button.toggled.connect(update_icon)
	delete.pressed.connect(delete_node)
	
	button.button_group = button_group

func update_type(q_type:String, group:ButtonGroup):
	button_group = group
	button.button_group = group
	question_type = q_type
	
	button.button_pressed = false
	update_icon(button.button_pressed)

func update_icon(toggle: bool) -> void:
	if question_type == "single":
		icon_label.text = "○" if !toggle else "⦿"
	elif question_type == "multiple":
		icon_label.text = "☐" if !toggle else "\u2611"
	else:
		icon_label.text = "-"

func is_selected() -> bool:
	return button.button_pressed

func delete_node() -> void:
	queue_free()
