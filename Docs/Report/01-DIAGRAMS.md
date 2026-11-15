# Report artefacts — SDLC, use cases, sequence, activity, class diagrams

Everything here describes the project **as it exists today**. Nothing is aspirational: every
actor, message and class below is in the codebase.

**How to use this file.** Each diagram is Mermaid source. Paste it into
<https://mermaid.live> or open this file in VS Code's Markdown preview, then export as
PNG/SVG and insert the image into your report. Do not paste the code into Word.

---

## 1. Software Development Life Cycle — Iterative model

**Model chosen: Iterative and Incremental (Agile).** Each iteration produced a runnable
build, and the previous iteration's tests kept running (regression suite) so an old feature
could not silently break.

**Why not Waterfall:** the story system's data format was replaced mid-project (JSON →
Godot Resources) after it turned out to be the wrong choice. A Waterfall plan has no
mechanism for that; the iterative model treats it as a normal iteration.

| # | Iteration goal | Main artefacts | Verification at the end | Outcome |
|---|---|---|---|---|
| 1 | Accounts and quizzes | Firebase Auth + Firestore wrapper (`FirebaseManager`), role gate, quiz player, result screen | Manual login/quiz on device | Iteration shipped |
| 2 | Story engine, v1 | `MissionManager` with `.tres` missions, mission HUD, save to `user://progress.cfg` | Manual playthrough | Shipped, but content authoring was painful |
| 3 | Story engine, v2 | Chapter → Beat → Objective, converted from JSON to Godot **Resources** (`StoryBook`/`StoryChapter`/`StoryBeat`/`StoryObjective`) | 35 headless assertions | Replaced v1; JSON rejected |
| 4 | Interaction layer | `NPC` (`@tool` sprite auto-fit, wander, `walk_to`), `InteractableArea` (WALK_IN / PRESS_INTERACT), floating arrow, waypoint targets | 61 assertions | Shipped |
| 5 | Chapter flow | Start prompt (Continue / Start over), replay, night mode, chapter-end screen, all 8 beats and 12 objectives wired to dialogue | 218 assertions | Shipped |
| 6 | Cloud progress + reporting | Save v3 (per-chapter stats), `ProgressSync` (merge on sign-in, debounced push), `progress/{uid}` rules, `#/progress` page, printable story section, admin app-update editor | 343 game checks + 119 rules tests + rendered page | Shipped |
| 7 | Quality gate | `Tests/` regression suite, Firebase emulator rules suite, Playwright layout checks | The suite itself | Ran at every later change; caught 5 silent scene regressions |

**What that model bought (usable as a finding):** the regression suite caught
`Area_Perigi` losing its `activation` export four times, and caught `best_percent` never
being recorded — neither is visible by playing, only by asserting.

```mermaid
flowchart LR
    A["Requirements\n(KSSM syllabus, teacher needs)"] --> B["Analysis\n(actors, use cases)"]
    B --> C["Design\n(scene tree, data model, rules)"]
    C --> D["Implementation\n(GDScript, JS)"]
    D --> E["Testing\n(headless suite, emulator, device)"]
    E --> F["Review\n(play, measure, list gaps)"]
    F -->|"next iteration"| B
    F -->|"release"| G["Export APK + deploy hosting/rules"]
```

---

## 2. Use Case Diagram

**Actors:** Student, Teacher, Admin, and two supporting systems (Firebase Auth, Firestore).

```mermaid
flowchart LR
    Student["Student"]
    Teacher["Teacher"]
    Admin["Admin"]

    subgraph SYS["Chronicles of Malaya"]
        direction TB
        U1(["Register / log in"])
        U2(["Join a class by code"])
        U3(["Play a story chapter"])
        U4(["Interact with an NPC or object"])
        U5(["Resume or replay a chapter"])
        U6(["Play a chapter quiz"])
        U7(["Review a past attempt"])
        U8(["View story progress online"])
        U9(["Print a progress report"])

        T1(["Create a teacher account\n(invite only)"])
        T2(["Manage a class\n(code, roster)"])
        T3(["Author and publish quizzes"])
        T4(["Read students' results\nand story progress"])
        T5(["Print class / student report"])

        A1(["Manage accounts and roles"])
        A2(["Approve pending accounts"])
        A3(["Issue and revoke invites"])
        A4(["Manage every quiz and result"])
        A5(["Publish the app-update /\nmaintenance settings"])
    end

    Student --- U1
    Student --- U2
    Student --- U3
    Student --- U6
    Student --- U7
    Student --- U8
    Student --- U9

    Teacher --- T1
    Teacher --- T2
    Teacher --- T3
    Teacher --- T4
    Teacher --- T5

    Admin --- A1
    Admin --- A2
    Admin --- A3
    Admin --- A4
    Admin --- A5

    U3 --- U4
    U3 --- U5
    T4 --- U8
    T5 --- U9
```

