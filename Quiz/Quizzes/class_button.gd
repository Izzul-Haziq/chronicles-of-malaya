extends Button
## One class in the picker. Layout and colours live in class_button.tscn so the
## picker can be restyled in the editor.

signal chosen(teacher_id: String)

var teacher_id: String = ""


func _ready() -> void:
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pressed.connect(_on_pressed)


## Call after adding this button to the tree.
func setup(p_teacher_id: String, display_name: String) -> void:
	teacher_id = p_teacher_id
	text = display_name if display_name.strip_edges() != "" else "Class"


func _on_pressed() -> void:
	chosen.emit(teacher_id)
