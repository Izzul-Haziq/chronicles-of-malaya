extends CanvasLayer


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	MissionManager.mission_updated.connect(_refresh)
	MissionManager.all_missions_completed.connect(_refresh)
	_refresh()


@onready var menu: Control = $Menu
@onready var settings: Control = $Menu/Settings

func _on_menu_button_pressed() -> void:
	menu.show()

@onready var objective_label: Label = %ObjectiveLabel
func _refresh(_a = null, _b = null) -> void:
	objective_label.text = MissionManager.get_objective_text()
