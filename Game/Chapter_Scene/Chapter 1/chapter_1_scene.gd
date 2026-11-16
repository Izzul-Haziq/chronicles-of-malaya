extends Node2D

const IN_FOREST_1 = preload("uid://w57kbebmoac3")

const FLAG_INTRO_SEEN := "intro_seen"
const FLAG_IN_MELAKA := "in_melaka"


## Which chapter in data/story.tres this scene plays. Used to reset a finished
## chapter when the player walks back in, so it replays from Beat 1.
@export var chapter_id: String = "chapter_1"

@onready var prologue_map: Node2D = $"World/Prologue Map"
@onready var camera: GameCamera = $Camera
@onready var player: CharacterBody2D = $Entities/Player
@onready var mc_pos: Marker2D = $Markers/MC_pos
@onready var nilam_pos: Marker2D = $Markers/Nilam_pos
@onready var npc: NPC = $Entities/NPC_Nilam


func _ready() -> void:
	# interactable_area.gd reads Global.player to place itself between the player
	# and the NPC during dialogue. Nothing used to set it, so that never worked.
	Global.player = player

	# Wall-clock playtime starts here and is flushed by MissionManager on every
	# save, so a killed process cannot lose more than the last save window.
	MissionManager.start_play_session()

	# A chapter that was already finished starts over: objectives and trigger
	# flags are wiped, so `_resume_or_open()` below naturally lands on Beat 1 and
	# replays the intro instead of dropping the player at the last marker.
	MissionManager.begin_chapter(chapter_id)

	camera.target = player
	camera.return_to_player()

	await _resume_or_open()


## Resume first, then decide whether the intro still needs to play.
##
## Progress lives in MissionManager (user://progress.cfg), so this scene only has
## to ask two questions: which environment should be active, and where does the
## current Beat expect the player to stand?
func _resume_or_open() -> void:
	var env := MissionManager.get_resume_env()
	var in_melaka: bool = env == "melaka" or MissionManager.has_flag(FLAG_IN_MELAKA)

	# Night belongs to the forest. Setting it from the resume state means a load
	# can never inherit the wrong lighting, whichever order things ran in.
	prologue_map.set_night(not in_melaka)

	if in_melaka:
		transport_to_melaka()

	_move_to_marker(MissionManager.get_resume_marker())

	if MissionManager.has_flag(FLAG_INTRO_SEEN):
		player.input_enabled = true
		return

	await opening()
	MissionManager.set_flag(FLAG_INTRO_SEEN, true)


func _move_to_marker(marker_name: String) -> void:
	if marker_name == "":
		return
	# A saved marker NAME, never coordinates: editing the map moves the marker, so
	# a returning player cannot end up inside a wall.
	var marker := get_node_or_null(NodePath("Markers/" + marker_name))
	if marker is Node2D:
		player.global_position = marker.global_position
		camera.return_to_player()
	else:
		push_warning("chapter_1_scene: resume marker '%s' not found" % marker_name)


func opening() -> void:
	# Night only over the forest map, and set (not toggled) so a resume cannot
	# leave the wrong lighting behind.
	prologue_map.set_night(true)
	player.input_enabled = false
	DialogueManager.show_dialogue_balloon(IN_FOREST_1, "first_dialogue")
	await DialogueManager.dialogue_ended
	player.input_enabled = true


## Moves the player and Nilam into the Melaka half of the chapter and marks the
## world state as persisted, so a resume does not undo it.
func transport_to_melaka() -> void:
	prologue_map.set_night(false)
	player.global_position = mc_pos.global_position
	npc.global_position = nilam_pos.global_position
	MissionManager.set_flag(FLAG_IN_MELAKA, true)


## Called from the last line of melaka 1.dialogue. Closes the chapter out: the
## final objective, then the end screen.
func chapter_end() -> void:
	# Bank the session before the scene change, otherwise the finish screen would
	# report a playtime that is missing the last stretch.
	MissionManager.stop_play_session()
	await SceneTransition.fade_out()
	SceneTransition.change_scene_to_packed(Global.CHAPTER_END)


func _exit_tree() -> void:
	MissionManager.stop_play_session()


func start_sultan_game():
	var result: Dictionary = await DragDropBoard.play("res://Game/Component/games/Sultan_game.tscn")
	print(result)

func start_law_game():
	var result: Dictionary = await DragDropBoard.play("res://Game/Component/games/law_game.tscn")
	print(result)
