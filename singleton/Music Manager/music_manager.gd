extends Node

const FADE_TIME := 0.5
const SILENT_DB := -40.0

# 1) scene name → music id (String). "silence" = stop music here.
@export var scene_music: Dictionary[String, String]

# 2) music id → stream. Edit once, applies everywhere.
@export var tracks: Dictionary[String, AudioStream]

var player: AudioStreamPlayer
var _tween: Tween
var _current_id: String = ""

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.bus = "Music"
	add_child(player)
	get_tree().scene_changed.connect(_on_scene_changed)

func _on_scene_changed() -> void:
	await get_tree().process_frame
	var scene := get_tree().current_scene
	if scene == null:
		return

	var id: String = scene_music.get(scene.name, "")
	if id == _current_id:      # already on this music → keep playing
		return
	_current_id = id

	if id == "" or id == "silence":
		_fade_to(null)
	elif tracks.has(id):
		_fade_to(tracks[id])
	else:
		push_warning("MusicManager: unknown music id '%s'" % id)

func _fade_to(next: AudioStream) -> void:
	if _tween:
		_tween.kill()
	if not player.playing and next == null:
		return

	_tween = create_tween()
	if player.playing:
		_tween.tween_property(player, "volume_db", SILENT_DB, FADE_TIME)
		_tween.tween_callback(player.stop)
	if next != null:
		_tween.tween_callback(_start.bind(next))
		_tween.tween_property(player, "volume_db", 0.0, FADE_TIME)

func _start(stream: AudioStream) -> void:
	player.stream = stream
	player.volume_db = SILENT_DB
	player.play()
