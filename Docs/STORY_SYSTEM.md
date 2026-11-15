# Story system — how to use it

Chapter → Beat → Objective, defined as Godot **Resources**, saved locally.

Implemented 14 Nov 2026. Replaces the old `MissionManager` + `.tres` missions.
Converted from JSON to Resources the same day — see §9 for why.

## 0. Cheat sheet — the four things you actually do

**Add a line of dialogue** → open a `.dialogue` file in `Game/Dialogue/`, type
`Name: what they say`. Nothing else needed.

**Add an NPC that talks** → drag `Game/NPC/npc.tscn` into the chapter scene (put it under
`Entities`). In the Inspector set `sprite_texture`, `npc_name`, and `Target Height` if they
look too big/small. Give them a trigger (below).

**Add something to interact with** → drag `Game/Component/Interactable Area/interactable_area.tscn`
into the scene. Set `dialogue_resource` (the `.dialogue` file = the `Resource`) and
`dialogue_cue` (the label inside it). Then pick `activation`:

  * `PRESS_INTERACT` — a small arrow floats over it when you get close, and the hand
    button appears. Use for people and objects you choose to interact with.
  * `WALK_IN` — fires the moment you walk into it. Use for cutscenes and surprises.

Tick `interact_once` if it should only ever happen once. Put the trigger under `Triggers/`
if it is a place on the map, or inside the NPC if it should follow them.

**Make the story advance** → somewhere in that `.dialogue`, add a line:

```
$> MissionManager.report_progress("found_forest")
```

The text in quotes is the `target_id` of an Objective in `data/story.tres`. When every
required objective of a Beat is done, the next Beat starts automatically.

**Let the player see progress online** → nothing to do. Signed-in students sync to
`progress/{uid}` a few seconds after each objective; the game's "Progress online" buttons and
`#/progress` on the dashboard read it. See §21.

---

---

## 1. The three tiers

| Tier | What it is | Saved? | Count in a chapter |
|---|---|---|---|
| **Chapter** | one Bab, e.g. "Warisan Negara Bangsa" | — | 1 |
| **Beat** | one story scene, e.g. "Hutan" | ✅ **this is the save point** | 5–8 |
| **Objective** | one thing to do, e.g. "Siasat Perigi Hikayat" | counter only | 3–10 |

**A Beat is where the player resumes.** Not every objective — 300 checkpoints would
be meaningless. A Beat is 2–5 minutes of play: short enough to replay without
annoyance, long enough to be worth saving.

**Objectives are order-free.** Any objective in the *current chapter* can be reported
at any time, including ones that belong to a later Beat. Walking to Nilam before
examining the well records `well` instead of throwing it away.

A Beat completes when every `required` objective is satisfied.

---

## 2. Adding content — edit in the Inspector

The whole story hangs off one file, `res://data/story.tres`, which `MissionManager`
loads by path:

```
res://data/story.tres           StoryBook      ← loaded by MissionManager
├─ chapters[0]  res://data/chapter_1.tres      StoryChapter
│  ├─ beats[0]  res://data/beats/beat_1_forest.tres
│  │  └─ objectives[0]  (inline sub-resource)
│  ├─ beats[1]  res://data/beats/beat_2_perigi.tres
│  └─ beats[2]  res://data/beats/beat_3_melaka.tres
```

**To edit:** double-click `data/story.tres` in the FileSystem dock. The Inspector shows
`Chapters` as a list — expand it, expand a chapter's `Beats`, expand a beat's
`Objectives`, and every field is a labelled input box. Save (Ctrl+S) and press F5.

**To add an objective:** expand a beat → `Objectives` → *Add Element* → set `id`,
`text`, `target_id`. Done, no new file.

**To add a beat:** create `data/beats/beat_4_x.tres` (right-click → *New* →
*Resource*, search "StoryBeat"), fill it in, then drag it into the chapter's `Beats`
array. Or just *Add Element* on `Beats` and pick `StoryBeat` — that keeps the beat
inside `chapter_1.tres`, which is fine too; separate files are only nicer to diff.

**To add a chapter:** create `data/chapter_2.tres` (`StoryChapter`) and add it to
`story.tres`'s `Chapters` array.

### Field reference

**StoryBook** (`data/story.tres`)

