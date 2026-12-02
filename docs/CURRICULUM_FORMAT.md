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
existing renderer compatibility name. `generation` holds the parameters used by
runtime functions:

| Configuration | Runtime implementation |
| --- | --- |
| `formula` | `scripts/practice_formula.gd` |
| `mixed_pattern` | `scripts/practice_mixed_pattern.gd` with `scripts/pattern_plan.gd` |
| `reference_pattern` | `scripts/practice_reference_pattern.gd` with `scripts/pattern_plan.gd` |
| `missing_tone` | `scripts/missing_tone_formula.gd` |
| `meditation` | `scripts/meditation_plan.gd` |
| `phone` | configurable interactions in `scripts/practice_phone_practice.gd` |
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
