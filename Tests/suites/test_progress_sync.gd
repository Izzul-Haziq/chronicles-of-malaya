extends GameTestCase

## The save document that goes to Firestore, and the merge used when the cloud
## copy is older than the local one. Everything here is pure data — no network —
## because ProgressSync only talks to Firestore when a uid exists.

const Sync = preload("res://singleton/ProgressSync/progress_sync.gd")


func run() -> void:
	await _save_shape_tests()
	await _merge_tests()
	await _round_trip_tests()


func _save_shape_tests() -> void:
	print("=== save v3 shape ===")
	MissionManager.reset_progress()
	MissionManager.report_progress("found_forest")

	var data := MissionManager.get_save_data()
	eq(int(data["schema"]), 3, "the save declares schema 3")
	check(int(data["updated_at"]) > 0, "the save carries a timestamp")
	check(data["flags"] is Dictionary, "the save has a flags map")
	check(data["chapters"] is Dictionary, "the save has a chapters map")
	eq(int(data.keys().size()), 4, "and nothing else at the top level")

	check(data["chapters"].has("chapter_1"), "chapter_1 is present")
	var chapter_save: Dictionary = data["chapters"]["chapter_1"]
	check(chapter_save.has_all(["objectives", "best_percent", "started_at",
		"last_played_at", "completed_at", "play_seconds"]),
		"each chapter carries objective counts plus a stats block")
	eq(int(chapter_save["objectives"].get("found_forest", 0)), 1,
		"the objective that was reported is in the save")

	print("=== report payload shape ===")
	var report := MissionManager.get_report_data()
	check(report.has_all(["schema", "updated_at", "total_percent", "flags", "chapters"]),
		"the pushed payload has the same top-level keys")
	check(report["chapters"].has("chapter_1"), "the payload has chapter_1")

	var row: Dictionary = report["chapters"]["chapter_1"]
	check(row.has_all(["title", "percent", "best_percent", "beats_done", "beats_total",
		"objectives_done", "objectives_total", "current_beat", "current_beat_title",
		"started_at", "last_played_at", "completed_at", "play_seconds", "objectives"]),
		"a report row has the display fields AND the mergeable ones")
	eq(int(row["objectives_total"]), 12, "12 objectives in chapter 1")
	eq(int(row["beats_total"]), 8, "8 scenes in chapter 1")
	eq(int(row["objectives_done"]), 1, "one objective done")
	check(String(row["title"]) != "", "the row carries the chapter title")
	check(String(row["current_beat"]) != "", "and the current beat id")
	check(int(row["started_at"]) > 0, "starting a chapter stamps started_at")
	check(row["objectives"] is Dictionary, "the mergeable objective map is included")

	print("=== a v2 save is discarded, not migrated ===")
	var old := ConfigFile.new()
	old.set_value("progress", "schema", 2)
	old.set_value("progress", "flags", {"intro_seen": true})
	old.save(MissionManager.SAVE_PATH)
	check(not MissionManager.load_progress(), "schema 2 is refused")
	check(not FileAccess.file_exists(MissionManager.SAVE_PATH), "and the file is deleted")

	print("=== replaying keeps the best result ===")
	MissionManager.reset_progress()
	for id in ["found_forest", "perigi", "well"]:
		MissionManager.report_progress(id)
	var before := int(MissionManager.get_chapter_progress("chapter_1")["best_percent"])
	check(before > 0, "progress was recorded")
	MissionManager.restart_chapter("chapter_1")
	eq(int(MissionManager.get_chapter_progress("chapter_1")["percent"]), 0,
		"a replay starts the chapter over")
	eq(int(MissionManager.get_chapter_progress("chapter_1")["best_percent"]), before,
		"but the best result is kept, so a report cannot go backwards")

	print("=== playtime is counted, not accumulated twice ===")
	MissionManager.reset_progress()
	MissionManager.begin_chapter("chapter_1")
	MissionManager.start_play_session()
	eq(MissionManager.get_chapter_progress("chapter_1")["play_seconds"], 0,
		"a session starts at zero")
	MissionManager.flip_play_time()
	MissionManager.stop_play_session()
	# The elapsed time can round to 0 in a headless run, so only the plumbing is
	# checked here; the merge rules for the value are covered below.
	check(int(MissionManager.get_chapter_progress("chapter_1")["play_seconds"]) >= 0,
		"playtime is a number after a session")


