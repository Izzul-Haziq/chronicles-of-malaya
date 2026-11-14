@tool
extends Node2D

@export_tool_button("Toggle_enviroment") var change_env : Callable = change_enviroment
@onready var canvas_modulate: CanvasModulate = $CanvasModulate

func change_enviroment():
	canvas_modulate.visible = !canvas_modulate.visible