| Field | Type | Notes |
|---|---|---|
| `title` | string | Not shown in-game yet |
| `chapters` | array | In play order |

**StoryChapter**

| Field | Type | Notes |
|---|---|---|
| `id` | string | Unique. Used in saves — never rename it once players have progress |
| `title` | string | Shown in the HUD (`Chapter 1: The Road to Melaka`) |
| `scene_path` | file | The `.tscn` that plays this chapter |
| `unlocked_at_start` | bool | Chapter 1 = true; the rest unlock on progress |
| `reset_flags` | strings | Flags wiped when the chapter is replayed. List every trigger `once_flag` and every flag the chapter sets |
| `beats` | array | In play order |

**Beat**

| Field | Type | Notes |
|---|---|---|
| `id` | string | Unique. Used in saves |
| `title` | string | Not shown yet; available for a scene title card |
| `resume_marker` | string | Node name of a `Marker2D` in the chapter scene. `""` = leave the player where the scene puts them |
| `resume_env` | string | `""` or `"melaka"`. `"melaka"` runs the chapter's `transport_to_melaka()` on resume |
| `objectives` | array | |

**StoryObjective**

| Field | Type | Default | Notes |
|---|---|---|---|
| `id` | string | — | Unique **within the chapter**. Used in saves |
| `text` | string | — | HUD line. Keep it short |
| `target_id` | string | — | The string passed to `report_progress()` |
| `required_amount` | int | 1 | >1 gives a counter, e.g. `(2/3)` |
| `required` | bool | true | `false` = optional, tracked but never gates the Beat |

`have` (current count) is a **plain variable, not `@export`** — deliberately. Exported
values are written back into the `.tres` when you save in the editor, which would
bake a player's progress into the content file. Runtime progress lives only in
`user://progress.cfg`.

### Two rules that matter

1. **`target_id` must be unique across the whole chapter.** `report_progress()` stops at
   the first match — two objectives sharing a target means the second never fires.
2. **Never rename an `id` after release.** Saves are keyed by id; a rename silently
   resets that objective for everyone.

---

## 3. Reporting progress from dialogue
Unchanged. Keep writing this in `.dialogue` files:

```
~ pak_daud
Pak Daud: ...
$> MissionManager.report_progress("hassan_talk")
=> END
```

That is the whole integration. A `target_id` that matches nothing is ignored silently,
so a dialogue can be replayed safely.

For counters:

```
$> MissionManager.report_progress("herb", 2)
```

Which pairs with an objective whose `target_id` is `herb` and `required_amount` is `3`.

The HUD then reads **Kumpul herba (2/3)**.

---

## 4. Resume markers in the chapter scene

Every resume point is a `Marker2D` under the scene's `Markers` node, referenced by
**name only**:

```
Chapter 1 Scene
└─ Markers            Node2D
   ├─ Start_pos       Marker2D   (-2318, -1097)     beat_1_forest
   ├─ Perigi_pos      Marker2D   (-784, -1562)      beat_2_perigi
   ├─ MC_pos          Marker2D   (-461, 1954)       beat_3_melaka
   └─ Nilam_pos       Marker2D   (-387, 1954)       (not a resume point)
```

`_move_to_marker()` resolves it as `Markers/<name>`, so **`resume_marker` stays a plain
name** — never write `Markers/Start_pos` in the Inspector.

The save stores the **name**, never the coordinates. Editing the map moves the marker,
so a returning player can never resume inside a wall.

---

## 5. Flags — remembering what already happened

Named booleans that outlive the scene and are saved:

```gdscript
MissionManager.set_flag("intro_seen")
MissionManager.has_flag("intro_seen")      # true
MissionManager.clear_flag("intro_seen")
```

Used automatically by:

| Consumer | Flag |
|---|---|
| `chapter_1_scene.gd` | `intro_seen` — skips the opening dialogue on later visits |
| `chapter_1_scene.gd` | `in_melaka` — keeps the map on the Melaka half |
| `interactable_area.gd` | `seen:<node path>` — `interact_once` is now durable |

Override the auto key on a trigger if you rename nodes often:

```
InteractableArea
├─ interact_once = true
└─ once_flag = "pak_daud_done"
```

---

## 6. API reference

Reading state — safe to call any time:

