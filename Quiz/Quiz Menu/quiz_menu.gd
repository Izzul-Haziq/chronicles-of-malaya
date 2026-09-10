extends Control



func _on_back_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.MAIN_MENU, 2.0)
