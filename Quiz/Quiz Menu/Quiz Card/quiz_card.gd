@tool
extends Control

@export var Quiz_name : String

@export_tool_button("Update") var update_call : Callable = update

func _ready() -> void:
	update()

@onready var title_label: Label = %TitleLabel
@onready var progress_label: Label = %ProgressLabel
func update() -> void:
	title_label.text = Quiz_name
