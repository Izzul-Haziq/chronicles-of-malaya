extends Control



func _on_back_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.QUIZ_MAIN, 2.0)
