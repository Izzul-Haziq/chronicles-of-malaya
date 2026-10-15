extends PanelContainer

@onready var close_button: Button = %CloseButton
@onready var q_last_update_label: Label = %Q_LastUpdateLabel

@export var quiz_edit: Quiz_Edit


func _ready() -> void:
	close_button.pressed.connect(hide)
	quiz_edit.data_pulled.connect(setup)

func setup():
	if quiz_edit.Quiz_Dict["updated_at"]:
		var text = FirebaseManager.format_time_short(quiz_edit.Quiz_Dict, "updated_at")
		q_last_update_label.text = text
