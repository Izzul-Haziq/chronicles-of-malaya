@tool
extends Control

## One chapter tile on the chapter select screen.
##
## `is_unavailable` is still the author's switch, but it is no longer the only
## gate: once a chapter has any progress in the save file it unlocks itself, and
## the Progress label finally shows something real. Set `chapter_id` to the id used
## in res://data/chapter_1.tres to get the counter and the auto-unlock.

@export var Chapter_Image : CompressedTexture2D
@export var Chapter_name : String

@export var Chapter_Scene : PackedScene

@export var is_unavailable : bool = true
## id of this chapter in res://data/story.tres, e.g. "chapter_1". Empty = no counter.
@export var chapter_id : String = ""

@export_tool_button("Update") var update_card : Callable = update

const START_PROMPT := preload("res://Scene/Chapter Start/chapter_start_prompt.tscn")

@onready var image: TextureRect = %Image
@onready var Label_chapter_name: Label = %Chapter_name
@onready var progress: Label = %Progress


func _ready() -> void:
	update()
	# Progress can change while this screen is open only if something else writes
	# it, which is unlikely — but the label must not stay stale on a re-entry.
	if not Engine.is_editor_hint() and MissionManager.has_signal("progress_changed"):
		MissionManager.progress_changed.connect(update)


func _on_enter_pressed() -> void:
	if not _unlocked():
		return
	if Chapter_Scene == null:
		return
	# Nothing saved for this chapter yet: no need to ask anything.
	if not MissionManager.has_save_for(chapter_id):
		_enter()
		return
	_ask_then_enter()


## Asks "continue or start over" before the chapter scene loads, so the player
## never lands in a world state they did not pick.
func _ask_then_enter() -> void:
	var prompt := START_PROMPT.instantiate()
	(get_tree().current_scene as Node).add_child(prompt)
	var info := _progress()
	var choice: String = await prompt.open(Chapter_name, bool(info.get("complete", false)))

	match choice:
		"restart":
			MissionManager.restart_chapter(chapter_id)
			_enter()
		"continue":
			_enter()
		_:
			pass # cancelled — stay on the chapter select


func _enter() -> void:
	if Chapter_Scene:
		SceneTransition.change_scene_to_packed(Chapter_Scene)


@onready var normal: Control = $Normal
@onready var unavailable: Control = $Unavailable


func update() -> void:
	image.texture = Chapter_Image
	Label_chapter_name.text = Chapter_name

	var info := _progress()
	var unlocked := _unlocked()

	#normal.visible = unlocked
	unavailable.visible = not unlocked

	if progress:
		progress.text = _progress_text(info)


func _progress() -> Dictionary:
	if chapter_id == "" or Engine.is_editor_hint():
		return {"done": 0, "total": 0, "percent": 0, "complete": false, "started": false}
	return MissionManager.get_chapter_progress(chapter_id)


## Authored lock, unless the save says the player has already been here.
func _unlocked() -> bool:
	if not is_unavailable:
		return true
	if Engine.is_editor_hint():
		return false
	var info := _progress()
	return info.get("started", false) or info.get("complete", false)


func _progress_text(info: Dictionary) -> String:
	var total := int(info.get("total", 0))
	if total == 0:
		return ""
	if bool(info.get("complete", false)):
		return "Selesai"
	if not bool(info.get("started", false)):
		return "Belum bermula"
	return "Objektif %d / %d · %d%%" % [int(info.get("done", 0)) + 1, total, int(info.get("percent", 0))]
