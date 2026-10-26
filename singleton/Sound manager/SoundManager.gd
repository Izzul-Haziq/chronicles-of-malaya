extends Node

# Global fallback sounds if a button doesn't have a custom one set
@export var click_sound: AudioStream
@export var hover_sound: AudioStream

## Universal function to play any SFX instantly without cutting off
func play_sfx(stream: AudioStream) -> void:
	var player = AudioStreamPlayer.new()
	player.stream = stream
	player.bus = "SFX" # Make sure you have an "SFX" audio bus in Godot!
	add_child(player)
	
	player.play()
	
	# Automatically clean up and delete the player node when the sound ends
	player.finished.connect(player.queue_free)
