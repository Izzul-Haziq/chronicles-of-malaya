# Tests

Headless regression suites. **No addon required** — plain Godot scenes run from the
command line, so nothing here can break when Godot's plugin API shifts.

## Run them

```powershell
godot --headless --path "<project folder>" "res://Tests/test_runner.tscn"
```

Exit code is `0` when everything passes, `1` when something failed, so it can be wired into
CI later. Print the whole thing to a file if your terminal eats the output:

```powershell
godot --headless --path "<project>" "res://Tests/test_runner.tscn" 2>&1 | Tee-Object test.log
```

**Your save is safe.** The runner copies `user://progress.cfg` aside before it starts,
wipes it (the suites need a clean slate), and copies it back at the end. You will see
`(your save was backed up and will be restored)` and `(your save was restored)`.

## What is covered

| Suite | Protects |
|---|---|
| `test_story_dialogue.gd` | 8 beats and their titles, every beat's marker exists in the scene, every `report_progress()` target has a matching objective, every `set_target()` alias resolves, no duplicate dialogue alias |
| `test_save_progress.gd` | the `SAVE_VERSION` gate discards old saves, `has_save_for()`, `restart_chapter()` clears the chapter's objectives and its `reset_flags` but nothing else, `begin_chapter()` leaves a live chapter alone |
| `test_progress_sync.gd` | the save document (`schema` 3, per-chapter stats, report payload shape), that a `schema` 2 file is discarded, that a replay keeps `best_percent`, `ProgressSync.merge()` (max per objective / percent / playtime, earliest timestamps, OR-ed flags, idempotent), and the account-ownership rule — a second account on the same device starts clean instead of inheriting the first one's chapter |
| `test_chapter_scene.gd` | scene layout, NPC sprite auto-fit, trigger modes, the floating arrow (only on NPCs, parented to them, follows them), night state and its idempotence |
| `test_ui_screens.gd` | the start prompt (Continue offered/hidden correctly), the end screen labels, recap, stats and buttons, and that its panel fits a 640×360 screen |
| `test_drag_drop.gd` | the minigame's zones and chips sit at the same canvas positions at every aspect ratio, and no chip overlaps another |

343 checks in total, about one second.

## When to run them

- **After any `--import` that printed an error.** A script that fails to compile can make
  Godot drop unknown exported properties from `.tscn` files when it re-saves them. That has
  silently erased `activation = 1` on a trigger twice.
- After editing a `.dialogue` file (the story suite catches id typos).
- After adding or renaming a beat, objective or flag — and remember to bump
  `MissionManager.SAVE_VERSION` when you do.

## Adding a suite

1. Create `Tests/suites/test_mything.gd` with `extends GameTestCase`.
2. Override `func run() -> void:` and use `check()`, `eq()`, `approx()`, `read_file()`.
   `run()` may `await` — the runner awaits it.
3. Add `preload("res://Tests/suites/test_mything.gd")` to `SUITES` in `test_runner.gd`.

A suite is a `Node`, added to the tree before `run()` is called, so `get_tree()` and
`add_child()` both work.

## Three gotchas found while building this

- **The Firestore emulator needs Java 21 or newer.** `firebase-tools` 15.x refuses to start it
  on Java 17, and the machine's default `JAVA_HOME` may still point at 17. Point it at a 21
  JDK for the run only:

  ```powershell
  $env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-21.0.4.7-hotspot"
  $env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
  cd "<website folder>"
  firebase emulators:exec --project demo-com-rules --only firestore "node tests/rules.test.mjs"
  ```
- **A stray Godot process silently swallows later runs.** If a run hangs and you stop the
  shell, the Godot child can survive and hold the project; the next run then exits
  immediately with no output. Check `Get-Process *Godot*` and kill it.
- **PowerShell treats Godot's stderr lines as errors.** A `WARNING:` or `ERROR:` on stderr
  can truncate a piped capture. Redirect to a file, or ignore `NativeCommandError`.
