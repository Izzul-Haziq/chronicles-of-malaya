extends CanvasLayer

@onready var animation_player: AnimationPlayer = %AnimationPlayer

func change_scene_to_packed(target: PackedScene, speed = 2.0) -> void:
	animation_player.speed_scale = speed
	animation_player.play("fade")
	await animation_player.animation_finished
	get_tree().change_scene_to_packed(target)
	animation_player.play_backwards("fade")

func fade_out(speed = 1.0) -> void:
	animation_player.speed_scale = speed
	animation_player.play("fade")
	await animation_player.animation_finished

func fade_in(speed = 1.0) -> void:
	animation_player.speed_scale = speed
	animation_player.play_backwards("fade")
	await animation_player.animation_finished

func shining(wait : float, speed := 1.0) -> void:
	animation_player.speed_scale = speed
	animation_player.play("Shine in")
	await animation_player.animation_finished
	await get_tree().create_timer(wait).timeout
	animation_player.play("shine out")
