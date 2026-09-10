extends CanvasLayer


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


@onready var menu: Control = $Menu
@onready var settings: Control = $Menu/Settings

func _on_menu_button_pressed() -> void:
	menu.show()
