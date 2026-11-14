extends GameTestCase

## The story tree and the two .dialogue files must agree with each other.
##
## These are the checks that catch typos: an objective id written differently in
## the dialogue, a beat pointing at a marker that was renamed, a waypoint aimed at
## an alias that does not exist.

const SCENE := "res://Game/Chapter_Scene/Chapter 1/chapter_1_scene.tscn"
const DIALOGUES := [
	"res://Game/Dialogue/Chapter 1 Dialogue/in forest 1.dialogue",
	"res://Game/Dialogue/Chapter 1 Dialogue/melaka 1.dialogue",
]

## Beat titles, in order. Update this when you add or reorder beats.
const BEAT_TITLES := [
	"Di dalam Hutan", "Perigi Hikayat", "Sampai di Melaka", "Kehidupan rakyat Melaka",
	"Penjaga Ketenteraman", "Gerbang Istana", "Di dalam Istana", "Pejalanan Pulang",
]


func run() -> void:
	var chapter = MissionManager.chapter_by_id("chapter_1")
	check(chapter != null, "chapter_1 exists in data/story.tres")
	if chapter == null:
		return

	eq(chapter.title, "Warisan Negara Bangsa", "chapter title")
	eq(chapter.beats.size(), BEAT_TITLES.size(), "beat count")

	var titles: Array = []
	for beat in chapter.beats:
		titles.append(beat.title)
	eq(titles, BEAT_TITLES, "beat titles, in order")

	# Every beat needs a marker that actually exists in the scene.
	var scene_text := read_file(SCENE)
	for beat in chapter.beats:
		check(beat.resume_marker != "", "%s has a resume_marker" % beat.id)
		check(scene_text.contains('name="%s"' % beat.resume_marker),
			"%s marker '%s' exists in the scene" % [beat.id, beat.resume_marker])

	# Objective ids and target_ids must be unique and non-empty.
	var objective_ids := {}
	for objective in chapter.all_objectives():
		check(objective.id != "", "an objective has an empty id")
		check(not objective_ids.has(objective.id), "duplicate objective id '%s'" % objective.id)
		objective_ids[objective.id] = true
		check(objective.target_id != "", "%s has a target_id" % objective.id)
		check(objective.text != "", "%s has HUD text" % objective.id)

	# Dialogue → objectives: every report_progress target must exist.
	var report_re := RegEx.new()
	report_re.compile('report_progress\\("([^"]*)"\\)')
	for path in DIALOGUES:
		for m in report_re.search_all(read_file(path)):
			var target := m.get_string(1)
			check(target in objective_ids,
				"%s reports '%s' which has no objective" % [path.get_file(), target])

	# Dialogue → aliases: every waypoint target must resolve.
	var known := _dialogue_aliases()
	var target_re := RegEx.new()
	target_re.compile("set_target\\((?:(\\w+))?\\)")
	for path in DIALOGUES:
		for m in target_re.search_all(read_file(path)):
			var alias := m.get_string(1)
			if alias != "":
				check(known.has(alias),
					"%s aims the waypoint at '%s' which is not a known alias" % [path.get_file(), alias])

	# No alias may be registered twice, or one silently overwrites the other.
	var alias_re := RegEx.new()
	alias_re.compile('(?m)^alias = "([^"]+)"')
	var seen := {}
	for m in alias_re.search_all(scene_text):
		var alias := m.get_string(1)
		check(not seen.has(alias), "alias '%s' is used by two DialogueStateContexts" % alias)
		seen[alias] = true


## Aliases available to dialogue: this scene plus the instanced player/waypoint/camera.
func _dialogue_aliases() -> Dictionary:
	var alias_re := RegEx.new()
	alias_re.compile('(?m)^alias = "([^"]+)"')
	var known := {}
	for path in [
			SCENE,
			"res://Game/Player/player.tscn",
			"res://Game/Player/Waypoint/waypoint.tscn",
			"res://Component/Camera/camera.tscn"]:
		for m in alias_re.search_all(read_file(path)):
			known[m.get_string(1)] = true
	# `middle` is a property on the trigger itself, passed in as extra dialogue state.
	known["middle"] = true
	return known
