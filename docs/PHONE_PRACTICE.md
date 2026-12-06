# Device-based practice

## Active screens

There are eight exercise templates under `scenes/`: Listening, Meditation,
Pitch identification, Pitch naming, Listening judgment, Pitch adjustment,
Personal association and Instrument exploration. Each has a named scene and
script. All course activities use these templates through JSON configuration.
Menus, recordings, Comments/handbook, Info and settings are supporting screens.

`scripts/practice_configurable.gd` contains shared helpers for the four interactive
templates (judgment, adjustment, association, exploration); it is not a combined
screen. The retired phone/guided/mixed/reference/missing-tone/spaced-recall screens
and their alternative UI implementations have been removed.

## Specialized source assignments

Source metadata still describes original patterns, guided sequences, reference
cycles and verification requirements. `scripts/core_practice_adapter.gd` selects
a playable simplified core view where specialized behavior is deferred, marked
**Needs review**. Speed tasks are learner-paced naming, not an automatic stream.
The original rules remain in Info and source notes; simplified participation
cannot certify those original verification requirements.

Listening activities can define note/chord buttons and optional octave controls.
The handbook in 3.5 uses Comments with the supplied OCR Markdown and warning.
Personal association preserves 13 independent color occurrences, including both
Cs. Naming, association and exploration share the keyboard component. Singing
is self-assessed, not microphone-graded; instrument technique is not reproduced.

## Identity and progress

Displayed numbers are `class.(existing practice ID + 1)`. Stable IDs and source
IDs are retained. Historical `phone_progress` keys remain for save compatibility,
including colors, attempts and applicable verification. Simplified participation
uses separate `review_practice_progress` records. Source JSON is not rewritten
by opening a simplified view.

## Tests

- `tests/core_templates.gd`: every exercise uses one of the eight active scenes.
- `tests/configured_practices.gd`: retained source configurations use current UIs
  without mutating their source evidence.
- `tests/interaction_types.gd`: core examples and configuration variants.
- Dedicated keyboard, association, listening, judgment, verification and navigation
  tests exercise their actual active templates.
- Source-specific suites retain source/formula/plan assertions; retired UI checks
  now exercise the corresponding current core view.

Headless checks do not replace manual audio/UI testing or device validation.
