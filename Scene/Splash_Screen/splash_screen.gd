extends Control

@onready var animation_player: AnimationPlayer = $AnimationPlayer

func _ready() -> void:
	animation_player.connect("animation_finished", Splash_finished)
	animation_player.play("Splash")

func Splash_finished(_anim_name : String) -> void:
	SceneTransition.change_scene_to_packed(Global.TEST_SCENE)
	#get_tree().change_scene_to_file("res://Scene/test_scene.tscn") #temporary
