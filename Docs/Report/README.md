# Docs/Report — what each file is for

Three files, because a report is written chapter by chapter. Use one per chapter so you can
edit and hand in independently.

| File | Report sections it feeds | Contains |
|---|---|---|
| `01-DIAGRAMS.md` | Chapter 3 (design) — and §4.1 if your SDLC section sits there | SDLC iteration table + Mermaid source for **Use Case Diagram**, 3 **Use Case Specifications**, 4 **Sequence Diagrams**, 2 **Activity Diagrams**, **Class Diagram** + website component diagram |
| `02-PROCESS-AND-TESTING.md` | **4.1, 4.2** (Process Plan), **4.2.1 / 4.2.1.1 / 4.2.1.2** (Testing Model, Agile technique, Testing Area), **4.2.2 / 4.2.2.1 / 4.2.2.2** (Tools, Testing Type), **4.4** (Contingency Plan) | Task list, environment config table, experiments table, quality gates, risk register with mitigations |
| `03-CONCLUSION.md` | **6.1** (Conclusion), **6.2** (Recommendations) | Objective-by-objective verdict with evidence, explicit list of what was not achieved, 3 technical recommendations |

The master fact sheet is still `PROJECT_OVERVIEW.md` at the repository root — counts,
collections, rules decisions, test evidence, known limitations. Cite it; do not duplicate it.

## Rendering the diagrams

1. Open the `.md` file in VS Code → the Markdown preview renders Mermaid.
2. Or paste a single block into <https://mermaid.live>.
3. Export PNG/SVG and insert the image into Word. Do **not** paste the Mermaid code into the
   report.

## Keeping them true

- Numbers quoted (343 game checks, 119 rules cases, LOC, sizes) were measured on
  **15 Nov 2026**. If you change code, re-run and update the two numbers.
- If an iteration story changes (e.g. you add chapter 2), update `01-DIAGRAMS.md` §1 and
  `03-CONCLUSION.md` §6.1 — those are the two places that state scope.
