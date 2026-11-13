extends Control

const SETTINGS_PATH := "user://settings.cfg"

@onready var sfx_check: CheckButton = %SFX_Check
@onready var music_check: CheckButton = %Music_Check
@onready var close: Button = %close

func _ready() -> void:
	hide()
	
	# 1. Load saved settings and sync UI before connecting signals
	_load_settings()
	
	# 2. Connect UI signals
	sfx_check.toggled.connect(_change_mute_channel.bind("SFX"))
	music_check.toggled.connect(_change_mute_channel.bind("Music"))
	close.pressed.connect(_close_menu)

func _on_back_button_pressed() -> void:
	_close_menu()

func _close_menu() -> void:
	_save_settings()
	hide()

func _change_mute_channel(mute: bool, bus_name: String) -> void:
	var bus_idx := _get_bus_index(bus_name)
	if bus_idx != -1:
		AudioServer.set_bus_mute(bus_idx, mute)
	_save_settings()

func _get_bus_index(bus_name: String) -> int:
	return AudioServer.get_bus_index(bus_name)

func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "sfx_muted", sfx_check.button_pressed)
	config.set_value("audio", "music_muted", music_check.button_pressed)
	
	var err := config.save(SETTINGS_PATH)
	if err != OK:
		push_error("Failed to save settings on device: " + str(err))

func _load_settings() -> void:
	var config := ConfigFile.new()
	var err := config.load(SETTINGS_PATH)
	
	# Default to unmuted (false) if no save file exists yet
	var sfx_muted: bool = config.get_value("audio", "sfx_muted", false) if err == OK else false
	var music_muted: bool = config.get_value("audio", "music_muted", false) if err == OK else false
	
	# Apply to AudioServer immediately on startup
	var sfx_idx := _get_bus_index("SFX")
	if sfx_idx != -1:
		AudioServer.set_bus_mute(sfx_idx, sfx_muted)
		
	var music_idx := _get_bus_index("Music")
	if music_idx != -1:
		AudioServer.set_bus_mute(music_idx, music_muted)
	
	# Update checkboxes visually without firing the 'toggled' signal
	sfx_check.set_pressed_no_signal(sfx_muted)
	music_check.set_pressed_no_signal(music_muted)