| Call | Returns |
|---|---|
| `MissionManager.get_current_chapter()` | chapter or `null` when finished |
| `MissionManager.get_current_beat()` | beat or `null` |
| `MissionManager.get_current()` | next unsatisfied objective or `null` |
| `MissionManager.get_objective_text()` | HUD line, with counter if needed |
| `MissionManager.get_chapter_title()` | `"Chapter 1: Warisan Negara Bangsa"` |
| `MissionManager.get_beat_title()` | current beat title |
| `MissionManager.get_resume_marker()` | marker name for the chapter scene |
| `MissionManager.get_resume_env()` | `""` or `"melaka"` |
| `MissionManager.is_finished()` | true when every chapter is complete |
| `MissionManager.get_chapter_progress(id)` | `{done, total, percent, complete, started}` |

Writing state:

| Call | Effect |
|---|---|
| `report_progress(target_id, amount=1)` | record progress; saves |
| `set_flag(name, value=true)` | set a flag; saves |
| `clear_flag(name)` | remove a flag; saves |
| `save_progress()` | force a save now |
| `load_progress()` | reload from disk; returns bool |
| `reset_progress()` / `reset()` | wipe progress **and delete the save file** |
| `get_save_data()` / `load_save_data(d)` | the serialisable form, for a future Firestore mirror |

Signals:

| Signal | Fires when |
|---|---|
| `mission_updated(obj, have)` | progress changed — `game_ui.gd` listens |
| `beat_started(beat)` | the current beat changed |
| `beat_completed(beat)` | a beat just finished (once only) |
| `objective_completed(obj)` | one objective finished |
| `chapter_completed(chapter)` | a chapter just finished (once only) |
| `all_missions_completed` | everything finished |
| `flags_changed` | a flag was set or cleared |
| `progress_changed` | anything worth persisting changed |

`mission_updated` and `all_missions_completed` are kept from the old system, so
`game_ui.gd` and any existing listener did not have to change.

---

## 7. Where it saves

`user://progress.cfg`:

```ini
[progress]
chapter_id = "chapter_2"
beat_id    = "beat_1_market"
objectives = {"found_forest": 1, "well": 1, "hassan_talk": 1}
flags      = {"intro_seen": true, "in_melaka": true}
updated_at = 1762594521
```

- Written automatically after every change (coalesced to one write per frame).
- Also written when Android pauses or closes the app.
- **Ids, not indices** — reordering beats in the Inspector cannot mis-place a save.
- A save naming content that no longer exists is ignored, not an error.

**Not yet mirrored to Firestore.** That needs rules for a `progress/{uid}` collection;
until then the game works fully offline and the website simply has nothing to show.

---

## 8. What changed vs the old system

| Before | Now |
|---|---|
| `chapters` array hardcoded with `preload()` | loaded from `res://data/story.tres` |
| 3 × `Mission.tres` files | objectives are `StoryObjective` sub-resources |
| `report_progress` only matched the **current** mission | matches **any** objective in the chapter |
| Out-of-order progress silently dropped → possible softlock | recorded |
| `interact_once` remembered in a var, lost on scene exit | persisted flag |
| `get_save_data()` returned 3 indices, never called | returns ids + flags, called automatically |
| Chapter card `%Progress` never written | shows `Scene 2 / 3 · 66%`, auto-unlocks when started |
| `opening()` replayed on every launch | skipped once `intro_seen` is set |
| `Mission`/`Chapter` `.tres` + `chapter.gd`/`mission.gd` | **legacy** — still on disk and loadable, no longer used |

`singleton/Mission/mission.gd` and `chapter.gd` are kept so the old `.tres` files still
load; nothing reads them. `interactable_area.gd` no longer exports `Mission`, so the
`mission = ExtResource(...)` values left in the scene are ignored by Godot.

---

## 9. Adding a second chapter — checklist

1. Add a `Marker2D` per resume point under the new chapter scene's `Markers` node.
2. Create `data/chapter_2.tres` (`StoryChapter`): set `id`, `title`, `scene_path`.
3. Add it to `data/story.tres` → `Chapters` → *Add Element*.
4. Create the beats as `data/beats/beat_*.tres` and add them to that chapter's `Beats`.
5. On the chapter select card: set `chapter_id = "chapter_2"`, assign the scene and image.
6. Write the dialogue, calling `report_progress()` with your `target_id`s.
7. Test: play to the middle, force-quit, relaunch, confirm you resume at the right marker.

