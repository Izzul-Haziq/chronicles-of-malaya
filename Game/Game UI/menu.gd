extends Control


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	resume()

func resume():
	get_tree().paused = false
	#get_tree().current_scene.process_mode = Node.PROCESS_MODE_INHERIT
	hide()

func pause():
	get_tree().paused = true
	#get_tree().current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	show()

func _on_resume_button_pressed() -> void:
	resume()

@onready var settings: Control = $Settings

func _on_settings_button_pressed() -> void:
	settings.show()


func _on_main_menu_button_pressed() -> void:
	resume()
	SceneTransition.change_scene_to_packed(Global.MAIN_MENU)
