class_name ButtonAudioComponent
extends Node

# Allows you to set unique sounds per button in the inspector if desired
@export var custom_click_sound: AudioStream
@export var custom_hover_sound: AudioStream

func _ready() -> void:
	var parent = get_parent()
	
	# Verify that this component was actually placed inside a Button
	if parent is BaseButton: 
		# Connect the parent's signals to this component
		parent.pressed.connect(_on_parent_pressed)
		parent.mouse_entered.connect(_on_parent_hovered)

func _on_parent_pressed() -> void:
	# Use the custom sound if provided, otherwise fall back to global default
	var sound = custom_click_sound if custom_click_sound else SoundManager.click_sound
	if sound:
		SoundManager.play_sfx(sound)

func _on_parent_hovered() -> void:
	var sound = custom_hover_sound if custom_hover_sound else SoundManager.hover_sound
	if sound:
		SoundManager.play_sfx(sound)