No GDScript edit and no `MissionManager` change. (Re-export the APK, though — see §9a.)

---

## 9a. Why Resources instead of JSON

Both work, and **neither avoids a re-export**: everything under `res://` is packed into
the APK, so changing `story.tres` needs a rebuild exactly as much as changing a `.json`
would. Deployment is a tie.

Resources win on authoring, which is where the time actually goes:

| | JSON | Resources (`.tres`) |
|---|---|---|
| Editing | hand-typed text, commas and braces | Inspector fields with the right types |
| Mistake | a stray comma silently loads nothing | a wrong value is rejected on load |
| Typed fields | no — everything is a string, converted by code | yes — `required_amount` is an `int` spinbox |
| Duplicate a beat | copy-paste and re-edit | *Duplicate* in the Inspector |
| Diff in git | readable | readable enough |

The one real JSON advantage — bulk generation from a spreadsheet — does not apply here;
the story is hand-written.

**Class map:** `StoryBook` (root) → `StoryChapter` → `StoryBeat` → `StoryObjective`, all
in `Script/story/`. `StoryBook` is `@export chapters`, chapters are `@export beats`,
beats are `@export objectives: Array[StoryObjective]`. Nothing reads JSON any more, and
`story_loader.gd` has been deleted.

---

## 10. Verification

These checks are **kept**, not thrown away. `Tests/` holds 323 regression assertions across
six suites (story tree and dialogue wiring, saving and restart, the save document and the
cloud merge, the chapter scene, the two UI screens, the drag-and-drop minigame). Run them
with:

```powershell
godot --headless --path "<project>" "res://Tests/test_runner.tscn"
```

Exit code 0 = pass. See Tests/README.md. Your own save is backed up and restored around the run.

- `story.tres` casts to `StoryBook`; 1 chapter, 8 beats, ids/titles/markers correct
- the beat `target_id`s match what the `.dialogue` files actually call
- typed arrays survived serialisation (`objectives[0] is StoryObjective`)
- `have` is **not** an exported property, so it cannot leak into the `.tres`
- starts on `beat_1_forest`, HUD shows the first objective
- **out-of-order**: reporting a later objective records it and still stays on beat 1
- 1 of 12 objectives → 8%; completing beat 1 advances to beat 2
- chapter completion + `is_finished()` work
- save → wipe memory → reload restores the finished state
- `reset_progress()` clears progress
- with everything complete, `get_resume_marker()` still returns the last marker
- the save document has `schema` 3 and a per-chapter stats block, and a `schema` 2 file is
  discarded
- `ProgressSync.merge()` takes the max per objective / percent / playtime, the earliest
  timestamp, and OR-s the flags — and merging a document with itself changes nothing

Re-run any time with:

```powershell
godot --headless --path <project> "res://Game/Chapter_Scene/Chapter 1/chapter_1_scene.tscn" --quit-after 5
```

If a resource fails to load, `MissionManager.load_story()` prints a
`MissionManager: … is missing` / `… is not a StoryBook` error instead of crashing.

---

## 11. Aiming the waypoint at an area instead of an NPC

`waypoint.set_target(new_target : Node2D = null)` accepts **any** `Node2D` — and an
`InteractableArea` is an `Area2D`, which *is* a `Node2D`. So there is nothing to change
in the waypoint itself; you only have to hand it a different node.

```
$> waypoint.set_target(Chapter1Scene.get_node("Prologue item/InteractableArea"))
$> waypoint.set_target()          # no argument = hide it
```

`Chapter1Scene` is an existing dialogue alias pointing at the chapter root, so that line
works today with no scene editing. `get_node()` returns a plain `Node` to the parser, but
the object really is an `Area2D`, so the `Node2D` parameter accepts it.

### The nicer way — give the area an alias

Untyped `get_node("...")` paths break silently if you rename or reparent a node. A
`DialogueStateContext` child turns it into a name the dialogue (and the scene tree) can
check:

1. Select the `InteractableArea` node in `chapter_1_scene.tscn`.
2. *Add Child Node* → `DialogueStateContext` (same script the NPCs use).
3. Set `alias = "PerigiArea"` and `target = NodePath("..")` — `..` is the area itself,
   exactly how `NilamNPC`'s context works on the `NPC` node.
