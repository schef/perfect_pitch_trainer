# Curriculum definitions (schema version 1)

The application reads `curriculum/index.json`. It lists the Tests menu, numbered
classes 1–24, and More/settings in display order. Each reference has a stable
numeric `id`, a menu `title`, and a `res://curriculum/lessons/` file.

Each lesson contains:

- `id`, `title`, `description` (the existing lesson summary), `schema_version`.
- `listen`: recording definitions and audio references.
- `comments`: existing lesson comments.
- `settings`: settings-screen definitions where applicable.
- `practices`: exercise definitions, not generated questions.
- `entries`: ordered `{section, id}` references, preserving the existing menu.
- `source_notes`: a separate JSON document keyed by local practice ID, containing
  source instructions, evidence, uncertainty, and Practice Info.

Practice definitions retain numeric `id`, stable `practice_uid` and
`source_practice_id` where present. These identifiers must not be renumbered:
existing progress uses them. `type` is the learner interaction; `template` is the
stored definition category (including historical source-rule categories).
Application routing maps these to the eight current screens; it never constructs
a scene path from a historical category. `generation` holds the parameters used by
runtime functions:

| Configuration | Runtime implementation |
| --- | --- |
| `formula` | `scripts/practice_formula.gd` |
| `mixed_pattern` | `scripts/pattern_plan.gd` preserves source plans; `core_practice_adapter.gd` supplies the simplified naming view |
| `reference_pattern` | `scripts/pattern_plan.gd` preserves source plans; `core_practice_adapter.gd` supplies the simplified naming view |
| `missing_tone` | `scripts/missing_tone_formula.gd` |
| `meditation` | `scripts/meditation_plan.gd` |
| `phone` | shared playback/progress helpers in `scripts/practice_configurable.gd`; dedicated screens listed below |
| `example_rule` | formula-based Tests examples, optionally selecting the lowest answer |

A pattern may also include a tone formula. Generation parameters are data, not
executable code. No `practiceBatch` question banks are used. Next generates a new
example; replay remains the exercise screen's responsibility and reuses its
current example. Fixed authored sequences/collections are valid rules, not banks.

Existing `session`, `maxHits`, optional/mastery flags and source completion notes
are preserved. Each course phone interaction now has an explicit `verification`
object, materialized from its previous effective policy; source IDs and source
documentation no longer select numerical verification rules. This migration does not reinterpret source
quotas or certify uncertain assignments. The nine supplementary children/Q&A
assignments are not added by this migration.

## Compatibility and performance

`scripts/curriculum_loader.gd` validates resource paths, schema version, IDs, and
menu references, then adapts definitions to existing engine field names. It
hydrates source notes once at startup for the existing Info screens. This is a
maintainability split, not a claim of lazy loading or measured startup speedup.
User settings and progress remain separate in the existing user storage.

Comments entries may use `text_file` for local reading material instead of inline
`text`. Activity 3.5 reads `curriculum/handbook/HANDBOOK.md`, the supplied 50-page
OCR Markdown file, using the existing full-page Comments screen. Basic headings
are formatted; document brackets are escaped rather than interpreted as BBCode.
The OCR warning and source-image links are retained; images are not downloaded
or embedded. `mark_read_on_exit: false` prevents opening/closing the book from
certifying that it has been read. Export filters include this handbook directory.

## Core templates and deferred specialization

Unscored listening now has its own explicit `LISTENING` template:
`scenes/practice_listening.tscn` and `scripts/practice_listening.gd`. Activities
2.3, 3.3, 3.4 and 3.6 use it, with `controls.tones` and optional `octave_range` in
JSON. Notes and chords share that layout; identification no longer has a hidden
listening-only mode. Debug identifies the actual Listening scene/script. This
is a separate screen for unscored listening within the listening/meditation
curriculum family, not a new assessed skill. Historical generation metadata is
retained for traceability but is not used by this screen.

Application routing in `scripts/practice_interaction.gd` now selects only the
seven core interactions shown in Tests: meditation, extraction, naming,
listening judgment, adjustment, association, and exploration. Each uses its own
named scene and script. The last four are `practice_listening_judgment`,
`practice_pitch_adjustment`, `practice_personal_association` and
`practice_instrument_exploration`; they inherit shared helpers from
`practice_configurable.gd`, but explicitly build their own controls. Together
with the unscored Listening scene, there are eight active exercise screens.
Retired specialized scenes and scripts have been removed. Historical template
names remain only in source definitions to identify deferred configuration rules,
not as alternative scene paths. Source-specific tests use current core views.

`scripts/core_practice_adapter.gd` builds temporary runtime views when an old
configuration needs adaptation. These are marked `[needs review]` in the menu,
with a simplified-practice notice and the original source instructions in Info.
They remain playable rather than becoming instructions-only:

- Continuous speed recognition uses ordinary naming; the learner sets the pace.
- Mixed/reference patterns use ordinary single-tone examples, with the original
  sequence explained in Info. Where no standalone pool is defined, the explicit
  chromatic starter-pool simplification is disclosed.
- Guided meditation uses individual notes from its existing plan.
- Spaced recall uses its original generator in ordinary meditation, without
  claiming the old persistent verification protocol.
- Missing tones retain their tested generator but use the normal naming screen.
- Other former phone naming/recall/extraction configurations use their configured
  note pool/count in the core screen. Deferred interval/spacing, collection,
  chord-quality and assistance behavior is identified in the review notice.

Simplified views are open practice. Their participation is stored separately in
`review_practice_progress`, never written into original formula/phone/legacy
verification records. Existing source progress is retained. The source JSON is
not mutated, so deferred rules remain available for later implementation.

`tests/core_templates.gd` opens every activity through its public core route,
checks that review views generate usable examples, and checks that original
definitions and verification records are preserved. There is only one public
scene-routing path; no archived-engine routing API remains.

`curriculum/interaction_tests.json` defines four additional core `fixtures` for
the Tests menu. Its separate `configurations` list is loaded only by automated
tests using `PracticeTestCatalog.apply(root, true)`, not appended to the normal
menu. These retain coverage of timing, assistance, tone collections and sequencing
without presenting them as additional practice types.
Historical source-review documents may reference the former monolithic file and
supplements; those are not active authoring paths anymore.

## Checks

```sh
python3 -B -m unittest discover -s tests -p 'test_curriculum_*.py'
python3 -B tools/audit_curriculum.py --source ../perfect_pitch_curriculum
godot --headless --path . --script res://tests/curriculum_definitions.gd
```

The one-time migration tools `tools/export_curriculum_snapshot.gd` and
`tools/split_curriculum.py` preserve source metadata and normalize integral JSON
numbers. Do not regenerate active definitions from historical inputs: edit the
lesson and notes files directly. The splitter refuses an existing index.
