extends PanelContainer
@onready var hide_button: Button = %HideButton
@onready var class_join_popup: Control = %"ClassJoin Popup"
@onready var join_code_edit: LineEdit = %JoinCodeEdit
@onready var join_class_button: Button = %JoinClassButton


func _ready() -> void:
	class_join_popup.hide()
	hide_button.pressed.connect(class_join_popup.hide)
	join_class_button.pressed.connect(join_class_pressed)

func join_class_pressed():
	var code_inputed = normalize(join_code_edit.text)
	if await FirebaseManager.Join_class(code_inputed):
		print("Success join class")
		join_code_edit.text = ""
		# Join_class() re-parses the profile, so TeacherID is current — but the
		# buttons on this screen were drawn before the join. Refresh them.
		var screen := owner
		if screen != null and screen.has_method("button_update"):
			screen.button_update()
	else:
		print("Fail")
	
	class_join_popup.hide()

func normalize(input: String) -> String:
	return input.strip_edges().to_upper().replace(" ", "").replace("-", "")