4. In the dialogue:

```
$> waypoint.set_target(PerigiArea)
```

Now renaming the area is caught by the editor instead of silently aiming at nothing.

**Chapter 1 already has these.** Its triggers are aliased, so dialogue just uses the name:

| Alias | Node |
|---|---|
| `NilamArea` | `Triggers/Area_NilamAppear` |
| `PerigiArea` | `Triggers/Area_Perigi` |
| `PakDaudArea` | Pak Daud's own trigger (child of the NPC) |

```
$> waypoint.set_target(NilamArea)
$> waypoint.set_target(PakDaudArea)
$> waypoint.set_target()          # hide
```

Do **not** use `get_node("...")` in a `$>` line. Dialogue Manager has its own expression
resolver, and an aliased name is the form it is built for.

### Things that will bite you

- **A child area renders in the same place as its parent NPC.** `Pak_Daud`'s area is a
  child of `Map2/NPC_PakDaud`, so pointing at the area and pointing at the NPC put the
  arrow in the identical spot. Pointing at an *area* only looks different when the area
  is offset from the NPC — e.g. the well trigger, `Prologue item/InteractableArea` at
  `(-784, -1562)`, which is nowhere near Nilam.
- **The goal follows the target every frame** (`_process` re-reads
  `target.global_position`), so an area that moves drags the arrow with it. No cleanup
  needed when the node is freed — but do call `set_target()` when the objective is done,
  or the arrow keeps pointing at something that no longer matters.
- **Any `Node2D` works**, including a `Marker2D`: `waypoint.set_target(Chapter1Scene.get_node("Markers/MC_pos"))`.
  A non-`Node2D` (`Node`, `Control`) fails the parameter's type check.

---

## 12. The chapter scene layout

`Game/Chapter_Scene/Chapter 1/chapter_1_scene.tscn` — one shape for every chapter:

```
Chapter 1 Scene        Node2D, y_sort_enabled
├─ Bg                  ColorRect (world-space black backdrop)
├─ World               Node2D, y_sorted
│  ├─ Prologue Map     map instance
│  ├─ Chapter 1 Map    map instance
│  └─ Collision        TileMapLayer, invisible, only for walls
├─ Entities            Node2D, y_sorted
│  ├─ Player           + Waypoint child
│  ├─ NPC_Nilam        + DialogueStateContext (alias "NilamNPC")
│  ├─ NPC_PakDaud      + DialogueStateContext (alias "Pak_Daud")
│  │  └─ InteractableArea  (his trigger follows him)
│  └─ NPC_Sultan
├─ Triggers            Node2D
│  ├─ Area_NilamAppear WALK_IN
│  └─ Area_Perigi      PRESS_INTERACT, "Examine"
├─ Markers             Node2D   Start_pos · Perigi_pos · MC_pos · Nilam_pos
├─ Camera
├─ DialogueStateContext  alias "Chapter1Scene"
└─ Game UI             CanvasLayer
```

**Why `Player` lives inside `Entities`.** `y_sort_enabled` sorts a node's *direct
children* by their own `position.y`. A wrapper becomes a single sort point at its own Y, so
NPCs in their own container would always draw in front of the player in the forest (all
negative Y) and behind him in Melaka (all positive Y). Player and NPCs must be siblings
under one sorted parent to interleave correctly.

**Trigger names are also flag keys.** `once_key()` falls back to the node path, so renaming
an area would orphan its "already seen" flag. Every trigger therefore sets `once_flag`
explicitly in the Inspector.

---

## 13. Two ways to start a dialogue

`InteractableArea` (`Game/Component/Interactable Area/`) is the single trigger component:

| `activation` | Fires when | Use for |
|---|---|---|
| `WALK_IN` | the player steps into the shape | appearance cutscenes, ambushes, scripted beats |
| `PRESS_INTERACT` | the player presses interact while inside | talking to people, examining objects |

`PRESS_INTERACT` shows a button in the Game UI labelled with `interact_name` ("Talk",
"Examine"). Space or E does the same on desktop. Nothing appears if the trigger is already
used up.

**Other fields**

| Field | Meaning |
|---|---|
| `interact_name` | prompt label; ignored by `WALK_IN` |
| `interact_once` | remember that this conversation happened |
| `once_flag` | explicit flag key; empty = derived from the node path |
| `npc` | whose position the camera frames between player and NPC during the dialogue |

