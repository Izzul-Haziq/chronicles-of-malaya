extends CanvasLayer

@onready var control_ui: Control = %ControlUI
@onready var interact_button: Button = %InteractButton

## Cached so the per-frame prompt poll only touches the tree when the answer
## actually changes.
var _prompt: InteractableArea = null


func _ready() -> void:
	MissionManager.mission_updated.connect(_refresh)
	MissionManager.all_missions_completed.connect(_refresh)
	_refresh()

	DialogueManager.dialogue_started.connect(controlUI.bind(false))
	DialogueManager.dialogue_ended.connect(controlUI.bind(true))


func _process(_delta: float) -> void:
	_refresh_prompt()


func controlUI(_res, visibile):
	control_ui.visible = visibile
	_refresh_prompt()


## Shows the interact button while the player stands in a PRESS_INTERACT trigger.
func _refresh_prompt() -> void:
	var candidate := InteractableArea.nearest_press_prompt()
	if candidate == _prompt:
		return
	_prompt = candidate
	if _prompt == null:
		interact_button.visible = false
		return
	#interact_button.text = _prompt.interact_name
	interact_button.visible = true


func _on_interact_button_pressed() -> void:
	if _prompt and is_instance_valid(_prompt):
		_prompt.play()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and _prompt and is_instance_valid(_prompt):
		get_viewport().set_input_as_handled()
		_prompt.play()


@onready var pause_menu: Control = %"Pause Menu"

func _on_menu_button_pressed() -> void:
	pause_menu.pause()

@onready var chapter_label: Label = %ChapterLabel
@onready var objective_label: Label = %ObjectiveLabel
func _refresh(_a = null, _b = null) -> void:
	objective_label.text = MissionManager.get_objective_text()
	chapter_label.text = MissionManager.get_chapter_title()
