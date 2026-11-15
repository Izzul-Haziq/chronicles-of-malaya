@tool
extends CharacterBody2D
class_name NPC

## Emitted when walk_to() finishes (or gives up because the NPC got stuck).
signal arrived

## FREE     = open world: idles, optionally wanders, can be talked to.
## SCRIPTED = a cutscene is in control: no wandering, no interaction.
## TALKING  = in a normal conversation: stands still, faces the player.
enum Mode { FREE, SCRIPTED, TALKING }

@export var npc_name: String = "NPC"
@export var speed: float = 60.0

@export_group("Sprite")
## Art for this NPC. Assigning it re-fits the sprite immediately, so the editor
## shows the real character instead of the default one.
@export var sprite_texture: Texture2D:
	set(value):
		sprite_texture = value
		_apply_sprite()

## Drawn height in pixels. The art is not uniform — 1aiman is 123x112, 1nilam
## 94x107, 1pak daud 93x129 — so one baked scale/offset cannot foot-align all of
## them. Everything is derived from the texture height instead.
@export var sprite_target_height: float = 78.0:
	set(value):
		sprite_target_height = value
		_apply_sprite()

## Art faces left by default; flip for characters authored the other way.
@export var sprite_flip_h: bool = false:
	set(value):
		sprite_flip_h = value
		var s := get_node_or_null("Sprite") as Sprite2D
		if s:
			s.flip_h = value

@export_group("Dialogue")
@export var dialogue_resource: DialogueResource
@export var dialogue_start: String = "start"

@export_group("Wander")
@export var wander_enabled: bool = false
@export var wander_radius: float = 64.0
## Random pause (min, max) in seconds between wander steps.
@export var wander_pause: Vector2 = Vector2(1.5, 4.0)

var mode: Mode = Mode.FREE

var _target: Vector2
var _walking: bool = false
var _home: Vector2
var _wander_timer: float = 0.0
var _stuck_time: float = 0.0

@onready var sprite: Sprite2D = get_node_or_null("Sprite")
@onready var anim_player: AnimationPlayer = get_node_or_null("AnimationPlayer")


## Puts the texture on the Sprite2D and fits it to `sprite_target_height`, feet on
## the node origin. Safe to call before the children exist: it bails, and
## `_ready()` runs it again.
func _apply_sprite() -> void:
	var s := get_node_or_null("Sprite") as Sprite2D
	if s == null or sprite_texture == null:
		return
	var height := maxf(float(sprite_texture.get_height()), 1.0)
	var factor := sprite_target_height / height
	s.texture = sprite_texture
	s.scale = Vector2(factor, factor)
	# `offset` is in texture pixels, applied before scale — half the texture
	# height lands the feet on the origin.
	s.offset = Vector2(0, -height * 0.5)
	s.flip_h = sprite_flip_h


## Re-fit after changing the art or the target height.
@export_tool_button("Fit Sprite") var fit_sprite_action: Callable = _apply_sprite


@onready var collsion: CollisionShape2D = $CollisionShape2D
func sprite_show(sprite_visible: bool) -> void:
	if sprite:
		sprite.visible = sprite_visible
		collsion.disabled = !sprite.visible


func _ready() -> void:
	_apply_sprite()
	if Engine.is_editor_hint():
		return

	_home = global_position
	_wander_timer = randf_range(wander_pause.x, wander_pause.y)
	add_to_group("interactable")


func _physics_process(delta: float) -> void:
	# @tool would otherwise walk NPCs around while the scene is open in the editor.
	if Engine.is_editor_hint():
		return

	# Open-world wandering (never while a cutscene or conversation has control)
	if mode == Mode.FREE and wander_enabled and not _walking:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_start_wander()

	var direction := Vector2.ZERO

	if _walking:
		var to_target := _target - global_position
		if to_target.length() <= speed * delta:
			global_position = _target
			_finish_walk()
		else:
			direction = to_target.normalized()

	velocity = direction * speed
	_animate(direction)
	move_and_slide()

	# If something blocks the path, give up instead of hanging the cutscene.
	if _walking:
		if get_real_velocity().length() < speed * 0.2:
			_stuck_time += delta
			if _stuck_time > 0.6:
				push_warning("%s got stuck walking to %s" % [npc_name, _target])
				_finish_walk()
		else:
			_stuck_time = 0.0


# ---------------------------------------------------------------------------
# Cutscene API
# ---------------------------------------------------------------------------

## Call at the start of a cutscene so wandering/interaction stop.
func take_control() -> void:
	mode = Mode.SCRIPTED
	_walking = false


## Call at the end of a cutscene to return the NPC to open-world behavior.
func release_control() -> void:
	mode = Mode.FREE
	_home = global_position # wander around wherever the cutscene left them


func walk_to(target: Vector2) -> void:
	_target = target
	_walking = true
	_stuck_time = 0.0
	await arrived


func face(dir: Vector2) -> void:
	# Same convention as the player script (sprite art faces left by default).
	if sprite == null:
		return
	if dir.x < 0:
		sprite.flip_h = false
	elif dir.x > 0:
		sprite.flip_h = true


func face_toward(node: Node2D) -> void:
	if node:
		face(node.global_position - global_position)


## Show a dialogue and wait for it to end. Does NOT lock the player, so it is
## safe to call from inside a cutscene (the cutscene already controls input).
func say(resource: DialogueResource, title: String) -> void:
	DialogueManager.show_dialogue_balloon(resource, title, [self])
	await DialogueManager.dialogue_ended


# ---------------------------------------------------------------------------
# Open-world interaction
# ---------------------------------------------------------------------------

## Whether this NPC can start a conversation right now.
func can_interact() -> bool:
	return mode == Mode.FREE and dialogue_resource != null


## Starts this NPC's own conversation. The InteractableArea parented to the NPC
## stays the normal entry point; this is for scripted cases that bypass a trigger.
func interact(player: Node2D) -> void:
	if not can_interact():
		return

	mode = Mode.TALKING
	_walking = false
	face_toward(player)

	if "input_enabled" in player:
		player.input_enabled = false

	await say(dialogue_resource, dialogue_start)

	if "input_enabled" in player:
		player.input_enabled = true
	mode = Mode.FREE


# ---------------------------------------------------------------------------
# Internals
# ---------------------------------------------------------------------------

func _start_wander() -> void:
	var offset := Vector2(
		randf_range(-wander_radius, wander_radius),
		randf_range(-wander_radius, wander_radius)
	)
	_target = _home + offset
	_walking = true
	_stuck_time = 0.0


func _finish_walk() -> void:
	_walking = false
	_stuck_time = 0.0
	_wander_timer = randf_range(wander_pause.x, wander_pause.y)
	arrived.emit()


func _animate(dir: Vector2) -> void:
	if anim_player:
		var wanted := "walking" if velocity != Vector2.ZERO else "idle"
		# An NPC with a static sprite need not carry a populated library.
		if anim_player.has_animation(wanted):
			anim_player.play(wanted)
	face(dir)