**Arming.** A trigger ignores its first `body_entered` for two physics frames. Without that,
a resume marker sitting inside a trigger (`Perigi_pos` is exactly on `Area_Perigi`) would
fire the dialogue the instant the scene loads.

**Order of operations in `play()`:** start the balloon → wait for `dialogue_ended` → set
`interacted` → write the flag. The flag is written last on purpose: a dialogue cut short by
a crash or a dropped connection does not burn the trigger.

---

## 14. NPC sprite exports

Art sizes are not uniform (`1aiman` 123x112, `1nilam` 94x107, `1pak daud` 93x129), so one
baked scale/offset cannot foot-align all of them. The NPC node derives everything from the
texture instead.

| Field | Default | Meaning |
|---|---|---|
| `sprite_texture` | `1aiman.png` | Art for this NPC. Assigning it re-fits immediately and previews in the editor. |
| `sprite_target_height` | `78` | Drawn height in pixels. `scale = target_height / texture.height`; `offset.y = -texture.height / 2` lands the feet on the node origin. |
| `sprite_flip_h` | `false` | For art authored facing right. |
| `npc_name` | `"NPC"` | Used in warnings. |

`Fit Sprite` is a tool button in the Inspector for re-fitting by hand.

---

## 15. The floating interact arrow

A `PRESS_INTERACT` trigger spawns a small bobbing arrow above itself while the player is
standing inside it — `Game/Component/Interactable Area/interact_prompt.tscn`. The hand
button in the Game UI still appears at the same time; the arrow is what tells the player
*where* the thing is.

| Field on the trigger | Default | Meaning |
|---|---|---|
| `prompt_offset` | `(0, -78)` | Where the arrow sits relative to the trigger. Negative Y = above. Lower it for short objects, raise it for tall ones. |
| `show_prompt` | `true` | Untick to rely on the Game UI button alone. |

The arrow hides itself when the dialogue starts, when the player leaves, and once the
trigger has been used up (`interact_once` + flag). `WALK_IN` triggers never show one.

Edit `interact_prompt.tscn` for the look: `bob_height`, `bob_speed`, `pop_in`, and the
`Arrow` Sprite2D's texture/scale/rotation.

---

## 16. Replaying a chapter

**Entering a chapter that is already finished starts it over.** The chapter scene calls
`MissionManager.begin_chapter(chapter_id)` on load, which — only when that chapter is
complete — calls `restart_chapter()`:

1. every objective in the chapter goes back to 0
2. every flag listed in the chapter's `reset_flags` is deleted
3. completion announcements are rebuilt, so the beat/chapter signals can fire again

Because the objectives are zeroed, the current beat becomes Beat 1, so
`get_resume_marker()` returns the first beat's marker and the intro dialogue plays again.
Nothing has to be special-cased in the chapter script.

**Why `reset_flags` matters.** Triggers remember "already seen" as a saved flag. Without
clearing those, a replay would walk through a silent chapter. List every flag the chapter
touches — `once_flag`s on its triggers plus anything set by `MissionManager.set_flag()`
in its dialogue. `chapter_1` uses:

```
intro_seen, in_melaka, area_nilam_appear, area_perigi, pak_daud_done
```

**Manual replay.** For a "Replay chapter" button, call
`MissionManager.restart_chapter("chapter_1")` then change scene. `begin_chapter()` is the
automatic version and returns `true` only when it actually reset something, so it is safe
to call on every entry.

Other chapters are never touched.

---

---

## 17. Night mode (forest only)

`Prologue Map` owns the night look. It carries a **`CanvasModulate`**, so the whole
forest — map art, NPCs **and** the player — is tinted, not just the map's own sprites.

```gdscript
prologue_map.set_night(true)    # forest at night
prologue_map.set_night(false)   # daytime
```

`change_enviroment()` still exists as a toggle for the editor tool button, but prefer
`set_night()` — it is a *set*, not a flip.

**Who calls it.** `chapter_1_scene.gd` decides once, at the top of `_resume_or_open()`:

```gdscript
var in_melaka := env == "melaka" or MissionManager.has_flag(FLAG_IN_MELAKA)
prologue_map.set_night(not in_melaka)
```

