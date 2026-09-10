extends Control


func _on_ch_quiz_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.QUIZ_MENU, 2.5)


func _on_back_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.MAIN_MENU, 2.0)
