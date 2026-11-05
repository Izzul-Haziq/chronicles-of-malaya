# game_camera.gd (attach to your Camera2D, make it a sibling of the player)
extends Camera2D
class_name GameCamera

## Higher = snappier. 0 disables smoothing (instant snap).
@export var smoothing_speed: float = 8.0
## Snap on scene start instead of flying in from (0,0).
@export var snap_on_start: bool = true
## If the target jumps further than this, snap instead of lagging behind.
@export var max_lag_distance: float = 1000.0

var target: Node2D
var following: bool = true

func _ready() -> void:
	if snap_on_start and is_instance_valid(target):
		global_position = target.global_position

func _process(delta: float) -> void:
	if not (following and is_instance_valid(target)):
		return

	var goal := target.global_position

	# Big teleports: snap so we don't trail for half a second.
	if max_lag_distance > 0.0 and global_position.distance_to(goal) > max_lag_distance:
		global_position = goal
		return

	if smoothing_speed <= 0.0:
		global_position = goal
	else:
		# Frame-rate independent exponential smoothing.
		var weight := 1.0 - exp(-smoothing_speed * delta)
		global_position = global_position.lerp(goal, weight)

func pan_to(pos: Vector2, duration: float = 1.0) -> void:
	following = false  # disables smoothing so the tween owns global_position
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "global_position", pos, duration)
	await tw.finished

func return_to_player(duration: float = 1.0) -> void:
	if not is_instance_valid(target):
		following = true
		return
	await pan_to(target.global_position, duration)
	# Snap exactly to the player so smoothing doesn't drift back from the
	# pan's final (potentially stale) position.
	global_position = target.global_position
	following = true

func shake(strength: float = 8.0, duration: float = 0.4) -> void:
	# Uses `offset`, so it never fights the smoothing of `global_position`.
	var tw := create_tween()
	var steps := 8
	for i in steps:
		var jitter := Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
		tw.tween_property(self, "offset", jitter, duration / steps)
	tw.tween_property(self, "offset", Vector2.ZERO, 0.05)
	await tw.finished
