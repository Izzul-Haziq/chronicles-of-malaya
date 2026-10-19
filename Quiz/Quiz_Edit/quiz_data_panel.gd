extends PanelContainer

@onready var close_button: Button = %CloseButton
@onready var q_last_update_label: Label = %Q_LastUpdateLabel

@export var quiz_edit: Quiz_Edit
@onready var quit: Button = %Quit


func _ready() -> void:
	close_button.pressed.connect(hide)
	quiz_edit.data_pulled.connect(setup)
	quit.pressed.connect(ConfirmScreen.show_confirm.bind(back_to_manage, "Unsaved change will be lost."))

func setup():
	if quiz_edit.Quiz_Dict["updated_at"]:
		var text = FirebaseManager.format_time_short(quiz_edit.Quiz_Dict, "updated_at")
		q_last_update_label.text = text

func back_to_manage():
	SceneTransition.change_scene_to_packed(Global.QUIZ_MANAGE)
