# game_camera.gd (attach to your Camera2D, make it a sibling of the player)
extends Camera2D
class_name GameCamera

var target: Node2D
var following: bool = true

func _process(_delta: float) -> void:
	if following and target:
		global_position = target.global_position

func pan_to(pos: Vector2, duration: float = 1.0) -> void:
	following = false
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "global_position", pos, duration)
	await tw.finished

func return_to_player(duration: float = 1.0) -> void:
	await pan_to(target.global_position, duration)
	following = true

func shake(strength: float = 8.0, duration: float = 0.4) -> void:
	var tw := create_tween()
	var steps := 8
	for i in steps:
		var jitter := Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
		tw.tween_property(self, "offset", jitter, duration / steps)
	tw.tween_property(self, "offset", Vector2.ZERO, 0.05)
	await tw.finished
