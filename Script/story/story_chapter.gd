@tool
class_name StoryChapter
extends Resource

## One chapter: an ordered list of Beats plus the scene that plays them.
##
## The method names here (next_beat / all_objectives / done_count / percent) are
## what MissionManager and the chapter-select card already call — they were part of
## the JSON build and are kept so nothing downstream had to change.

@export var id: String = ""
@export var title: String = ""

## res:// path of the chapter scene. A path, not a PackedScene, so opening the
## story resource in the editor does not load every map.
@export_file("*.tscn") var scene_path: String = ""

## Chapter 1 opens from the start; later ones unlock when the previous completes.
@export var unlocked_at_start: bool = false

## Flags wiped when this chapter is replayed, so its triggers fire again. List
## every `once_flag` / `MissionManager.set_flag()` key the chapter uses.
@export var reset_flags: PackedStringArray = []

@export var beats: Array[StoryBeat] = []


func beat_by_id(beat_id: String):
	for b in beats:
		if b != null and b.id == beat_id:
			return b
	return null


func first_beat():
	return beats[0] if not beats.is_empty() else null


## The first Beat that still has work left, or null when the chapter is done.
## Derived on demand, never stored — so a loaded save cannot disagree with itself.
func next_beat():
	for b in beats:
		if b != null and not b.is_complete():
			return b
	return null


## Every objective in the chapter, in reading order. report_progress() scans this,
## which is what makes objectives order-free.
func all_objectives() -> Array:
	var out := []
	for b in beats:
		if b != null:
			out.append_array(b.objectives)
	return out


func is_complete() -> bool:
	if beats.is_empty():
		return false
	for b in beats:
		if b != null and not b.is_complete():
			return false
	return true


## Beats finished. The card renders this as "Scene <done + 1> / <beats.size()>".
func done_count() -> int:
	var n := 0
	for b in beats:
		if b != null and b.is_complete():
			n += 1
	return n


## Required objectives satisfied, for the progress report.
func done_objectives() -> int:
	var n := 0
	for b in beats:
		if b != null:
			n += b.done_count()
	return n


## Required objectives in the whole chapter.
func total_objectives() -> int:
	var n := 0
	for b in beats:
		if b != null:
			n += b.total_count()
	return n


## Objective-granular 0-100, so a long Beat still visibly moves.
func percent() -> int:
	var total := total_objectives()
	if total == 0:
		return 0
	return int(round(100.0 * float(done_objectives()) / float(total)))
