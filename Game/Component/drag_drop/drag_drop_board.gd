class_name DragDropBoard
extends Control
## Drop-in drag & drop quiz board. Everything is authored in the editor:
##
## 1. Instance (or inherit from) `res://drag_drop/drag_drop_board.tscn`.
## 2. Add [DropZone] nodes under `Content/Zones` and give each a `zone_id`.
## 3. Add [DropItem] nodes under `Content/WordBank` and list the zone ids each
##    one accepts (several ids = several valid drop targets).
## 4. Set `Content` to the size of your background image.
##
## Run it with one line; it returns once every item is placed correctly:
##     var result: Dictionary = await DragDropBoard.play("res://games/my_game.tscn")
##
## `result` is `{ "correct": int, "total": int, "attempts": int }`.

signal completed(result: Dictionary)


enum WrongBehavior {
	BOUNCE,  ## Correct drops lock in, wrong drops bounce back.
	CHECK,   ## Items snap into any zone, the Check button validates.
}

enum ScaleMode {
	FIT,   ## Scale the board to fit inside the viewport.
	FILL,  ## Scale the board to cover the viewport.
	NONE,  ## Use the authored size, centred.
}


@export_group("Rules")
## How wrong answers are handled.
@export var wrong_behavior: WrongBehavior = WrongBehavior.BOUNCE
## Delay before [signal completed] fires (only used when there is no result screen).
@export var completion_delay := 0.3

@export_group("Result screen")
## Show the "ResultPanel" when the game is finished. The player presses its
## Continue button and only then does [signal completed] fire.
@export var show_result_screen := true
## Text for "ResultPanel/ResultLabel". Placeholders are, in order:
## %d = correct, %d = total, %d = attempts. Leave empty to keep the scene's text.
@export var result_format := "Complete!\n%d / %d correct\nAttempts: %d"

@export_group("Layout")
@export var scale_mode: ScaleMode = ScaleMode.FIT
## Draw each zone's outline while the game runs (useful while authoring).
@export var show_zone_outlines := false

@export_group("Look")
@export var dim_backdrop := true
@export var backdrop_color := Color(0, 0, 0, 0.45)

@export_group("Feedback")
## Colour multiplied over a chip when it lands correctly (>1 brightens).
@export var correct_tint := Color(0.55, 1.75, 0.65)
## Colour multiplied over a chip when it is rejected.
@export var wrong_tint := Color(1.9, 0.45, 0.45)
@export var correct_sound: AudioStream
@export var wrong_sound: AudioStream
@export var complete_sound: AudioStream


@onready var _backdrop: ColorRect = $Backdrop
@onready var _content: Control = $Content
@onready var _zones_root: Control = $Content/Zones
@onready var _bank: Control = $Content/WordBank
@onready var _check_button: Button = $CheckButton
@onready var _result_panel: Control = get_node_or_null("ResultPanel")
@onready var _result_label: Label = get_node_or_null("ResultPanel/Panel/Layout/ResultLabel")
@onready var _continue_button: Button = get_node_or_null("ResultPanel/Panel/Layout/ContinueButton")

var _zones: Array[DropZone] = []
var _items: Array[DropItem] = []
var _homes: Array[Vector2] = []
var _placed: Array[bool] = []
var _current_zone: Array[DropZone] = []
var _tweens: Array[Tween] = []
var _zone_owner: Dictionary = {}
var _attempts := 0
var _finished := false

var _dragging: DropItem = null
var _dragging_index := -1
var _drag_offset := Vector2.ZERO
var _touch_index := -1


# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------
## Loads a board scene, shows it over [param parent] and returns the result once
## the game is complete. Await it:
##     var result: Dictionary = await DragDropBoard.play("res://game.tscn")
static func play(scene: Variant, parent: Node = null) -> Dictionary:
	var packed: PackedScene = null
	if scene is PackedScene:
		packed = scene
	elif scene is String:
		packed = load(scene) as PackedScene
	if packed == null:
		push_error("DragDropBoard.play(): could not load a PackedScene from %s" % [scene])
		return {}

	var tree := Engine.get_main_loop() as SceneTree
	var host: Node = parent
	if host == null and tree != null:
		host = tree.current_scene if tree.current_scene != null else tree.root
	if host == null:
		push_error("DragDropBoard.play(): pass a parent Node, or call it once the scene tree is ready.")
		return {}

	var layer := CanvasLayer.new()
	layer.name = "DragDropGameLayer"
	layer.layer = 128
	host.add_child(layer)

	var board := packed.instantiate() as DragDropBoard
	if board == null:
		push_error("DragDropBoard.play(): the scene root is not a DragDropBoard.")
		layer.queue_free()
		return {}
	layer.add_child(board)

	var outcome: Dictionary = await board.completed
	layer.queue_free()
	return outcome


## Run this board after placing it in the scene as a child. Resets it, shows it
## and returns the result when the player finishes:
##     var result: Dictionary = await $DragDropGame.start()
func start() -> Dictionary:
	if not is_node_ready():
		await ready
	restart()
	show()
	return await completed


## Puts every item back where it starts and clears all progress.
func restart() -> void:
	_dragging = null
	_dragging_index = -1
	_touch_index = -1
	_zone_owner.clear()
	_attempts = 0
	_finished = false
	if _result_panel != null:
		_result_panel.hide()
	for i in _items.size():
		if _tweens[i] != null and _tweens[i].is_valid():
			_tweens[i].kill()
		_tweens[i] = null
		_placed[i] = false
		_current_zone[i] = null
		_items[i].position = _homes[i]
		_items[i].scale = Vector2.ONE
		_items[i].pivot_offset = Vector2.ZERO
		_items[i].modulate = Color.WHITE


# ---------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------
func _ready() -> void:
	if Engine.is_editor_hint():
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_collect_nodes()
	_apply_settings()
	_update_layout()


func _collect_nodes() -> void:
	if not _zones.is_empty() or not _items.is_empty():
		return
	_zones.clear()
	for child in _zones_root.get_children():
		if child is DropZone:
			_zones.append(child as DropZone)

	_items.clear()
	for child in _bank.get_children():
		if child is DropItem:
			_items.append(child as DropItem)

	_homes.resize(_items.size())
	_placed.resize(_items.size())
	_current_zone.resize(_items.size())
	_tweens.resize(_items.size())
	for i in _items.size():
		var item := _items[i]
		_homes[i] = item.position
		_placed[i] = false
		_current_zone[i] = null
		_tweens[i] = null
		item.gui_input.connect(_on_item_gui_input.bind(i))

	_validate()


func _validate() -> void:
	var ids := {}
	for zone in _zones:
		if zone.zone_id.is_empty():
			push_warning("DropZone '%s' has no zone_id and can never accept an item." % zone.name)
			continue
		if ids.has(zone.zone_id):
			push_error("Duplicate DropZone id '%s' (nodes '%s' and '%s')." % [zone.zone_id, ids[zone.zone_id], zone.name])
		ids[zone.zone_id] = zone.name

	for item in _items:
		if item.accepted_zone_ids.is_empty():
			push_warning("DropItem '%s' has no accepted_zone_ids and can never be placed." % item.name)
		for id in item.accepted_zone_ids:
			if not ids.has(id):
				push_error("DropItem '%s' accepts unknown zone id '%s'." % [item.name, id])

	if _items.size() > _zones.size():
		push_warning("There are more items (%d) than zones (%d); the game can never complete." % [_items.size(), _zones.size()])


func _apply_settings() -> void:
	_backdrop.visible = dim_backdrop
	_backdrop.color = backdrop_color
	_check_button.visible = wrong_behavior == WrongBehavior.CHECK
	_check_button.pressed.connect(_on_check_pressed)
	if _result_panel != null:
		_result_panel.hide()
		if _continue_button != null:
			_continue_button.pressed.connect(_on_continue_pressed)
	for zone in _zones:
		zone.show_outline = show_zone_outlines


