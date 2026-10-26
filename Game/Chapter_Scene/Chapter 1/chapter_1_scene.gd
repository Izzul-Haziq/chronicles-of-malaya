extends Node2D

@onready var camera: GameCamera = $Camera
@onready var player: CharacterBody2D = $Player

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	camera.target = player
	camera.return_to_player()
