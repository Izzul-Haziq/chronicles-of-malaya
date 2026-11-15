@tool
extends DialogueActionable2D
class_name InteractableArea

## A trigger that starts one dialogue. Two ways to fire it:
##
##   WALK_IN         plays as soon as the player steps in (cutscene-style beats)
##   PRESS_INTERACT  shows a prompt; the player presses the interact button
##                   (talking to people, examining objects)
##
## `interact_once` used to live in an in-memory var, so leaving the chapter and
## coming back replayed every conversation — and a dialogue whose
## report_progress() call was dropped still counted as "used", which could
## softlock the chapter. The flag now lives in MissionManager (user://progress.cfg)
## and is set only *after* the conversation ends.
##
## The old `mission : Mission` export and set_mission() were dead code: nothing
## called set_mission(). Progress is reported from the `.dialogue` files with
## `$> MissionManager.report_progress("...")`.

enum Activation { WALK_IN, PRESS_INTERACT }

const GROUP := "dialogue_actionables"
const PROMPT_SCENE := preload("res://Game/Component/Interactable Area/interact_prompt.tscn")

@export var activation: Activation = Activation.WALK_IN
## Prompt label used by the Game UI button for PRESS_INTERACT.
@export var interact_name: String = "Talk"
## Where the floating arrow sits, relative to the NPC (negative Y = above).
@export var prompt_offset: Vector2 = Vector2(0, -78)
## Set false to rely on the Game UI button alone, with no arrow in the world.
@export var show_prompt: bool = true
@export var interact_once: bool = false
## Optional explicit flag key. Empty = derived from the node path, which is
## stable as long as this node is not renamed.
@export var once_flag: String = ""
## NPC to frame the camera between. Only used while a dialogue is running.
@export var npc: NPC

var in_dialogue := false
## True once this instance has played in the current session.
var interacted := false

var _player_in_range := false
## The floating arrow, while it exists.
var _prompt: Node2D = null
## False until the first physics frames have passed. Without this, a resume
## marker sitting inside the trigger (Perigi_pos is exactly on Area_Perigi)
## would fire the dialogue on the frame the scene loads.
var _armed := false

@onready var middle: Node2D = get_node_or_null("Middle_pos")


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	# A trigger parented to an NPC is talking about that NPC. Inferring it means a
	# dropped `npc` export in the .tscn degrades to "still works" instead of
	# "no arrow and a broken camera midpoint".
	if npc == null and get_parent() is NPC:
		npc = get_parent()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_arm.call_deferred()


func _arm() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	_armed = true


func _physics_process(_delta: float) -> void:
	if !Engine.is_editor_hint() and in_dialogue:
		put_between_player_and_NPC()


# ---------------------------------------------------------------- durability

## The durable key for "this conversation already happened".
func once_key() -> String:
	if once_flag != "":
		return once_flag
	return "seen:%s" % str(get_path())


func already_done() -> bool:
	if not interact_once:
		return false
	return interacted or MissionManager.has_flag(once_key())


# ---------------------------------------------------------------- playing

func can_play() -> bool:
	if in_dialogue or already_done():
		return false
	if dialogue_resource == null or dialogue_cue.is_empty():
		return false
	# Don't start a conversation while its NPC is mid-cutscene or already talking.
	# (The dialogue itself lives on this area, not on the NPC — hence checking the
	# NPC's mode rather than whether the NPC has its own dialogue_resource.)
	if npc and npc.mode != NPC.Mode.FREE:
		return false
	return true


## Starts the dialogue and waits for it to finish. Safe to call from a button.
func play() -> void:
	if not can_play():
		return

	in_dialogue = true
	_hide_arrow()
	# This node goes into the extra state so `.dialogue` `$>` lines can reach
	# `middle` and the rest of its properties.
	DialogueManager.show_dialogue_balloon(dialogue_resource, dialogue_cue, [self])
	await DialogueManager.dialogue_ended
	interacted = true
	in_dialogue = false

	# Only after the conversation finished, so a dropped connection mid-dialogue
	# does not burn the trigger.
	if interact_once:
		MissionManager.set_flag(once_key(), true)

	# Walking away mid-dialogue must not leave an arrow behind.
	if _player_in_range:
		_refresh_arrow()


# ---------------------------------------------------------------- arrow

## Shows or hides the floating arrow to match the current state.
## The arrow marks the NPC you talk to, so it only appears when `npc` is set —
## a trigger that is just a spot on the ground keeps only the Game UI button.
func _refresh_arrow() -> void:
	var has_target := npc != null and is_instance_valid(npc)
	if show_prompt and activation == Activation.PRESS_INTERACT and has_target \
			and _player_in_range and can_play():
		_show_arrow()
	else:
		_hide_arrow()


func _show_arrow() -> void:
	if _prompt != null and is_instance_valid(_prompt):
		return
	if not is_instance_valid(npc):
		return
	_prompt = PROMPT_SCENE.instantiate()
	_prompt.position = prompt_offset
	# Parented to the NPC, not to this trigger: the arrow then sits on the
	# character and follows them if they wander.
	npc.add_child(_prompt)


func _hide_arrow() -> void:
	if _prompt != null and is_instance_valid(_prompt):
		_prompt.queue_free()
	_prompt = null


# ---------------------------------------------------------------- triggers

func _on_body_entered(body: Node2D) -> void:
	if not (body is Player):
		return
	# Tracked for both modes: PRESS_INTERACT shows its prompt even when the
	# player spawned inside the shape.
	_player_in_range = true
	_refresh_arrow()
	if activation != Activation.WALK_IN:
		return
	if not _armed:
		return
	play()


func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		_player_in_range = false
		_hide_arrow()


# ---------------------------------------------------------------- camera help

func put_between_player_and_NPC() -> void:
	if middle == null or !Global.player or !npc:
		return
	var player_pos: Vector2 = Global.player.global_position
	var npc_pos: Vector2 = npc.global_position
	middle.global_position = lerp(player_pos, npc_pos, 0.5)


# ---------------------------------------------------------------- prompt lookup

## The PRESS_INTERACT trigger the player is standing in and could use right now,
## or null. Used by the Game UI for the interact button.
static func nearest_press_prompt() -> InteractableArea:
	var player := Global.player
	if player == null or not is_instance_valid(player):
		return null

	var loop := Engine.get_main_loop()
	if loop == null or not (loop is SceneTree):
		return null

	var best: InteractableArea = null
	var best_distance := INF
	for node in (loop as SceneTree).get_nodes_in_group(GROUP):
		var area := node as InteractableArea
		if area == null:
			continue
		if area.activation != Activation.PRESS_INTERACT:
			continue
		if not area._player_in_range or not area.can_play():
			continue
		var distance := area.global_position.distance_squared_to(player.global_position)
		if distance < best_distance:
			best_distance = distance
			best = area
	return best