Deriving it from the resume state is what makes saving safe: whatever order things ran in,
a loaded game gets the lighting that matches where the player is.

**Why it used to break.** It was a toggle. `opening()` flipped it once (night), then
`transport_to_melaka()` flipped it again (day) — but resuming straight into Melaka only ran
the second flip, leaving permanent night over everything.

> A CanvasModulate tints the entire canvas. That is fine here because the Melaka half sits
> 3000+ px away and is never on screen while night is on. If two halves ever become visible
> at once, tint `World/Prologue Map`, `Entities` and `Triggers` by `modulate` instead.

---

## 18. Saving: version, prompt, and starting over

**Save file:** `user://progress.cfg`, one section, now carrying `schema = 3`.

**Version check.** `load_progress()` compares the stored schema to `SAVE_VERSION`. A save
from a different story layout is **deleted** rather than reinterpreted — mismatched
objective ids are what "corrupt save" actually means. **Bump `SAVE_VERSION` whenever you add,
remove or rename objectives, beats or flags.**

**The prompt.** Before a chapter loads, `chapter_card.gd` checks
`MissionManager.has_save_for(chapter_id)`. If there is progress, it opens
`Scene/Chapter Start/chapter_start_prompt.tscn`:

| Situation | Buttons |
|---|---|
| Chapter in progress | **Continue** · Start over · (tap outside = cancel) |
| Chapter finished | Start over · (tap outside = cancel) — nothing to continue |

"Start over" calls `MissionManager.restart_chapter(id)` and then enters; "Continue" enters
without touching anything.

**API**

| Call | Meaning |
|---|---|
| `has_save_for(chapter_id)` | true if that chapter has any progress on disk |
| `restart_chapter(chapter_id)` | zero that chapter's objectives + clear its `reset_flags` |
| `wipe_save_file()` | delete `user://progress.cfg` |
| `reset_progress()` | delete the file *and* zero everything in memory |

**Trap:** `once_flag` names live in `StoryChapter.reset_flags`. Forget one and a replay walks
through a chapter where nobody will talk to you.

---

## 19. The chapter end screen

`Game/end_UI/chapter_end.tscn` + `chapter_end.gd`. Reached from the last line of
`melaka 1.dialogue`:

```
$> MissionManager.report_progress("nilam2_talk")
$> waypoint.set_target()
$> Chapter1Scene.chapter_end()
```

`chapter_end()` fades out and loads `Global.CHAPTER_END`. The screen itself is data-driven —
it lists the beats that are complete and shows `n / total scenes · percent`, so the same
scene works for every chapter with no edits.

| Node | Purpose |
|---|---|
| `%Heading` | "Chapter 1 complete!" — set the text in the Inspector per chapter if you want |
| `%Summary` | one line per completed beat |
| `%Stats` | `5 / 8 scenes · 62%` |
| `%ChapterSelectButton` / `%MainMenuButton` | wired in `chapter_end.gd` |
| `%ProgressButton` | opens the dashboard's story-progress page in the browser |

The same button sits on the chapter-select screen (`chapter_select.tscn` → `ProgressButton`),
so a player can check their progress without finishing a chapter first.

---

## 20. The save document

One dictionary, used for **both** the local file and Firestore. Written by
`MissionManager.get_save_data()`:

```gdscript
{
  "schema": 3,
  "updated_at": 1766400000,          # unix seconds
  "flags": { "intro_seen": true, ... },
  "chapters": {
    "chapter_1": {
      "objectives": { "found_forest": 1, "well": 2 },   # only non-zero ones
      "best_percent": 62,          # monotonic — replaying never lowers it
      "started_at": 1766400000,    # 0 = never
      "last_played_at": 1766500000,
      "completed_at": 1766600000,  # 0 = not finished
      "play_seconds": 5400
    }
  }
}
```

Ids, never indices: adding chapter 2 cannot disturb chapter 1's save, and reordering beats
changes nothing. **Renaming an objective id orphans its saved progress** — the same rule as
`SAVE_VERSION`.

`MissionManager.get_report_data()` is the version that goes to Firestore. It has the same
four top-level keys plus titles and totals per chapter, because the website has no
`story.tres` to read them from:

