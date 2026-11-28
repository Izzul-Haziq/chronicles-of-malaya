extends Node
## Put this on a Node in your level. Fill in the inspector:
##   player  -> drag your CharacterBody2D
##   areas   -> Area2D node : AudioStream  (add entries, drag the Area2D in)

const FADE_TIME := 0.5
const SILENT_DB := -40.0

@export var player: CharacterBody2D
@export var area_music: Dictionary[Area2D, AudioStream]

var _player: AudioStreamPlayer
var _tween: Tween
var _current_stream: AudioStream = null
var _inside: Array[Area2D] = []   # areas the player is currently in (latest last)

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = "Music"
	_player.volume_db = SILENT_DB
	_player.finished.connect(_on_finished)
	add_child(_player)

	for area in area_music:
		var s := area_music[area]
		_enable_loop(s)
		area.body_entered.connect(_on_body_entered.bind(area))
		area.body_exited.connect(_on_body_exited.bind(area))

func _on_body_entered(body: Node2D, area: Area2D) -> void:
	if body != player:
		return
	_inside.erase(area)
	_inside.append(area)
	_update_music()

func _on_body_exited(body: Node2D, area: Area2D) -> void:
	if body != player:
		return
	_inside.erase(area)
	_update_music()

func _update_music() -> void:
	# Latest entered area still containing the player wins; none -> silence.
	var next: AudioStream = null
	if not _inside.is_empty():
		next = area_music[_inside.back()]
	if next == _current_stream:   # same track (or still silent) -> keep going
		return
	_current_stream = next
	_fade_to(next)

func _fade_to(next: AudioStream) -> void:
	if _tween:
		_tween.kill()
	if not _player.playing and next == null:
		return

	_tween = create_tween()
	if _player.playing:
		_tween.tween_property(_player, "volume_db", SILENT_DB, FADE_TIME)
		_tween.tween_callback(_player.stop)
	if next != null:
		_tween.tween_callback(_start.bind(next))
		_tween.tween_property(_player, "volume_db", 0.0, FADE_TIME)

func _start(stream: AudioStream) -> void:
	_player.stream = stream
	_player.volume_db = SILENT_DB
	_player.play()

func _enable_loop(s: AudioStream) -> void:
	if s is AudioStreamOggVorbis or s is AudioStreamMP3:
		s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD

func _on_finished() -> void:
	# Fallback loop if the stream ended while we still want it.
	if _current_stream != null and _player.stream == _current_stream:
		_player.play()
