@tool
extends DialogueActionable2D

@export var interact_name : String
@export var interact_once : bool
@export var mission : Mission

@export var npc : NPC

var in_dialogue := false
var interacted := false
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if !Engine.is_editor_hint():
		if mission: mission_target = mission.target_id
		#if get_parent() is NPC:
			#npc = get_parent()
		
		body_entered.connect(player_enter)
		body_exited.connect(player_exit)

func _physics_process(_delta: float) -> void:
	if !Engine.is_editor_hint() and in_dialogue:
		put_between_player_and_NPC()
		pass

var mission_target : String
func set_mission():
	MissionManager.report_progress(mission_target)

func player_enter(body):
	#print(body)
	if body is Player:
		if interacted and interact_once:
			return
		
		#action()
		in_dialogue = true
		DialogueManager.show_dialogue_balloon(dialogue_resource, dialogue_cue, [self])
		await DialogueManager.dialogue_ended
		interacted = true
		in_dialogue = false
	pass

func player_exit(body):
	if body is Player:
		pass
	pass
@onready var middle: Node2D = $Middle_pos
func put_between_player_and_NPC():
	if !Global.player or !npc:
		return
	var player_pos : Vector2 = Global.player.global_position
	var NPC_pos : Vector2 = npc.global_position
	
	var between_pos : Vector2 = lerp(player_pos, NPC_pos, 0.5)
	middle.global_position = between_pos
	