| Field | Purpose |
|---|---|
| `title`, `beats_total`, `objectives_total` | display only |
| `percent`, `beats_done`, `objectives_done`, `current_beat`, `current_beat_title` | display only |
| `best_percent`, `started_at`, `last_played_at`, `completed_at`, `play_seconds` | mergeable |
| `objectives` | mergeable |
| `total_percent` (top level) | display only |

Anything display-only is **recomputed** from `story.tres` after a load, so it can never go
stale in a way that matters.

---

## 21. Cloud sync

`singleton/ProgressSync/progress_sync.gd`, registered as the autoload `ProgressSync`.

| Piece | What it does |
|---|---|
| `FirebaseManager.push_progress(data)` | upserts `progress/{uid}` |
| `FirebaseManager.pull_progress()` | reads `progress/{uid}` |
| `ProgressSync.push_now()` | pushes the current save |
| `ProgressSync.sync_on_login()` | pull → `merge()` → `load_save_data()` → push |

**When it runs**

* `FirebaseManager.Log_in_success` → `sync_on_login()` (the pull-and-merge).
* `MissionManager.progress_changed` → marks dirty; a write happens **5 s later**
  (`PUSH_DEBOUNCE`), so a whole conversation is one document write.

**One device, several accounts.** `user://progress.cfg` belongs to the *device*, not to the
account, so the save carries an `owner` key next to `schema`. On sign-in,
`ProgressSync.account_action()` decides:

| Save owner | Cloud copy | Result |
|---|---|---|
| the account signing in | any | merge (normal multi-device case) |
| nobody yet (played offline) | none | adopt the local progress into the account |
| nobody yet (played offline) | exists | **discard** the local file — the cloud copy wins |
| a different account | any | **discard** the local file, start the new account clean |

Discarding means: file deleted, objectives/flags/stats cleared, owner stamped. Without this,
the second student to sign in on a shared phone would inherit the first one's chapter *and*
have it pushed into their own cloud document.

**Conflict rule: merge by max.** Not "newest device wins". Every mergeable field is
monotonic in the direction that protects the player:

| Field | Merge |
|---|---|
| per-objective count | max |
| `best_percent` | max |
| `last_played_at` | max |
| `play_seconds` | **max, not sum** (summing double-counts every re-sync) |
| `started_at`, `completed_at` | earliest non-zero |
| flags | OR |

This needs no trustworthy clock, which matters on a phone.

**Godot-side rules for `progress/{uid}`** (`Website/.../firestore.rules`): read for the
student, an admin, or a teacher listed in `users/{uid}.TeacherID`; write only by the student
and only in the shape above; delete admin-only.

**Offline:** everything above is best-effort. `push_progress` returns `false` when there is
no uid or no network, and nothing in the story system waits for it — the local save is
always the one the game plays from.

---

## 22. Where the player can see progress online

`#/progress` on the dashboard renders the same numbers the game has:

| URL | Who |
|---|---|
| `#/progress` | the signed-in student's own progress |
| `#/progress?uid=<student>` | a teacher on that student's roster, or an admin |
| `#/progress?chapter=<id>` | highlights one chapter (what the game's button opens) |

The printable student report (`#/report/student?uid=…`) gained a **Story progress** table:
percent, scenes, current scene, playtime, last played, completed. Objectives are left out on
purpose — a parent reading a PDF does not want 12 internal ids.

---

## 23. Publishing an update without a deploy

The game checks two sources at launch, in order:

1. **`appConfig/version` in Firestore** — editable from the dashboard (Admin → *App update*).
2. `version.json` on the hosting site — the old static file, kept as the fallback.

So forcing an update, or putting the game into maintenance, is now a form and a confirm
dialog rather than editing a file and running `firebase deploy`.

| Field | Meaning |
|---|---|
| `min_version` | a build older than this is asked to update |
| `latest_version` | the version the prompt points at |
| `force_update` | on → the build must reach `latest_version`, not just `min_version` |
| `maintenance` | on → every build that checks in is blocked |
| `maintenance_message` | the line shown while blocked |
| `changelog` / `download_url` | what the prompt shows and where it links |

The read is a plain HTTPS GET against the Firestore REST API with the public web key — no
sign-in, because the check happens before login. The rules allow `get` on that one document
and nothing else, and every failure falls back to `version.json`, then to "let them play".
`VersionChecker.source` says which one answered.

**Note:** builds exported before this change still read only `version.json`. Ship the file
once for them, or make them the minimum version.


