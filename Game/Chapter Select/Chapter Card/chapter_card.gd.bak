@tool
extends Control

@export var Chapter_Image : CompressedTexture2D
@export var Chapter_name : String

@export var Chapter_Scene : PackedScene

@export var is_unavailable : bool = true

@export_tool_button("Update") var update_card : Callable = update

@onready var image: TextureRect = %Image
@onready var Label_chapter_name: Label = %Chapter_name
@onready var progress: Label = %Progress
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	update()
	

func _on_enter_pressed() -> void:
	if Chapter_Scene:
		SceneTransition.change_scene_to_packed(Chapter_Scene)


@onready var normal: Control = $Normal
@onready var unavailable: Control = $Unavailable
func update() -> void:
	image.texture = Chapter_Image
	Label_chapter_name.text = Chapter_name
	
	normal.visible = !is_unavailable
	unavailable.visible = is_unavailable
