# Section 4 — Process plan, testing methodology, contingency plan

Bullet points and tables only: enough to write the section yourself, no prose padding.
Every number here was measured on this project, today.

---

## 4.1 Project development approach

*(If your template's 4.1 has a different title — "Methodology", "Project Design", "Requirement
Analysis" — rename this heading; the content is the development approach and can move.)*

- **Model:** Iterative and Incremental (Agile), six build iterations plus a final quality
  iteration. The full iteration table is in `01-DIAGRAMS.md` §1 — reuse it here if your
  report allows tables.
- **Why iterative:** the story data format was replaced mid-project (JSON → Godot
  Resources). A Waterfall plan cannot absorb that; the iterative model treats it as a
  planned risk response (see the contingency plan, R-04).
- **Requirement source:** KSSM Form 4 Sejarah (Bab 1 Warisan Negara Bangsa), the
  teacher-workflow needs that the school currently handles on paper, and the FYP brief.
- **Deliverables per iteration:** running build → automated checks → list of what the
  iteration did *not* do. The list is what drives the next iteration.
- **Review loop:** play the build on a phone, measure it (screen size 640×360 base, aspect
  ratios 16:9 / 3:2 / 9:16), then assert the measured values in the test suite so they
  cannot drift.

---

## 4.2 Process plan — the tasks actually performed

### 4.2.1 Requirements and analysis

- Interviewed the learning context: one teacher, ~30 students, Android phones, intermittent
  data, school Wi-Fi, no budget for paid services.
- Turned those constraints into **non-functional requirements**: offline-first save, ≤ 1 MB
  of Firestore reads per student per session, no server cost (Spark plan), runs on a
  640×360 phone viewport.
- Produced the actor list and 21 use cases (`01-DIAGRAMS.md` §2).

### 4.2.2 Environment configuration

| Item | Configuration |
|---|---|
| Engine | Godot 4.7.2 stable, GL Compatibility renderer, base viewport 640×360, stretch `canvas_items`, aspect `expand` |
| Addons | `godot-firebase` (Auth + Firestore), `dialogue_manager` |
| Android export | Preset "Android"; custom-tabs plugin for opening web links in-app |
| Firebase project | `chronicles-of-malaya`, **Spark** plan, Firestore (default region), Hosting, Email/Password Auth |
| Hosting | `chronicles-of-malaya.web.app`, rewrites to `/index.html`, no-cache headers on `*.js/*.css/*.html` |
| Security rules | `firestore.rules` as the single source of truth, deployed per change |
| Local tooling | PowerShell scripts, `firebase-tools` 15.34.2, JDK 21 (emulator requirement), Node LTS, Playwright |

### 4.2.3 Programming

| Layer | What was built | Size |
|---|---|---|
| Game | GDScript: auth/profile, quiz player, story engine, NPC + interaction, chapter flow, chapter-end screen, drag-and-drop minigame, cloud sync | 81 `.gd` files / 8,777 LOC, 59 scenes |
| Dashboard | Vanilla ES modules, no build step: router, 13 views, Firestore data layer, print layout | 26 `.js` files / 7,845 LOC, 2,377 lines CSS |
| Backend | Firestore collections + security rules (no Cloud Functions, Spark plan) | 368 rule lines |
| Content | Story as Godot Resources (1 chapter, 8 beats, 12 objectives), 2 dialogue files (323 lines), 17 interactive areas | — |

### 4.2.4 Experiments (each one changed a design decision)

| Experiment | Question | Result |
|---|---|---|
| E1 | Store story content as JSON or Godot Resources? | Resources won: authored in the Inspector, typed, no hand-edited JSON, and `res://` is packed into the APK either way, so JSON had no deployment advantage. JSON build deleted. |
| E2 | Where should "seen this conversation" live? | In-memory var was a softlock: the trigger burned its `interact_once` even when the dialogue's `report_progress` never ran. Moved to a persisted flag, written **after** `dialogue_ended`. |
| E3 | Resume by coordinates or by marker name? | Marker **name** — editing the map moves the marker, so a returning player cannot spawn inside a wall. |
| E4 | Cloud conflict rule: newest write wins, or merge? | Merge by max on every field. A phone clock is not trustworthy and a stale device could roll progress back. |
| E5 | Full `PATCH` of the user document vs a separate progress document? | Separate `progress/{uid}`: the existing user-data path was cache-first + full-document PATCH and would silently revert progress. |
| E6 | Accounting for `play_seconds` across devices: sum or max? | Max — summing double-counts on every re-sync. |
| E7 | Does the drag-and-drop minigame scale with `FIT`? | No: the content root was full-rect, so `FIT` was a no-op and chips drifted on tall phones. Fixed canvas at 640×360, measured at four aspect ratios. |
| E8 | Firestore read vs static file for the update gate? | Firestore document (REST GET with the public web key), static `version.json` as fallback — an update can then be published without a hosting deploy. |

### 4.2.5-4.2.7 Integration, verification and deployment

- Integration order: Firebase auth → profile/role → quizzes → story → interaction → cloud
  sync → reporting. Each layer was wired only after the layer below had a passing suite.
- Verification: `Tests/` (Godot, headless), `tests/rules.test.mjs` (Firebase emulator),
  Playwright layout checks, real-device playthrough. Evidence table in `PROJECT_OVERVIEW.md` §7.
- Deployment: `firebase deploy --only firestore:rules,hosting`; APK exported from the same
  commit that the suites passed on.
- Documentation kept in `Docs/` (story system guide, test README) and the project overview.

### 4.2.8 Task / effort breakdown (fill your own dates)

| Task | Output | Evidence it was done |
|---|---|---|
| Requirement analysis | Actor list, 21 use cases | `01-DIAGRAMS.md` §2 |
| Environment configuration | Godot + Firebase + hosting + emulator | Rules suite runs locally |
| Core programming | Game + dashboard | 8,777 + 7,845 LOC |
| Content authoring | 8 beats / 12 objectives / 323 dialogue lines | `test_story_dialogue.gd` (122 checks) |
| Integration | Save ↔ cloud ↔ dashboard | `test_progress_sync.gd` (73 checks) |
| Quality plan | Regression suite + rules suite | 343 + 119 assertions |
| Deployment | APK + hosting | `firebase deploy` |

---

## 4.2 Testing methodology (quality plan)

### 4.2.1 Testing model

**Chosen: Test-Driven Development (TDD) inside the iterative model**, backed by a permanent
regression suite.

**Why this one, in this project:**

- Most of the system is **invisible state** (which objective fired, which flag was set, what
  the save contains). You cannot see it by playing; you can only assert it.
- The failure mode that actually occurred is exactly the one tests catch: Godot's editor
  silently dropped an exported property (`activation`) from a scene when a script failed to
  compile. No amount of manual play detects it until a player walks into that area.
- TDD's red-green loop matched the workflow: write the assertion → run → it fails → fix the
  data or the code → run → green → keep the assertion forever.

**How it was applied:**

1. Every new behaviour got a check *before* the feature was considered done (e.g. "the well
   fires on walk-in", "a schema-2 save is discarded", "the arrow is parented to the NPC").
2. The suite is run before and after any scene import, so a dropped property is caught in
   seconds rather than by a tester.
3. Rules were tested against the emulator with **assertSucceeds / assertFails** for every
   allow and every deny — including the negative cases (a student cannot self-promote, a
   teacher cannot read another class, anonymous cannot list `appConfig`).

**Quality gates used (a build was not shipped unless all four were green):**

| Gate | Command | Threshold |
|---|---|---|
| G1 Static | `node --check` on every touched ES module; Godot import with no `SCRIPT ERROR` | 0 errors |
| G2 Game regression | `godot --headless --path <proj> "res://Tests/test_runner.tscn"` | 0 failures (343 checks) |
| G3 Security rules | `firebase emulators:exec … node tests/rules.test.mjs` | 0 failures (119 cases) |
| G4 Manual acceptance | Build installed on the phone; the changed feature played end to end | No defect |

### 4.2.1.1 Agile model technique — TDD (with continuous regression)

- **Cycle:** red → green → refactor, one behaviour at a time.
- **Artefact:** `Tests/` — a runner scene plus six suites built on a small `GameTestCase`
  base (`check`, `eq`, `approx`), so no third-party addon is required and nothing breaks
  when Godot's plugin API changes.
- **State safety:** the runner backs up `user://progress.cfg` before the run and restores it
  after, so a developer's own save is never destroyed by testing.
- **Where TDD was *not* used, and why:** visual layout and "does it feel right" were checked
  by rendering and measuring (Playwright, screenshots, four aspect ratios), not by
  assertions on appearance. Automated where measurable, human where judgement is needed.

### 4.2.1.2 Testing area (features tested)

| # | Feature | Risk if it fails | How it is tested |
|---|---|---|---|
| T1 | Story tree and dialogue wiring | A beat cannot complete | 122 checks: every beat's marker exists, every `report_progress` target has an objective, every `set_target` alias resolves |
| T2 | Save / load / version gate | Player loses progress | Schema-3 round trip; a schema-2 file is rejected and deleted |
| T3 | Account switching on one device | Student A's chapter appears for student B | Rule table tested in both directions (`keep` / `discard`) |
| T4 | Cloud merge | A device rolls progress back | Pure merge tests: max per objective, max best %, OR flags, idempotent |
| T5 | Chapter scene layout and triggers | A trigger silently stops working | Node paths, trigger modes, arming guard, night state |
| T6 | Floating interact arrow | Arrow appears where it shouldn't | Arrow only with an `npc`, parented to the NPC, follows them |
| T7 | Chapter start prompt / end screen | Player cannot continue or replay | Buttons shown/hidden per state; the panel is measured against 640×360 |
| T8 | Drag-and-drop minigame | Chips and zones drift on tall phones | Zone/chip rects measured identical at 4 aspect ratios |
| T9 | Firestore rules | Privilege escalation, data leak | 119 emulator cases, allow **and** deny |
| T10 | Dashboard layout / print | Broken page, unreadable PDF | Playwright, then Chrome headless print, pixel-checked |
| T11 | Update gate | Everyone locked out, or nobody updated | REST probe, fallback path, malformed version refused by form + rules |

### 4.2.2 Testing tools

#### 4.2.2.1 Software testing tools used

| Tool | Purpose | Why this one |
|---|---|---|
| Godot 4.7.2 headless CLI | Runs the regression suites and loads scenes | Same engine as production; no extra runtime |
| `GameTestRunner` + `GameTestCase` (custom) | Assertion framework and count reporting | No addon, exits non-zero for CI, backs up the real save |
| Firebase Emulator Suite + `@firebase/rules-unit-testing` | Security rules tests | The only way to prove a deny without touching production data |
| `firebase-tools` 15.34.2 | Emulator orchestration, deploy | Official CLI |
| Node.js + `node --check` | Syntax gate for ES modules | Catches a bad edit before the browser does |
| Playwright (VS Code integrated browser) | Layout, rendering and module-load checks | Measures real getBoundingClientRect values at multiple viewports |
| Chrome headless `--print-to-pdf` | Verifies the printable report | Real print engine, same output the teacher gets |
| Android phone + USB debugging | Acceptance testing | Emulator cannot reproduce touch, screen density or battery-kill |
| `git` / file timestamps | Tracking content regressions | Shows when a scene was re-saved by the editor |

#### 4.2.2.2 Testing types applied

| Type | Where it was applied |
|---|---|
| **Unit** | Story resource methods (percent, done_count), merge rules, version comparison, form validation |
| **Integration** | Headless scenes driving real scripts with fixtures: trigger → dialogue → save |
| **System** | Full playthrough on the phone: login → chapter → chapter end → dashboard |
| **Regression** | The whole `Tests/` suite re-run after every change; it caught 5 silent scene regressions and one missing stat |
| **Security / authorisation** | 119 rules cases: role escalation, cross-class reads, anonymous access, malformed writes |
| **Negative / recovery** | Corrupt or old save, offline push, failed REST read, missing cloud document, attempts exhausted |
| **UI / visual** | Layout at 4 aspect ratios, 320–1100 px widths, printed PDF pixel check |
| **Compatibility** | 640×360 base viewport with `expand`; Godot 4.7.2 only |
| **Static analysis** | Godot import warnings (e.g. `INTEGER_DIVISION`, unused signals) cleared to zero |
| **Acceptance (UAT)** | Checklist against the use cases in `01-DIAGRAMS.md` §2 |
| **Performance (light)** | Debounced pushes (5 s), cache-first reads, one Firestore write per conversation instead of per objective |

**Measurement records you can quote (critical components):**

| Component | Measurement | Value |
|---|---|---|
| Save document size | `progress.cfg` for a finished chapter | ~330 bytes |
| Cloud writes | per play session (debounced) | 1 write per ~5 s of activity |
| Game regression suite | checks / runtime | 343 checks in ~1.2 s |
| Rules suite | cases / result | 119/119 |
| Chapter-end panel | height vs viewport | fits 640×360 (asserted) |
| Drag-and-drop | zone rects at 640×360, 640×480, 360×640, 800×360 | identical |
| Web page | horizontal overflow | none at 320–1100 px |

---

## 4.4 Contingency plan

| ID | Risk | Likelihood | Impact | Mitigation / response |
|---|---|---|---|---|
| R-01 | Firestore is unreachable during a lesson | Medium | Progress looks lost | Offline-first design: the local save is always the source of truth; the push retries; nothing in the story system waits for the network |
| R-02 | Spark plan quota (reads/writes/day) is exceeded | Low | Sync stops | Cache-first reads, one debounced write per conversation, no polling; the game keeps working offline |
| R-03 | Security rules not deployed → every sync is denied | Medium (happened) | Silent loss of cloud progress | The failure is visible as a failed push; deploy checklist includes `--only firestore:rules` before testing |
| R-04 | Story content format proves wrong mid-project | Medium (happened) | Rework | Iterative model: the JSON build was replaced by Resources in one iteration; the save schema gate discarded incompatible saves instead of corrupting them |
| R-05 | Save file corrupted / schema changed | Medium | Player stuck | `SAVE_VERSION` gate discards the file and starts clean; the cloud copy can restore the student |
| R-06 | Two students share one phone | High in a lab | One inherits the other's chapter | `owner` stamp on the save + the discard rule on sign-in |
| R-07 | Editor silently drops an exported scene property | High (happened 5×) | A trigger/arrow stops working, invisibly | Regression suite run after every import; if it disappears, restore it in the `.tscn` and re-run |
| R-08 | A bad build is installed everywhere | Low | Everyone blocked | Update gate: `min_version` / `force_update` / maintenance, editable from the dashboard without a deploy; every read failure fails **open** |
| R-09 | Free hosting/emulator tooling changes (e.g. JDK requirement) | Medium (happened) | Tests cannot run | Documented in `Tests/README.md`; emulator is only needed for rules tests, which are isolated from the app |
| R-10 | Demo-day failure (no Wi-Fi, dead phone) | Medium | Lost presentation | Pre-recorded video + APK on a spare phone + screenshots of `#/progress` and the PDF; the game runs without a network |
| R-11 | Teacher account needed but no invite issued | Low | Cannot show the teacher view | Admin can issue an invite from the dashboard; a test admin account is kept for the demo |
| R-12 | Content not finished before the deadline | High | Report claims more than exists | Scope statement in §6.1: 1 of 10 chapters implemented, stated explicitly |

**Rollback:** rules and hosting are deployed per change and can be re-deployed from the
previous commit; the APK is versioned (`config/version` + the update gate), so an older APK
is never silently broken — it is either still allowed or told to update.