### Use Case Specification — UC-03 Play a story chapter

| Field | Detail |
|---|---|
| Use case | UC-03 Play a story chapter |
| Actor | Student |
| Description | The student advances through one chapter's Beats by moving around a 2D map and talking to NPCs / examining objects. |
| Precondition | Signed in (or an offline role cache exists); the chapter is unlocked. |
| Trigger | The student taps the chapter card on Chapter Select. |
| Main flow | 1. Card checks `MissionManager.has_save_for(chapter)`.<br>2. If a save exists, the "Continue / Start over" prompt opens.<br>3. Scene loads, camera follows the player, night mode is applied from the resume state.<br>4. The player walks; entering an area or pressing interact starts a `.dialogue`.<br>5. Dialogue lines call `MissionManager.report_progress("target_id")`.<br>6. Progress is written to `user://progress.cfg` and pushed to `progress/{uid}` after a 5 s debounce.<br>7. When the last Beat completes, the chapter-end screen opens. |
| Alternative flow | 3a. Chapter already finished → `begin_chapter()` resets it so it replays from Beat 1.<br>5a. Dialogue reports an objective from a later Beat → progress is recorded anyway (order-free).<br>5b. The player leaves mid-chapter → the save keeps the last marker; next entry resumes there. |
| Exception | E1. Save schema mismatch → the save is discarded and the chapter starts from the beginning.<br>E2. No network → the push fails silently; the local save is unaffected and the push retries. |
| Postcondition | Objectives and flags are persisted locally; the cloud copy is updated when possible. |

### Use Case Specification — UC-06 Play a chapter quiz

| Field | Detail |
|---|---|
| Use case | UC-06 Play a chapter quiz |
| Actor | Student |
| Description | The student answers a quiz, submits it and receives a graded result. |
| Precondition | Signed in with `Role = 0`; quiz is visible and the attempt limit is not exhausted. |
| Trigger | The student picks a quiz. |
| Main flow | 1. Attempt count is read (cached) and compared to `attemptLimit`.<br>2. Questions load in `order`; answers are scored with partial credit.<br>3. `results` document is created; a matching `resultDetails/{resultId}` snapshot is written.<br>4. The result screen shows the ring, tiles and per-question dots. |
| Alternative flow | 1a. Limit reached → the quiz is refused with a message.<br>4a. The student opens the web review page via a deep link. |
| Exception | E1. Submit fails → retried up to 3 times.<br>E2. Detail snapshot fails → the result still exists, only the review is limited. |
| Postcondition | One immutable attempt is stored; the student can print or review it. |

### Use Case Specification — UC-A5 Publish an app update

| Field | Detail |
|---|---|
| Use case | UC-A5 Publish the app-update / maintenance settings |
| Actor | Admin |
| Description | The admin changes the minimum/latest version, forces an update, or blocks every client for maintenance — with no hosting deploy. |
| Precondition | Signed in as an admin (`Admin = true`). |
| Trigger | Admin opens *Admin → App update*. |
| Main flow | 1. The page shows the saved override and the deployed `version.json` side by side.<br>2. The admin edits the fields.<br>3. Version strings are validated as `0.0.8`-style.<br>4. A confirmation dialog states the consequence ("Builds older than … cannot play").<br>5. On confirm, `appConfig/version` is written. |
| Alternative flow | 4a. Admin cancels → nothing is written.<br>1a. No override exists → the page falls back to the deployed file. |
| Exception | E1. Rules reject the write (not an admin) → an error is shown, no partial write.<br>E2. Malformed version → refused by the form *and* by the security rules. |
| Postcondition | The next launch of any client reads the new settings; a failure to read falls back to `version.json`, then to "let them play". |

