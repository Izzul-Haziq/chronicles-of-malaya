extends GameTestCase

## Saving: the version gate, "is there progress to continue", and what a restart
## clears. These are the checks that protect a player's progress from a content
## change — the thing that is invisible until it bites.

const SAVE_PATH := "user://progress.cfg"


func run() -> void:
	print("=== save version gate ===")
	MissionManager.reset_progress()

	# A save written before versioning existed must be thrown away, not guessed at.
	var legacy := ConfigFile.new()
	legacy.set_value("progress", "objectives", {"found_forest": 1})
	legacy.set_value("progress", "flags", {"intro_seen": true})
	legacy.save(SAVE_PATH)
	check(FileAccess.file_exists(SAVE_PATH), "a legacy save exists")
	check(not MissionManager.load_progress(), "a legacy save is rejected")
	check(not FileAccess.file_exists(SAVE_PATH), "and the file is deleted")

	# What this build writes must round-trip.
	MissionManager.report_progress("found_forest")
	await get_tree().process_frame
	await get_tree().process_frame
	check(FileAccess.file_exists(SAVE_PATH), "progress writes a save")

	var written := ConfigFile.new()
	written.load(SAVE_PATH)
	eq(int(written.get_value("progress", "version", -1)), MissionManager.SAVE_VERSION,
		"the save carries the current version")
	check(MissionManager.load_progress(), "the current save loads")

	print("=== has_save_for ===")
	MissionManager.reset_progress()
	check(not MissionManager.has_save_for("chapter_1"), "a fresh profile has no save")
	check(not MissionManager.has_save_for("does_not_exist"), "an unknown chapter is safe")
	MissionManager.report_progress("found_forest")
	await get_tree().process_frame
	await get_tree().process_frame
	check(MissionManager.has_save_for("chapter_1"), "progress counts as a save")

	print("=== restart clears the chapter, and only that chapter ===")
	MissionManager.report_progress("well")
	MissionManager.set_flag("talk_hassan", true)
	MissionManager.set_flag("in_melaka", true)
	MissionManager.set_flag("some_other_chapter_flag", true)

	MissionManager.restart_chapter("chapter_1")
	check(not MissionManager.has_flag("talk_hassan"), "a chapter flag is cleared")
	check(not MissionManager.has_flag("in_melaka"), "in_melaka is cleared")
	check(MissionManager.has_flag("some_other_chapter_flag"),
		"a flag outside reset_flags is untouched")
	eq(MissionManager.get_chapter_progress("chapter_1")["percent"], 0, "progress is back to 0")
	eq(MissionManager.get_current_beat().id, "beat_1_forest", "back on the first beat")
	eq(MissionManager.get_resume_marker(), "Start_pos", "and back at the first marker")

	print("=== begin_chapter only restarts a finished chapter ===")
	MissionManager.report_progress("found_forest")
	check(not MissionManager.begin_chapter("chapter_1"), "a live chapter is not restarted")
	eq(MissionManager.get_chapter_progress("chapter_1")["percent"], 8,
		"progress survives begin_chapter (1/12 objectives)")

	MissionManager.reset_progress()
