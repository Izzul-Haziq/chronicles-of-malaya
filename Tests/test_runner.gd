extends Node
class_name GameTestRunner

## Runs every suite in `Tests/suites/`, prints a summary, and exits non-zero if
## anything failed — so it can be used from a terminal or CI later.
##
##   godot --headless --path <project> "res://Tests/test_runner.tscn"
##
## Your own save is backed up before the run and restored after, because the
## suites write to user://progress.cfg.

const SUITES: Array[Script] = [
	preload("res://Tests/suites/test_story_dialogue.gd"),
	preload("res://Tests/suites/test_save_progress.gd"),
	preload("res://Tests/suites/test_chapter_scene.gd"),
	preload("res://Tests/suites/test_ui_screens.gd"),
	preload("res://Tests/suites/test_drag_drop.gd"),
	preload("res://Tests/suites/test_progress_sync.gd"),
	preload("res://Tests/suites/test_account_routing.gd"),
	preload("res://Tests/suites/test_result_screen_report.gd"),
]

const SAVE_PATH := "user://progress.cfg"
const SAVE_BACKUP := "user://progress.cfg.testbackup"


func _ready() -> void:
	_backup_save()

	var total_checks := 0
	var all_failures: PackedStringArray = []

	for script in SUITES:
		var suite: GameTestCase = script.new()
		add_child(suite)
		var started := Time.get_ticks_msec()
		await suite.run()
		var elapsed := Time.get_ticks_msec() - started

		total_checks += suite.checks
		for failure in suite.failures:
			all_failures.append("%s :: %s" % [script.resource_path.get_file(), failure])

		print("%-28s %3d checks  %5d ms  %s" % [
			script.resource_path.get_file(),
			suite.checks,
			elapsed,
			"OK" if suite.failures.is_empty() else "%d FAILED" % suite.failures.size(),
		])
		# Print as we go, so a crash later in the run cannot hide these.
		for failure in suite.failures:
			print("   FAIL  %s" % failure)
		suite.queue_free()
		await get_tree().process_frame

	_restore_save()

	print("")
	if all_failures.is_empty():
		print("=== %d checks, 0 failures ===" % total_checks)
		get_tree().quit(0)
		return

	print("=== %d checks, %d FAILURES ===" % [total_checks, all_failures.size()])
	for failure in all_failures:
		print("  FAIL  ", failure)
	get_tree().quit(1)


func _backup_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		print("(no existing save to protect)")
		return
	var err := DirAccess.copy_absolute(
		ProjectSettings.globalize_path(SAVE_PATH),
		ProjectSettings.globalize_path(SAVE_BACKUP))
	if err != OK or not FileAccess.file_exists(SAVE_BACKUP):
		push_warning("TestRunner: could not back up the save (%s)" % error_string(err))
	else:
		print("(your save was backed up and will be restored)")


func _restore_save() -> void:
	# Wipe whatever the suites left behind, then put the player's save back.
	MissionManager.reset_progress()
	if not FileAccess.file_exists(SAVE_BACKUP):
		return
	var err := DirAccess.copy_absolute(
		ProjectSettings.globalize_path(SAVE_BACKUP),
		ProjectSettings.globalize_path(SAVE_PATH))
	if err == OK and FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_BACKUP))
		print("(your save was restored)")
	else:
		push_warning("TestRunner: could not restore the save (%s) — it is still at %s"
			% [error_string(err), SAVE_BACKUP])