### Other use cases (one line each, for the report's table)

| ID | Actor | Use case | Precondition |
|---|---|---|---|
| UC-01 | Student | Register / log in | — |
| UC-02 | Student | Join a class by code | A 7-character code from a teacher |
| UC-04 | Student | Interact with an NPC or object | Inside the trigger radius |
| UC-05 | Student | Resume or replay a chapter | A save exists for that chapter |
| UC-07 | Student | Review a past attempt | The attempt belongs to the student |
| UC-08 | Student | View story progress online | Signed in |
| UC-09 | Student | Print a progress report | Signed in |
| UC-T1 | Teacher | Create a teacher account | A valid, unexpired invite |
| UC-T2 | Teacher | Manage a class | Signed in as teacher |
| UC-T3 | Teacher | Author / publish quizzes | Signed in as teacher |
| UC-T4 | Teacher | Read results and story progress | The student is on the teacher's roster |
| UC-T5 | Teacher | Print a class report | Signed in as teacher |
| UC-A1 | Admin | Manage accounts and roles | `Admin = true` |
| UC-A2 | Admin | Approve pending accounts | `Admin = true` |
| UC-A3 | Admin | Issue / revoke invites | `Admin = true` |
| UC-A4 | Admin | Manage every quiz and result | `Admin = true` |

---

## 3. Sequence Diagrams

### 3.1 Playing a scene: dialogue → progress → save → cloud

```mermaid
sequenceDiagram
    autonumber
    actor P as Player
    participant IA as InteractableArea
    participant DM as DialogueManager
    participant MM as MissionManager
    participant CF as ConfigFile
    participant PS as ProgressSync
    participant FM as FirebaseManager
    participant FS as Firestore

    P->>IA: walks in / presses Interact
    IA->>DM: show_dialogue_balloon(resource, cue, [self])
    DM->>MM: report_progress("perigi")  ($> line)
    MM->>MM: objective.have += 1, _touch_chapter_stats()
    MM->>MM: _queue_save() (coalesced to one per frame)
    MM->>CF: save schema / owner / flags / chapters
    MM-->>PS: progress_changed
    PS->>PS: debounce 5 s
    PS->>FM: push_progress(get_report_data())
    FM->>FS: PATCH progress/{uid}
    FS-->>FM: 200
    DM-->>IA: dialogue_ended
    IA->>MM: set_flag(once_flag, true)
```

### 3.2 Sign-in: pull, merge by account, push the union

```mermaid
sequenceDiagram
    autonumber
    actor S as Student
    participant AM as Auth Menu
    participant FM as FirebaseManager
    participant AU as Firebase Auth
    participant FS as Firestore
    participant PS as ProgressSync
    participant MM as MissionManager

    S->>AM: email + password
    AM->>FM: login_account()
    FM->>AU: sign in
    AU-->>FM: auth (localid)
    FM->>FS: get users/{uid}
    FS-->>FM: profile (Role, Admin, TeacherID)
    FM-->>PS: Log_in_success
    PS->>FM: pull_progress()
    FM->>FS: GET progress/{uid}
    FS-->>FM: document (or 404)
    PS->>MM: account_action(save_owner, uid, remote_exists)
    alt different account owns this device
        PS->>MM: discard_for_new_account(uid)
        Note over MM: file deleted, objectives/flags cleared, owner re-stamped
    else same account / offline-only device
        PS->>MM: take_ownership(uid)
        PS->>MM: load_save_data(merge(local, remote))
        Note over PS: max per objective, max best %, OR flags
    end
    PS->>FM: push_progress(get_report_data())
    FM->>FS: PATCH progress/{uid}
```

### 3.3 Submitting a quiz attempt

