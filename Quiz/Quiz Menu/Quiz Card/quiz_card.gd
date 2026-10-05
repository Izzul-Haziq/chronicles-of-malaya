@tool
extends Control

@export var quiz_ID : String

@export var Quiz_name : String
@export var is_locked : bool = false
@export_tool_button("Update") var update_call : Callable = update
@onready var enter: Button = %Enter

func _ready() -> void:
	update()
	enter.pressed.connect(enter_quiz)

@onready var title_label: Label = %TitleLabel
@onready var progress_label: Label = %ProgressLabel
@onready var lock: Control = $Lock
func update() -> void:
	title_label.text = Quiz_name
	lock.visible = is_locked

func enter_quiz():
	QuizManager.start_quiz(quiz_ID)
