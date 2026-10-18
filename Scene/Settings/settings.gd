extends Control
@onready var sfx_check: CheckButton = %SFX_Check
@onready var music_check: CheckButton = %Music_Check

func _ready() -> void:
	hide()
	sfx_check.toggled.connect(_change_mute_channel.bind("SFX"))
	music_check.toggled.connect(_change_mute_channel.bind("Music"))

func _on_back_button_pressed() -> void:
	hide()

func _change_mute_channel(mute, bus_name):
	AudioServer.set_bus_mute(_get_bus_index(bus_name), mute)

func _get_bus_index(bus_name):
	return AudioServer.get_bus_index(bus_name)
