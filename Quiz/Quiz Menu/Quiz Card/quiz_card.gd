@tool
extends Control
class_name quiz_card

@export var quiz_ID : String

@export var Quiz_name : String
@export var is_locked : bool = false
@export_tool_button("Update") var update_call : Callable = update
@onready var enter: Button = %Enter

var Quiz_Dict : Dictionary

func setup(quiz_dict : Dictionary): #THIS dict doesnt contain questions arrays
	quiz_ID = quiz_dict["id"]
	Quiz_name = quiz_dict["name"]
	Quiz_Dict = quiz_dict

func _ready() -> void:
	update()
	#enter.pressed.connect(enter_quiz)
	
	if not Engine.is_editor_hint() and Quiz_Dict != {}:
		button_setup()

func button_setup():
	if Quiz_Dict["teacherId"] == FirebaseManager.uid:
		enter.text = "Edit"
		enter.pressed.connect(edit_quiz)
	else:
		enter.pressed.connect(enter_quiz)
		

@onready var title_label: Label = %TitleLabel
@onready var progress_label: Label = %ProgressLabel
@onready var lock: Control = $Lock
func update() -> void:
	title_label.text = Quiz_name
	lock.visible = is_locked
	if not Engine.is_editor_hint():
		if FirebaseManager.uid == Quiz_Dict.get("teacherId"):
			progress_label.text = "Last updated: %s" %[FirebaseManager.format_time_short(Quiz_Dict, "updated_at")]

func edit_quiz():
	QuizManager.enter_edit_quiz(quiz_ID)

func enter_quiz():
	QuizManager.enter_quiz_game(quiz_ID)
