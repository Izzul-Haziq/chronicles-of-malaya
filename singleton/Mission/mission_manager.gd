extends Node

signal mission_updated(mission: Mission, current: int)
signal mission_completed(mission: Mission)
signal chapter_completed(chapter: Chapter)
signal all_missions_completed

# Order here = order of the story
var chapters: Array[Chapter] = [
	preload("res://Game/Chapter Mission/Chapter 1/_Chapter_1_res.tres")
]

var chapter_index: int = 0
var mission_index: int = 0
var mission_progress: int = 0

# ---------- Getting the current state ----------

func get_current_chapter() -> Chapter:
	if chapter_index < 0 or chapter_index >= chapters.size():
		return null
	return chapters[chapter_index]

func get_chapter_title() -> String:
	if chapter_index < 0 or chapter_index >= chapters.size():
		return ""
	var chapter : Chapter = get_current_chapter()
	return "Chapter %d: %s" % [chapter_index + 1, chapter.title]

func get_current() -> Mission:
	var ch := get_current_chapter()
	if ch == null or mission_index >= ch.missions.size():
		return null
	return ch.missions[mission_index]

func get_objective_text() -> String:
	var m := get_current()
	if m == null:
		return "All chapters complete!"
	if m.required_amount == 1:
		return m.objective_text
	return "%s (%d/%d)" % [m.objective_text, mission_progress, m.required_amount]

func is_finished() -> bool:
	return get_current_chapter() == null

# ---------- Reporting progress (called by the rest of your game) ----------

func report_progress(target_id: String, amount: int = 1) -> void:
	var m := get_current()
	if m == null or m.target_id != target_id:
		return
	mission_progress = min(mission_progress + amount, m.required_amount)
	mission_updated.emit(m, mission_progress)
	if mission_progress >= m.required_amount:
		_complete()

func _complete() -> void:
	var chapter := get_current_chapter()
	var finished_mission := get_current()
	mission_completed.emit(finished_mission)

	mission_index += 1
	mission_progress = 0

	# Was that the last mission in this chapter?
	if mission_index >= chapter.missions.size():
		chapter_index += 1
		mission_index = 0
		chapter_completed.emit(chapter)
		if get_current_chapter() == null:
			all_missions_completed.emit()
			return

	mission_updated.emit(get_current(), 0)

# ---------- Save / load ----------

func get_save_data() -> Dictionary:
	return {
		"chapter_index": chapter_index,
		"mission_index": mission_index,
		"mission_progress": mission_progress,
	}

func load_save_data(data: Dictionary) -> void:
	chapter_index = int(data.get("chapter_index", 0))
	mission_index = int(data.get("mission_index", 0))
	mission_progress = int(data.get("mission_progress", 0))
	mission_updated.emit(get_current(), mission_progress)

func reset() -> void:
	chapter_index = 0
	mission_index = 0
	mission_progress = 0
	mission_updated.emit(get_current(), 0)
