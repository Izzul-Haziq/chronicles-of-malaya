# Section 6 — Conclusion and recommendations

Points only; write the prose yourself.

---

## 6.1 Conclusion

### Objectives stated at the start (restate these in your own words)

1. Build an Android educational game that teaches Form 4 Sejarah (Bab 1) through an
   explorative narrative rather than a question bank.
2. Let a teacher see individual student progress without extra work by the student.
3. Stay within a zero-cost infrastructure (Firebase Spark).
4. Make the content maintainable by a non-programmer.

### Verdict per objective

| # | Objective | Status | Evidence |
|---|---|---|---|
| 1 | Educational game for Bab 1 | **Achieved for Bab 1 only** | 1 complete chapter: 8 beats, 12 objectives, 323 dialogue lines, 17 interactive areas; playable start → chapter end → report. 9 of 10 chapters are not implemented (~10% of the syllabus). |
| 2 | Teacher visibility | **Achieved** | Progress syncs to `progress/{uid}`; teacher opens `#/progress?uid=…`, and the printable student report gained a Story-progress table |
| 3 | Zero-cost infrastructure | **Achieved** | Spark plan only: no Cloud Functions, no server; hosting + Firestore + Auth; report PDF is the browser's own print dialog |
| 4 | Maintainable content | **Achieved with a caveat** | Story is authored in the Inspector as Resources (no code), but the chapter scene layout and dialogue wiring still need the editor; there is no hot-update channel, so a content change needs a new APK |

### What the project demonstrably does

- Runs as a signed Android build on a 640×360-base viewport, adapts to 16:9, 3:2 and 9:16.
- Complete chapter loop: chapter select → continue/start-over prompt → exploration →
  dialogue-driven objectives → chapter end → replay.
- Persists progress locally, mirrors it to Firestore, and merges instead of overwriting.
- Survives account switching on a shared phone without leaking progress.
- Grades quizzes, stores each attempt plus an answer snapshot, and produces printable
  reports for a student or a whole class.
- Enforces authorisation in security rules, not in the client (119 emulator cases).

### What was **not** achieved (be direct — examiners reward this)

1. **Syllabus coverage:** only Bab 1 of 10. The engine generalises (adding a chapter is
   data + a scene), but the content is not written.
2. **Learning measurement:** objectives are navigational ("investigate the well",
   "talk to Hassan"), not mapped to Standard Pembelajaran (SK/SP). There is no pre/post
   test evidence that playing improves scores, and no formal evaluation with real students.
3. **Language:** intended Malay/English localisation was deferred. The dialogue extraction
   pipeline half exists (POT export), the dashboard has none.
4. **Server-side integrity:** quiz scoring and attempt limits are enforced by the client and
   by rules that validate shape, not score. A modified client could submit a false score.
5. **Offline-to-cloud completeness:** progress is offline-first, but the *first* sign-in on a
   device adopts whatever is on it once (there is no way to attribute an unstamped save).

> Suggested wording for the "if not achieved, explain why" part: content volume and syllabus
> mapping were cut to protect the *engine and the reporting chain*, which were the risky parts
> and the ones a teacher actually depends on; a second chapter can be added without touching
> code, so the remaining work is authoring rather than engineering.

---

## 6.2 Recommendations (3 technical improvements)

### R1 — Move trust to the server (correctness/security)

- Today: scoring, attempt limits and role checks are client-side; rules only validate shape.
- Recommendation: validate `results` server-side (Cloud Functions on the Blaze plan, or a
  small authenticated endpoint), compute the score from `resultDetails` rather than accepting
  `score` from the client, and enforce attempt limits with a transaction.
- Benefit: results become defensible as assessment evidence.
- Cost note: requires leaving the Spark plan — state this trade-off explicitly.

### R2 — A real localisation pipeline (BM / EN)

- Today: strings are hard-coded in GDScript, `.dialogue` files and the dashboard's JS
  templates; the `<html lang>` is fixed to English.
- Recommendation: keep Godot's `TranslationServer` + POT/CSV workflow for the game (the
  dialogue addon already emits context `"dialogue"`), and add a `t()` layer for the dashboard
  with English strings as keys and a language switch persisted per user profile.
- Benefit: one build serves both languages, and the syllabus (which is taught in Malay) is
  actually matched.

### R3 — Content delivery and coverage (scalability)

- Today: story content is packed into `res://` inside the APK, so every chapter edit needs a
  re-export and a reinstall; 9 chapters are missing; objectives are not mapped to SK/SP.
- Recommendation: (a) move story data to a downloadable, versioned source (Firestore
  document or an asset bundle with a `schema` field, same gate already used for saves) so
  chapters ship without an APK; (b) add an SK/SP field to `StoryObjective` and generate a
  coverage report per chapter for the teacher; (c) add lightweight analytics (objective
  completion time, drop-off beat) to find content that confuses students.
- Benefit: the remaining 90% of the syllabus becomes authoring work, and the teacher gets
  curriculum evidence rather than only "how far they got".

*Optional fourth, if you want one more:* automated end-to-end testing on a real device
(integration test runner driving the APK) — the current suite covers logic and rules, but a
build-level regression is still manual.
