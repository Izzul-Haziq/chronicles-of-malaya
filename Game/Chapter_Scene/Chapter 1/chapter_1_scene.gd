extends Node2D
const IN_FOREST_1 = preload("uid://w57kbebmoac3")
@onready var prologue_map: Node2D = $"Maps/Prologue Map"

@onready var camera: GameCamera = $Camera
@onready var player: CharacterBody2D = $Player
@onready var dialogue_act: DialogueActionable2D = %DialogueActionable2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	camera.target = player
	camera.return_to_player()
	opening()


func opening():
	player.input_enabled = false
	DialogueManager.show_dialogue_balloon(IN_FOREST_1, "first_dialogue")
	await DialogueManager.dialogue_ended
	
	player.input_enabled = true

@onready var mc_pos: Marker2D = $MC_pos
@onready var nilam_pos: Marker2D = $Nilam_pos
@onready var npc: NPC = $NPC
@onready var collision_shape_2d: CollisionShape2D = $"Prologue item/NilamAction/CollisionShape2D"
func transport_to_melaka(): ##TODO TEMPORARY PATCH
	prologue_map.change_enviroment()
	collision_shape_2d.disabled = true
	player.global_position = mc_pos.global_position
	npc.global_position = nilam_pos.global_position

func _on_dialogue_actionable_2d_body_entered(_body: Node2D) -> void:
	dialogue_act.action()


@onready var nilam_action: DialogueActionable2D = $"Prologue item/NilamAction"
func _on_nilam_action_body_entered(_body: Node2D) -> void:
	nilam_action.action()
	pass # Replace with function body.
