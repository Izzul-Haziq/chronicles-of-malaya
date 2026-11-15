extends Control


func _on_back_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.MAIN_MENU)


func _on_progress_button_pressed() -> void:
	Global.open_progress_page()
