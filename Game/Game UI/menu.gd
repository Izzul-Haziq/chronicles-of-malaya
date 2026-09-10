extends Control


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	hide()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_resume_button_pressed() -> void:
	hide()

@onready var settings: Control = $Settings

func _on_settings_button_pressed() -> void:
	settings.show()


func _on_main_menu_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.MAIN_MENU)