```mermaid
sequenceDiagram
    autonumber
    actor S as Student
    participant QG as Quiz Game
    participant QM as QuizManager
    participant FS as Firestore
    participant RS as Result Screen
    participant G as Global (Custom Tabs)

    S->>QG: answers + submit
    QG->>QM: submit_quiz_result(result_dict)
    QM->>FS: add results {quizId, studentId, score, attempt, submitted_at}
    FS-->>QM: resultId
    QM->>FS: set resultDetails/{resultId} {answers[]}
    FS-->>QM: ok
    QM->>RS: show_result(dict)
    RS-->>S: ring, tiles, question dots
    S->>RS: "View online report"
    RS->>G: open_cct("#/result?resultId=…&from=student")
```

### 3.4 Launch-time update check and the admin override

```mermaid
sequenceDiagram
    autonumber
    participant VC as VersionChecker
    participant FR as Firestore REST API
    participant H as Hosting (version.json)
    actor A as Admin
    participant D as Dashboard

    VC->>FR: GET appConfig/version?key=…
    alt document exists
        FR-->>VC: fields {min_version, latest_version, force_update, maintenance}
    else 404 / 403 / offline
        VC->>H: GET /version.json
        H-->>VC: file (or nothing → fail open)
    end
    VC-->>VC: compare with application/config/version
    Note over VC: newer required → blocked prompt<br/>maintenance → blocked message<br/>any failure → allow play

    A->>D: Admin → App update → edit → confirm
    D->>FR: PATCH appConfig/version
    FR-->>D: ok
```

---

## 4. Activity Diagram

### 4.1 Session: launch → login → story play

```mermaid
flowchart TD
    Start(["Launch app"]) --> Ver{"Build allowed?"}
    Ver -->|"blocked"| Update["Update / maintenance screen"]
    Update --> End1(["Quit"])
    Ver -->|"ok (or check failed)"| Auth{"Signed in?"}
    Auth -->|"no"| Login["Auth menu: login / signup"]
    Login --> Role{"Role = 0?"}
    Role -->|"teacher"| Blocked["Teacher block screen"]
    Blocked --> End1
    Role -->|"pending / none"| End1
    Role -->|"student"| Menu["Main menu"]
    Auth -->|"yes"| Menu

    Menu --> Mode{"Story or Quiz?"}
    Mode -->|"Quiz"| Quiz["Pick chapter quiz"] --> PlayQ["Answer questions"] --> Sub["Submit attempt"] --> Res["Result screen"]
    Res --> Menu

    Mode -->|"Story"| Cards["Chapter select"]
    Cards --> HasSave{"Save exists?"}
    HasSave -->|"yes"| Prompt{"Continue or start over?"}
    Prompt -->|"start over"| Reset["restart_chapter(): clear objectives + flags"]
    Prompt -->|"continue"| Load["Load chapter scene"]
    Reset --> Load
    HasSave -->|"no"| Load

    Load --> Resume["Apply night state, move player to resume marker"]
    Resume --> Walk["Walk around the map"]
    Walk --> Inter{"Inside an area?"}
    Inter -->|"walk-in trigger"| Talk["Run dialogue"]
    Inter -->|"press interact"| Talk
    Inter -->|"no"| Walk
    Talk --> Report["report_progress(target_id)"]
    Report --> Save["Save to user://progress.cfg + debounced cloud push"]
    Save --> Beat{"Beat complete?"}
    Beat -->|"no"| Walk
    Beat -->|"yes"| Last{"Chapter complete?"}
    Last -->|"no"| Walk
    Last -->|"yes"| EndS["Chapter end screen"]
    EndS --> Menu
```

### 4.2 Account switching on a shared device (the rule that prevents cross-account leaks)

```mermaid
flowchart TD
    L["Sign-in succeeds"] --> Pull["Pull progress/{uid}"]
    Pull --> Owner{"Save owner == this uid?"}
    Owner -->|"yes"| Merge["Merge: max per field"] --> Push["Push the union"]
    Owner -->|"no"| Stamped{"Save has an owner?"}
    Stamped -->|"no"| HasRemote{"Cloud copy exists?"}
    HasRemote -->|"no"| Adopt["Adopt local progress\n(first sign-in, offline play)"] --> Push
    HasRemote -->|"yes"| Discard["Discard local file"] --> LoadR["Load cloud copy"] --> Push
    Stamped -->|"yes (another student)"| Discard
```

---