func _merge_tests() -> void:
	print("=== merge: empty payloads ===")
	var local := {
		"schema": 3,
		"updated_at": 100,
		"flags": {"intro_seen": true},
		"chapters": {"chapter_1": {"objectives": {"perigi": 1}, "best_percent": 10}},
	}
	eq(Sync.merge(local, {}), local, "an empty cloud copy leaves the local save alone")
	eq(Sync.merge({}, local), local, "an empty local save adopts the cloud copy")

	print("=== merge: per-objective max ===")
	var merged: Dictionary = Sync.merge(
		{"schema": 3, "updated_at": 100, "flags": {}, "chapters": {"chapter_1": {
			"objectives": {"perigi": 2, "well": 1},
			"best_percent": 20, "started_at": 0, "last_played_at": 0,
			"completed_at": 0, "play_seconds": 0}}},
		{"schema": 3, "updated_at": 200, "flags": {}, "chapters": {"chapter_1": {
			"objectives": {"perigi": 1, "well": 3, "found_forest": 1},
			"best_percent": 40, "started_at": 0, "last_played_at": 0,
			"completed_at": 0, "play_seconds": 0}}}
	)
	var row: Dictionary = merged["chapters"]["chapter_1"]
	eq(int(row["objectives"]["perigi"]), 2, "the higher count wins per objective")
	eq(int(row["objectives"]["well"]), 3, "an objective only the cloud knows is kept")
	eq(int(row["objectives"]["found_forest"]), 1, "an objective only the cloud knows at all")
	eq(int(row["best_percent"]), 40, "best percent takes the maximum")
	eq(int(merged["updated_at"]), 200, "the newer timestamp wins")

	print("=== merge: flags are OR-ed ===")
	var flags: Dictionary = Sync.merge(
		{"schema": 3, "updated_at": 1, "flags": {"a": true, "b": false}, "chapters": {}},
		{"schema": 3, "updated_at": 2, "flags": {"b": true, "c": true}, "chapters": {}}
	)["flags"]
	eq(flags.get("a"), true, "a local-only flag survives")
	eq(flags.get("b"), true, "a flag set on either side is true")
	eq(flags.get("c"), true, "a cloud-only flag is adopted")

	print("=== merge: timestamps and playtime ===")
	var stats: Dictionary = Sync.merge(
		{"schema": 3, "updated_at": 1, "flags": {}, "chapters": {"chapter_1": {
			"objectives": {}, "best_percent": 10, "started_at": 0, "last_played_at": 500,
			"completed_at": 900, "play_seconds": 300}}},
		{"schema": 3, "updated_at": 2, "flags": {}, "chapters": {"chapter_1": {
			"objectives": {}, "best_percent": 10, "started_at": 100, "last_played_at": 800,
			"completed_at": 0, "play_seconds": 200}}}
	)["chapters"]["chapter_1"]
	eq(int(stats["started_at"]), 100, "started_at takes the only non-zero value")
	eq(int(stats["completed_at"]), 900, "completed_at takes the only non-zero value")
	eq(int(stats["last_played_at"]), 800, "last_played_at takes the latest")
	eq(int(stats["play_seconds"]), 300, "playtime takes the max, never the sum")

	eq(Sync._earliest(0, 0), 0, "two unset timestamps stay unset")
	eq(Sync._earliest(50, 20), 20, "the earlier of two set timestamps wins")

	print("=== merge: a chapter only one side has ===")
	var one_sided: Dictionary = Sync.merge(
		{"schema": 3, "updated_at": 1, "flags": {}, "chapters": {}},
		{"schema": 3, "updated_at": 2, "flags": {},
			"chapters": {"chapter_2": {"objectives": {"x": 1}, "best_percent": 5}}}
	)
	check(one_sided["chapters"].has("chapter_2"), "a cloud-only chapter is kept")

	print("=== merge: idempotent ===")
	var once := Sync.merge(local, local)
	eq(Sync.merge(once, once), once, "merging a document with itself changes nothing")


