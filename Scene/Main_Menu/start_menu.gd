extends Control

func _ready() -> void:
	hide()

func _on_back_pressed() -> void:
	%StartMenu.hide()


func _on_rpg_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.CHAPTER_SELECT)