## 5. Class Diagram

Godot domain model. Getter/derived methods only — no invented attributes.

```mermaid
classDiagram
    direction LR

    class StoryBook {
        +String title
        +Array~StoryChapter~ chapters
        +chapter_by_id(id)
        +chapter_index(id)
        +first_chapter()
    }

    class StoryChapter {
        +String id
        +String title
        +String scene_path
        +bool unlocked_at_start
        +PackedStringArray reset_flags
        +Array~StoryBeat~ beats
        +beat_by_id(id)
        +next_beat()
        +all_objectives()
        +is_complete()
        +done_count()
        +done_objectives()
        +total_objectives()
        +percent()
    }

    class StoryBeat {
        +String id
        +String title
        +String resume_marker
        +String resume_env
        +Array~StoryObjective~ objectives
        +required_objectives()
        +is_complete()
        +next_objective()
        +done_count()
        +total_count()
    }

    class StoryObjective {
        +String id
        +String text
        +String target_id
        +int required_amount
        +bool required
        +int have
        +is_satisfied()
    }

    class MissionManager {
        +Array chapters
        +Dictionary flags
        +Dictionary chapter_stats
        +String save_owner
        +progress_changed : signal
        +beat_completed : signal
        +chapter_completed : signal
        +report_progress(target_id, amount)
        +begin_chapter(id)
        +restart_chapter(id)
        +get_current_chapter()
        +get_current_beat()
        +get_resume_marker()
        +get_save_data()
        +load_save_data(data)
        +get_report_data()
        +save_progress()
        +load_progress()
        +take_ownership(uid)
        +discard_for_new_account(uid)
        +start_play_session()
        +stop_play_session()
    }

    class ProgressSync {
        +float PUSH_DEBOUNCE
        +pushed : signal
        +sync_on_login()
        +push_now()
        +account_action(owner, uid, remote)
        +merge(local, remote)
    }

    class FirebaseManager {
        +String uid
        +Dictionary UserData
        +Log_in_success : signal
        +pull_userdata()
        +login_account()
        +logout_account()
        +push_progress(data)
        +pull_progress(uid)
    }

    class NPC {
        +String npc_name
        +Texture2D sprite_texture
        +float sprite_target_height
        +Mode mode
        +walk_to(target)
        +face_toward(node)
        +say(resource, title)
        +can_interact()
    }

    class InteractableArea {
        +Activation activation
        +String interact_name
        +bool interact_once
        +String once_flag
        +NPC npc
        +can_play()
        +play()
        +put_between_player_and_NPC()
    }

    class Player {
        +bool input_enabled
    }

    class QuizManager {
        +int current_attempt
        +enter_quiz_game(quiz_id, used_before)
        +submit_quiz_result(dict)
        +attempts_used(quiz_id, ceiling)
    }

    StoryBook "1" *-- "*" StoryChapter
    StoryChapter "1" *-- "*" StoryBeat
    StoryBeat "1" *-- "*" StoryObjective
    MissionManager --> StoryBook : loads data/story.tres
    MissionManager ..> StoryChapter : reads progress
    ProgressSync --> MissionManager : save / load
    ProgressSync --> FirebaseManager : push / pull
    InteractableArea --> NPC : frames camera, hosts arrow
    InteractableArea ..> MissionManager : report_progress via dialogue
    NPC ..> Player : faces / walks toward
    QuizManager --> FirebaseManager : results
```

### 5.1 Website component view (module dependencies)

```mermaid
flowchart TB
    main["main.js"] --> session["session.js\n(user, profile, role)"]
    main --> router["router.js\n(hash routes)"]
    router --> views["views/*.js\nlanding, login, signup, pending,\nadmin, teacher, student, quiz-editor,\nresult-review, report, progress, settings"]
    views --> data["data.js\n(all Firestore reads/writes)"]
    views --> reports["reports.js\n(pure print layout)"]
    data --> fb["firebase.js\n(app, auth, db)"]
    session --> fb
    views --> html["html.js / tables.js / flash.js / csv.js"]
    fb --> firestore[("Firestore\nusers, quizzes, results,\nprogress, appConfig")]
    fb --> auth[("Firebase Auth")]
```