func _update_layout() -> void:
	var content_size := _content.size
	if content_size.x <= 0.0 or content_size.y <= 0.0:
		return
	# Use this node's own rect so the board also works as a sub-rect child scene.
	var area := size
	if area.x <= 0.0 or area.y <= 0.0:
		area = get_viewport_rect().size
	var factor := 1.0
	match scale_mode:
		ScaleMode.FILL:
			factor = maxf(area.x / content_size.x, area.y / content_size.y)
		ScaleMode.NONE:
			factor = 1.0
		_:
			factor = minf(area.x / content_size.x, area.y / content_size.y)
	_content.pivot_offset = content_size * 0.5
	_content.scale = Vector2(factor, factor)
	# Rotation/scaling happens about the pivot, so the visual centre sits at
	# position + pivot_offset; shift by half the content to truly centre it.
	_content.position = area * 0.5 - content_size * 0.5


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_update_layout()


# ---------------------------------------------------------------------------
# Geometry helpers (everything is measured in Content space)
# ---------------------------------------------------------------------------
func _rect_in_content(node: Control) -> Rect2:
	var xform := _content.get_global_transform().affine_inverse() * node.get_global_transform()
	return Rect2(xform.origin, node.size * xform.get_scale())


func _zone_at(point_in_content: Vector2) -> DropZone:
	for zone in _zones:
		if _rect_in_content(zone).has_point(point_in_content):
			return zone
	return null


func _set_item_center(item: Control, centre_in_content: Vector2) -> void:
	var parent := item.get_parent() as Control
	var local := parent.get_global_transform().affine_inverse() * (_content.get_global_transform() * centre_in_content)
	item.position = local - item.size * 0.5


func _centre_in_zone(index: int, zone: DropZone) -> void:
	var item := _items[index]
	var zone_rect := _rect_in_content(zone)
	# Shrink the chip when the zone is smaller than the label, so a placed chip
	# always stays inside its box instead of spilling over the neighbours.
	var fit := 1.0
	if item.size.x > 0.0 and item.size.y > 0.0:
		fit = minf(1.0, minf(zone_rect.size.x / item.size.x, zone_rect.size.y / item.size.y))
	item.pivot_offset = item.size * 0.5
	item.scale = Vector2(fit, fit)
	_set_item_center(item, zone_rect.get_center())


func _reset_item_scale(index: int) -> void:
	_items[index].scale = Vector2.ONE
	_items[index].pivot_offset = Vector2.ZERO


# ---------------------------------------------------------------------------
# Dragging
# ---------------------------------------------------------------------------
func _on_item_gui_input(event: InputEvent, index: int) -> void:
	if _finished or _placed[index]:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# event.position is local to the item; move it into canvas space.
		var canvas_pos: Vector2 = _items[index].get_global_transform() * event.position
		_begin_drag(index, canvas_pos)
		get_viewport().set_input_as_handled()


func _begin_drag(index: int, canvas_pos: Vector2) -> void:
	if _dragging != null:
		return
	if _tweens[index] != null and _tweens[index].is_valid():
		_tweens[index].kill()
	_tweens[index] = null

	_dragging = _items[index]
	_dragging_index = index
	_reset_item_scale(index)
	_drag_offset = _dragging.position - _to_content(canvas_pos)
	_dragging.move_to_front()


func _to_content(canvas_pos: Vector2) -> Vector2:
	return _content.get_global_transform().affine_inverse() * canvas_pos


func _drag_to(canvas_pos: Vector2) -> void:
	if _dragging != null:
		_dragging.position = _to_content(canvas_pos) + _drag_offset


