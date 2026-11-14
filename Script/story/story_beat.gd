@tool
class_name StoryBeat
extends Resource

## A Beat is the unit you can come back to: one story scene, one save point.
##
## Why a Beat and not a Chapter or an Objective:
##   Chapter   too big to replay when a student quits mid-way
##   Objective too small — one save point per herb collected is noise
##   Beat      ~2-5 minutes of play; resumable without being punishing
##
## `resume_marker` is the NAME of a Marker2D in the chapter scene. Saving a name
## rather than a Vector2 means editing the map cannot strand the player inside a
## wall — the marker simply moves with the level.

@export var id: String = ""
@export var title: String = ""

## Node name of a Marker2D in the chapter scene, e.g. "MC_pos". Empty = leave the
## player wherever the scene puts them.
@export var resume_marker: String = ""

## "" , or "melaka" to run the chapter scene's transport step on resume.
@export var resume_env: String = ""

@export var objectives: Array[StoryObjective] = []


## Required objectives only. Optional ones never gate a Beat.
func required_objectives() -> Array:
	var out := []
	for o in objectives:
		if o != null and o.required:
			out.append(o)
	return out


func is_complete() -> bool:
	for o in required_objectives():
		if not o.is_satisfied():
			return false
	return true


func objective_by_id(objective_id: String):
	for o in objectives:
		if o != null and o.id == objective_id:
			return o
	return null


## First unsatisfied required objective, or null when the Beat is done.
func next_objective():
	for o in required_objectives():
		if not o.is_satisfied():
			return o
	return null


func done_count() -> int:
	var n := 0
	for o in required_objectives():
		if o.is_satisfied():
			n += 1
	return n


func total_count() -> int:
	return required_objectives().size()