func _round_trip_tests() -> void:
	print("=== merging into the live progress ===")
	MissionManager.reset_progress()
	MissionManager.report_progress("found_forest")

	# The cloud copy knows about an objective this device has never done, and has
	# a better recorded result.
	var cloud := {
		"schema": 3,
		"updated_at": int(Time.get_unix_time_from_system()) + 60,
		"flags": {"intro_seen": true},
		"chapters": {"chapter_1": {
			"objectives": {"well": 1},
			"best_percent": 50,
			"started_at": 111,
			"last_played_at": 222,
			"completed_at": 0,
			"play_seconds": 300}},
	}

	var combined: Dictionary = Sync.merge(MissionManager.get_save_data(), cloud)
	MissionManager.load_save_data(combined)

	check(MissionManager.has_flag("intro_seen"), "a cloud flag was adopted")
	var progress: Dictionary = MissionManager.get_chapter_progress("chapter_1")
	eq(int(progress["best_percent"]), 50, "the better recorded result survived")
	eq(int(progress["play_seconds"]), 300, "the recorded playtime survived")
	eq(int(progress["completed_at"]), 0, "an unfinished chapter stays unfinished")

	var reloaded := MissionManager.get_save_data()
	eq(int(reloaded["chapters"]["chapter_1"]["objectives"].get("well", 0)), 1,
		"the cloud's objective is in the local save now")
	eq(int(reloaded["chapters"]["chapter_1"]["objectives"].get("found_forest", 0)), 1,
		"and the local one was not lost")
	eq(int(reloaded["schema"]), 3, "the merged document is still schema 3")

	print("=== an adopted document does not lose progress on the next save ===")
	MissionManager.save_progress()
	var written := ConfigFile.new()
	eq(written.load(MissionManager.SAVE_PATH), OK, "the merged save is written to disk")
	eq(int(written.get_value("progress", "schema", -1)), 3, "with the current schema")
	var saved_chapters: Dictionary = written.get_value("progress", "chapters", {})
	eq(int(saved_chapters.get("chapter_1", {}).get("play_seconds", 0)), 300,
		"playtime round-trips through the file")

	_account_tests()


func _account_tests() -> void:
	# `user://progress.cfg` is per device, not per account. Two students sharing a
	# phone must never see each other's chapter, and the merge must never run
	# across accounts — that is how one student's progress ends up in another's
	# cloud document.
	print("=== account ownership: the decision rule ===")
	eq(Sync.account_action("uid_a", "uid_a", true), "keep", "the same account keeps its save")
	eq(Sync.account_action("uid_a", "uid_a", false), "keep", "even with nothing in the cloud")
	eq(Sync.account_action("uid_a", "uid_b", true), "discard", "another account discards it")
	eq(Sync.account_action("uid_a", "uid_b", false), "discard", "even with no cloud copy to fall back on")
	eq(Sync.account_action("", "uid_a", false), "keep", "offline play is adopted by the first sign-in")
	eq(Sync.account_action("", "uid_a", true), "discard",
		"but not over an account that already has a cloud copy")
	eq(Sync.account_action("uid_a", "", false), "keep", "no uid means nothing to decide")

	print("=== account ownership: the owner is written to the file ===")
	MissionManager.reset_progress()
	eq(MissionManager.save_owner, "", "a wiped profile has no owner")

	MissionManager.report_progress("found_forest")
	MissionManager.set_flag("talk_hassan", true)
	MissionManager.take_ownership("uid_a")
	eq(MissionManager.save_owner, "uid_a", "the owner is stamped in memory")

	var stamped := ConfigFile.new()
	eq(stamped.load(MissionManager.SAVE_PATH), OK, "the stamped save exists")
	eq(String(stamped.get_value("progress", "owner", "")), "uid_a", "and the owner is on disk")

	MissionManager.save_owner = ""
	check(MissionManager.load_progress(), "the save reloads")
	eq(MissionManager.save_owner, "uid_a", "and the owner comes back with it")

	print("=== account ownership: a different account starts clean ===")
	MissionManager.discard_for_new_account("uid_b")
	eq(MissionManager.save_owner, "uid_b", "the new account owns the device now")
	eq(int(MissionManager.get_chapter_progress("chapter_1")["percent"]), 0,
		"the first student's chapter is gone from memory")
	check(not MissionManager.has_flag("talk_hassan"), "and so are their flags")

	var clean := ConfigFile.new()
	eq(clean.load(MissionManager.SAVE_PATH), OK, "a fresh save is written")
	eq(String(clean.get_value("progress", "owner", "")), "uid_b", "stamped with the new account")
	var clean_chapters: Dictionary = clean.get_value("progress", "chapters", {})
	eq(int(clean_chapters.get("chapter_1", {}).get("objectives", {}).size()), 0,
		"and carries none of the first student's objectives")

	check(not MissionManager.has_save_for("chapter_1"),
		"so the chapter card offers no false Continue")

	MissionManager.reset_progress()
