# game_camera.gd (attach to your Camera2D, make it a sibling of the player)
extends Camera2D
class_name GameCamera

## Higher = snappier. 0 disables smoothing (instant snap).
@export var smoothing_speed: float = 8.0
## Snap on scene start instead of flying in from (0,0).
@export var snap_on_start: bool = true
## If the target jumps further than this, snap instead of lagging behind.
@export var max_lag_distance: float = 1000.0

@export_group("Zoom")
@export var normal_zoom: Vector2 = Vector2.ONE
@export var zoomed_zoom: Vector2 = Vector2(1.75, 1.75)
@export var zoomed_out_zoom: Vector2 = Vector2(0.6, 0.6)
@export var zoom_speed: float = 6.0

## The player (default follow target). Set this on spawn.
var target: Node2D
var following: bool = true

var _zoom_goal: Vector2
## When set, the camera follows this instead of `target` (overridden by follow()).
var _follow_override: Node2D = null

func _ready() -> void:
	_zoom_goal = normal_zoom
	zoom = normal_zoom
	if snap_on_start and is_instance_valid(target):
		global_position = target.global_position

## What the camera is currently trying to follow.
func _current_follow_target() -> Node2D:
	if is_instance_valid(_follow_override):
		return _follow_override
	return target

func _process(delta: float) -> void:
	if zoom_speed <= 0.0:
		zoom = _zoom_goal
	else:
		var zw := 1.0 - exp(-zoom_speed * delta)
		zoom = zoom.lerp(_zoom_goal, zw)

	if not following:
		return

	var goal_node := _current_follow_target()
	if not is_instance_valid(goal_node):
		return

	var goal := goal_node.global_position

	if max_lag_distance > 0.0 and global_position.distance_to(goal) > max_lag_distance:
		global_position = goal
		return

	if smoothing_speed <= 0.0:
		global_position = goal
	else:
		var weight := 1.0 - exp(-smoothing_speed * delta)
		global_position = global_position.lerp(goal, weight)

## Follows `node` (instead of the player) until return_to_player() is called.
## duration > 0 does a cinematic pan-in first, then resumes following.
## zoom_in toggles the zoomed_zoom target.
func follow(node: Node2D, duration: float = 0.0, zoom_in: bool = true) -> void:
	if not is_instance_valid(node):
		return
	_follow_override = node
	_zoom_goal = zoomed_zoom if zoom_in else normal_zoom

	if duration <= 0.0:
		following = true
		return

	# Optional pan-in, then hand over to normal smoothing.
	following = false
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "global_position", node.global_position, duration)
	await tw.finished
	following = true

## Drops the follow() override and goes back to the player.
func stop_follow() -> void:
	_follow_override = null

## True if we're currently following a node set via follow() (not the player).
func is_following_override() -> bool:
	return is_instance_valid(_follow_override)

## Pans to `pos`. `zoom_in` = true zooms in, false returns to normal zoom.
## `custom_zoom` (optional) overrides both, e.g. Vector2(0.5, 0.5) to zoom out.
func pan_to(pos: Vector2, duration: float = 1.0, zoom_in: bool = true, custom_zoom: Vector2 = Vector2.ZERO) -> void:
	following = false
	if custom_zoom != Vector2.ZERO:
		_zoom_goal = custom_zoom
	else:
		_zoom_goal = zoomed_zoom if zoom_in else normal_zoom
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "global_position", pos, duration)
	await tw.finished

## Convenience: pan and zoom OUT (uses zoomed_out_zoom unless you pass one).
func zoom_out_to(pos: Vector2, duration: float = 1.0, custom_zoom: Vector2 = Vector2.ZERO) -> void:
	var z := custom_zoom if custom_zoom != Vector2.ZERO else zoomed_out_zoom
	await pan_to(pos, duration, false, z)

func return_to_player(duration: float = 1.0) -> void:
	_follow_override = null
	if not is_instance_valid(target):
		_zoom_goal = normal_zoom
		following = true
		return
	await pan_to(target.global_position, duration, false)
	global_position = target.global_position
	following = true

func shake(strength: float = 8.0, duration: float = 0.4) -> void:
	var tw := create_tween()
	var steps := 8
	for i in steps:
		var jitter := Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
		tw.tween_property(self, "offset", jitter, duration / steps)
	tw.tween_property(self, "offset", Vector2.ZERO, 0.05)
	await tw.finished
