extends Control
@onready var anim_play: AnimationPlayer = %AnimationPlayer

func _ready() -> void:
	#visibility_changed.connect(animation_trigger)
	
	hide()

func animation_trigger(shows : bool):
	if anim_play.is_playing():
		await anim_play.animation_finished
	if shows:
		show()
		anim_play.play("show_up")
	else:
		anim_play.play_backwards("show_up")
		await anim_play.animation_finished
		hide()
	

func _on_back_pressed() -> void:
	animation_trigger(false)
	


func _on_rpg_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.CHAPTER_SELECT)


func _on_quiz_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.QUIZ_MAIN, 2.0)
	
