# Chronicles of Malaya

An educational 2D narrative-adventure quiz game about the history of Malaya, built with **Godot 4** and **Firebase**.

Players explore chapters, talk to NPCs, complete story objectives and answer history quizzes. Accounts, quizzes and results live in Firebase and are shared with the companion web dashboard: quizzes created on the dashboard appear in the game, and game progress syncs back to the dashboard (`progress/{uid}`).

**Companion dashboard repository:** https://github.com/Izzul-Haziq/chronicles-of-malaya-dashboard

**Live dashboard:** https://chronicles-of-malaya.web.app/

## Features

- **Story chapters** - Prologue and Chapter 1, driven by a Beat -> Objective story system (`data/story.tres`, 8 beats from the forest to the Istana and back)
- **Dialogue and NPCs** - branching dialogue with the Dialogue Manager addon; NPCs and interactables with press-to-interact or walk-in triggers
- **Quiz system** - quiz menu, quiz play UI, quiz editor/manager, attempt history, score-ring result screen and result reports
- **Accounts** - Firebase Auth sign-up / sign-in / logout, account gate, teacher block
- **Cloud sync** - progress and results are written to Cloud Firestore, with an offline local save (`user://progress.cfg`) that merges with the cloud copy
- **Localised in Bahasa Melayu** - UI, dialogue and quiz content are in Malay
- **Audio** - music manager, sound manager, chapter audio
- **Version check** - `VersionChecker` reads `appConfig/version` in Firestore and falls back to `version.json` on the hosting site, for force-update and maintenance notices
- **Headless test suites** - regression tests for story, save, progress sync, chapter scenes, quiz report, account routing and drag-drop

## Tech stack

| Layer | Choice |
| :--- | :--- |
| Engine | Godot 4.7 (GL Compatibility), GDScript |
| Backend | Firebase Authentication + Cloud Firestore via the [godot-firebase](addons/godot-firebase) addon |
| Dialogue | [Dialogue Manager](addons/dialogue_manager) addon |
| Targets | Android (`export_presets.cfg`, package `com.swe121.chronicalofmalaya`) and Windows Desktop |

## Repository layout

```
Game/        chapters, NPCs, player, dialogue, UI
Quiz/        quiz menu, quiz UI, editor, manager, result screen
Scene/       auth menu, account gate, main menu, settings, splash
Script/      story resources (chapter / beat / objective), grading, Firestore codec
singleton/   FirebaseManager, ProgressSync, MissionManager, audio managers, ...
data/        story.tres, chapter_1.tres, beats/*.tres
Tests/       headless regression suites (see Tests/README.md)
Docs/        story system guide, class/results list, report notes
src/         art, audio, fonts, theme
addons/      godot-firebase, dialogue_manager, custom_tabs
android/     ignored - local Android build template
```

## Getting started

1. Install Godot 4.7.x.
2. Clone this repo and import `project.godot` in Godot.
3. Firebase: the addon reads its config from `addons/godot-firebase/.env`. It is already filled with this project's public web config - swap it for your own Firebase project if you want to run against your own data.
4. Press **F5** to run.

### Running the tests

```powershell
godot --headless --path "<project folder>" "res://Tests/test_runner.tscn"
```

Exit code `0` means every suite passed. See `Tests/README.md` for what is covered.

## Credits

- [godot-firebase](addons/godot-firebase) addon by GodotNutsOrg - MIT (see `addons/godot-firebase/LICENSE`)
- [Dialogue Manager](addons/dialogue_manager) addon by Nathan Hoad - MIT (see `addons/dialogue_manager/LICENSE`)
- Third-party art, music and fonts - see the terms/license files in their folders (e.g. `src/Pixel Crawler - Free Pack/Terms.txt`)
- Built as part of a Software Engineering (SET) final project.