extends GameTestCase

## The chapter scene at runtime: node layout, sprite fitting, trigger modes, the
## floating arrow, and the night state. This is the suite that would have caught
## Godot silently dropping an exported property from the .tscn.

const SCENE := "res://Game/Chapter_Scene/Chapter 1/chapter_1_scene.tscn"

var scene: Node2D


func run() -> void:
	MissionManager.reset_progress()
	scene = (load(SCENE) as PackedScene).instantiate()
	add_child(scene)
	for i in 4:
		await get_tree().physics_frame

	_test_layout()
	_test_sprites()
	_test_triggers()
	await _test_arrow()
	_test_night()

	scene.queue_free()
	await get_tree().process_frame
	MissionManager.reset_progress()


func _test_layout() -> void:
	print("=== scene layout ===")
	for path in ["World", "World/Prologue Map", "World/Chapter 1 Map",
			"Entities", "Entities/Player", "Entities/Player/Waypoint",
			"Entities/NPC_Nilam", "Entities/NPC_PakDaud",
			"Triggers", "Triggers/Area_Perigi",
			"Markers", "Markers/Start_pos", "Camera", "Game UI"]:
		check(scene.get_node_or_null(NodePath(path)) != null, "node %s exists" % path)

	# Beat markers the story refers to must be reachable from the scene root.
	var chapter = MissionManager.chapter_by_id("chapter_1")
	for beat in chapter.beats:
		check(scene.get_node_or_null(NodePath("Markers/" + beat.resume_marker)) is Marker2D,
			"Markers/%s is a Marker2D" % beat.resume_marker)


func _test_sprites() -> void:
	print("=== NPC sprite auto-fit ===")
	var nilam := scene.get_node("Entities/NPC_Nilam") as NPC
	var pak := scene.get_node("Entities/NPC_PakDaud") as NPC

	approx(nilam.sprite.scale.y, nilam.sprite_target_height / nilam.sprite_texture.get_height(), 0.001,
		"Nilam scaled to her target height")
	approx(nilam.sprite.offset.y, -nilam.sprite_texture.get_height() * 0.5, 0.01,
		"Nilam's feet sit on the origin")
	approx(pak.sprite.scale.y, pak.sprite_target_height / pak.sprite_texture.get_height(), 0.001,
		"Pak Daud scaled to his own art, not Nilam's")
	check(pak.sprite_texture != nilam.sprite_texture, "each NPC keeps its own texture")


func _test_triggers() -> void:
	print("=== trigger modes ===")
	var perigi := scene.get_node("Triggers/Area_Perigi") as InteractableArea
	var sultan := scene.get_node("Entities/NPC_Sultan/InteractableArea") as InteractableArea
	var temenggung := scene.get_node("Entities/NPC_Temenggung/InteractableArea") as InteractableArea
	var masuk := scene.get_node("Triggers/Masuk_Istana") as InteractableArea
	var keluar := scene.get_node("Triggers/Keluar_Istana") as InteractableArea

	# The well fires on walk-in, on purpose: it is a spot on the ground, not
	# something you aim at. Do NOT "fix" this back to PRESS_INTERACT without also
	# giving Area_Perigi an `interact_name`.
	eq(perigi.activation, InteractableArea.Activation.WALK_IN, "the well fires when you walk onto it")
	eq(sultan.activation, InteractableArea.Activation.PRESS_INTERACT, "Sultan is press-to-talk")
	eq(temenggung.activation, InteractableArea.Activation.WALK_IN, "Temenggung stops you on touch")
	check(masuk != null, "the palace door carries the trigger script")
	check(keluar != null, "the exit door carries the trigger script")
	eq(masuk.dialogue_cue, "teleport_inside", "entering the palace has a cue")
	eq(keluar.dialogue_cue, "teleport_outside", "leaving the palace has a cue")

	# Every press-to-talk NPC trigger must name its NPC, or the arrow has nowhere to sit.
	for node in scene.get_node("Entities").get_children():
		var area := node.get_node_or_null("InteractableArea") as InteractableArea
		if area == null:
			continue
		check(area.once_flag != "", "%s has an explicit once_flag" % area.name)
		if area.activation == InteractableArea.Activation.PRESS_INTERACT:
			check(area.npc != null, "%s names its npc so the arrow can sit on them" % area.name)


func _test_arrow() -> void:
	print("=== floating arrow ===")
	var player := scene.get_node("Entities/Player")
	var pak_area := scene.get_node("Entities/NPC_PakDaud/InteractableArea") as InteractableArea
	var pak := scene.get_node("Entities/NPC_PakDaud") as NPC
	var perigi := scene.get_node("Triggers/Area_Perigi") as InteractableArea

	# A walk-in trigger on the ground has no npc, so it can never show an arrow.
	# Set the range flag directly: `_on_body_entered` on a WALK_IN area starts the
	# dialogue, which is not what this test is about.
	check(perigi.npc == null, "the well has no npc")
	perigi._player_in_range = true
	perigi._refresh_arrow()
	check(perigi._prompt == null, "a walk-in trigger shows no arrow")
	check(perigi.can_play(), "but it is still interactable")
	perigi._player_in_range = false

	pak_area._on_body_entered(player)
	check(pak_area._prompt != null, "arrow appears on an npc trigger")
	check(pak_area._prompt.get_parent() == pak, "arrow is parented to the NPC, not the trigger")

	var moved_from := pak.global_position
	pak.global_position += Vector2(40, 0)
	await get_tree().process_frame
	approx(pak_area._prompt.global_position.distance_to(pak.global_position + pak_area.prompt_offset),
		0.0, 1.0, "arrow follows the NPC")
	pak.global_position = moved_from

	pak_area._on_body_exited(player)
	check(pak_area._prompt == null, "arrow disappears on exit")


func _test_night() -> void:
	print("=== night state ===")
	var forest := scene.get_node("World/Prologue Map")
	check(forest.get_node_or_null("CanvasModulate") != null, "the forest has a CanvasModulate")
	check(forest.is_night_active(), "the forest starts at night")

	scene.transport_to_melaka()
	check(not forest.is_night_active(), "travelling to Melaka turns night off")
	scene.transport_to_melaka()
	check(not forest.is_night_active(), "calling it twice does not flip it back")

	forest.set_night(true)
	check(forest.is_night_active(), "set_night(true) works")
	forest.set_night(true)
	check(forest.is_night_active(), "set_night is idempotent")
	forest.set_night(false)