func _input(event: InputEvent) -> void:
	# Touch (Android / iOS). Handled explicitly so it works even with
	# "emulate mouse from touch" turned off.
	if event is InputEventScreenTouch:
		if event.pressed:
			if _touch_index == -1 and not _finished:
				var index := _item_at(event.position)
				if index >= 0:
					_touch_index = event.index
					_begin_drag(index, event.position)
		elif event.index == _touch_index:
			_touch_index = -1
			if _dragging != null:
				_drag_to(event.position)
				_end_drag()
		return
	if event is InputEventScreenDrag:
		if event.index == _touch_index:
			_drag_to(event.position)
		return

	# Mouse.
	if _dragging == null:
		return
	if event is InputEventMouseMotion:
		_drag_to(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_drag_to(event.position)
		_end_drag()


## Topmost draggable item under [param canvas_pos], or -1.
func _item_at(canvas_pos: Vector2) -> int:
	for i in range(_items.size() - 1, -1, -1):
		if _placed[i] or not _items[i].visible:
			continue
		if _items[i].get_global_rect().has_point(canvas_pos):
			return i
	return -1


func _end_drag() -> void:
	var index := _dragging_index
	var item := _dragging
	_dragging = null
	_dragging_index = -1
	if index < 0 or item == null:
		return

	var zone := _zone_at(_rect_in_content(item).get_center())
	if zone == null:
		_return_home(index)
		return

	match wrong_behavior:
		WrongBehavior.BOUNCE:
			if _zone_owner.has(zone) or not item.accepted_zone_ids.has(zone.zone_id):
				_reject(index)
			else:
				_place(index, zone)
		_:
			_snap(index, zone)


# ---------------------------------------------------------------------------
# Placement
# ---------------------------------------------------------------------------
func _place(index: int, zone: DropZone) -> void:
	_placed[index] = true
	_current_zone[index] = zone
	_zone_owner[zone] = index
	_centre_in_zone(index, zone)
	_items[index].flash(correct_tint)
	_play(correct_sound)
	_check_complete()


func _snap(index: int, zone: DropZone) -> void:
	if _zone_owner.has(zone):
		var occupant: int = _zone_owner[zone]
		if occupant == index:
			return
		if _placed[occupant]:
			_reject(index)
			return
		_return_home(occupant)
	_zone_owner[zone] = index
	_current_zone[index] = zone
	_centre_in_zone(index, zone)


func _release(index: int) -> void:
	var zone := _current_zone[index]
	if zone != null and _zone_owner.get(zone) == index:
		_zone_owner.erase(zone)
	_current_zone[index] = null
	_placed[index] = false


func _reject(index: int) -> void:
	_attempts += 1
	_items[index].flash(wrong_tint)
	_play(wrong_sound)
	_return_home(index)


func _return_home(index: int) -> void:
	_release(index)
	_reset_item_scale(index)
	if _tweens[index] != null and _tweens[index].is_valid():
		_tweens[index].kill()
	var tween := create_tween()
	_tweens[index] = tween
	tween.tween_property(_items[index], "position", _homes[index], 0.25) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------------------
# Validation / completion
# ---------------------------------------------------------------------------
func _on_check_pressed() -> void:
	if _finished:
		return
	var wrong_indices: Array[int] = []
	for i in _items.size():
		if _placed[i]:
			continue
		var zone := _current_zone[i]
		if zone != null and _items[i].accepted_zone_ids.has(zone.zone_id):
			_placed[i] = true
			_zone_owner[zone] = i
			_centre_in_zone(i, zone)
			_items[i].flash(correct_tint)
		else:
			wrong_indices.append(i)

	if wrong_indices.is_empty():
		_play(correct_sound)
		_check_complete()
		return

	_attempts += 1
	_play(wrong_sound)
	for i in wrong_indices:
		_items[i].flash(wrong_tint)
		_return_home(i)


func _check_complete() -> void:
	if _finished:
		return
	for placed in _placed:
		if not placed:
			return
	_finished = true
	_play(complete_sound)

	if show_result_screen and _result_panel != null:
		if _result_label != null and result_format != "":
			var summary := result()
			_result_label.text = result_format % [summary.correct, summary.total, summary.attempts]
		_result_panel.show()
		return

	var tween := create_tween()
	tween.tween_interval(completion_delay)
	tween.tween_callback(_finish)


func _on_continue_pressed() -> void:
	if _result_panel != null:
		_result_panel.hide()
	_finish()


func _finish() -> void:
	completed.emit(result())


## True once every item has been placed correctly.
func is_complete() -> bool:
	return _finished


## Current progress, e.g. `{ "correct": 3, "total": 5, "attempts": 1 }`.
func result() -> Dictionary:
	var correct := 0
	for placed in _placed:
		if placed:
			correct += 1
	return {"correct": correct, "total": _items.size(), "attempts": _attempts}


func _play(stream: AudioStream) -> void:
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
