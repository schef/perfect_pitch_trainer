# Phone-first delivery

The learner's instrument and practice partner are the phone. The former
guidance-only interpretation was not the intended product. All **79** runtime
`GUIDED_PRACTICE` entries now become playable `PHONE_PRACTICE` entries when the
curriculum loads. Existing interactive drills remain unchanged.

## Implementation

- `scripts/phone_practice_catalog.gd` selects delivery by exact source ID.
- `scripts/practice_phone_practice.gd` supplies phone controls and reuses the
  existing `PracticeFormula` and SoundFont MIDI playback for generated examples.
- `scenes/practice_phone_practice.tscn` uses the existing display/button style.
- The original lesson JSON and exact source `info` remain unmodified. Phone
  instructions, settings, and disclosures are a separate runtime overlay.

Phone interactions include note naming, harmonic unlocking and separate-note
checks, silent-first recall, meditation, chord-quality listening, steady-speed
recognition, cumulative semitone help, fixed open-string/capo examples, separate
diminished banks, string-reference cycles, a saved 13-occurrence personal color
chart, a playable keyboard/chord builder, tuning simulation, sharp/flat listening,
installed-timbre comparison, and readable generated note sequences.

No external guitar, piano, partner, crayons, or tuner is required for these
adaptations. Physical instrument technique is **not** reproduced. Singing uses
explicit self-check after reference playback, not microphone grading.

The handbook-reading assignment has a short phone listening guide and playable
examples; it does not redistribute or claim to replace the original handbook.
Generated note-name sequences are a score-imagination adaptation, not a full
staff-notation reader. Available sampled timbres substitute for unfamiliar
guitars/plucked piano strings; no matching guitar sample is claimed.

## Settings and unresolved evidence

Options expose sounding pitch classes, example size/presentation, register and,
where applicable, stream pace, chord quality, reference pitch and reference gaps.
These are app choices, not inferred source quotas. Exact open-string/fret
examples retain their MIDI pitches. Impossible collection/span choices produce
an actionable message rather than an unrelated example.

The five class-12 guitar source pools are still textually unresolved, **but the
activities are playable** with a visible configurable starter collection. Info
retains that uncertainty. Transposing-team variants similarly let the learner
choose sounding pitches rather than assuming an instrument transposition.

## Identity and progress

Menu buttons, practice headings and Info show `class.(existing numeric ID + 1)`.
Thus existing class 7 entries begin 7.1, 7.2, etc. Internal numeric IDs, source IDs,
variant UIDs and old saves are not renumbered. Numbers do not depend on scrolling.

New records use `phone_progress` / `class:id:phone-v1`, separate from legacy manual
acknowledgements and formula counters. They retain attempt/correct counters,
bounded local history, selected settings and chart colors. A visited activity is
not completed; an actual checked attempt or chart/keyboard action is required.
The menu's completion color means participation for these open adaptations—not
passing the original verification quota or proving pitch mastery. Singing
self-reports are distinct from objectively checked note-name answers.

## Validation

`tests/phone_practices.gd` exercises all 79 entries across 18 interaction modes,
including generated examples, exact strings/capo pitches, intervals/spans,
correct answers, duplicate protection, self-report gating, speed-stream missed
answers, chart persistence, keyboard chords, tuning and sharp/flat checks. It
isolates all progress writes. Source Info equality and no autoplay are checked.

Earlier manual-only assertions in regression tests now check phone delivery
while preserving the source evidence assertions. This document supersedes the
manual-delivery and unplayable-variant statements in the earlier validation and
coverage handoff; those reports describe the original source-representation work.

Headless tests are not an Android device test or human audio/UX review. These
adaptations are included in v2.1.0; see its release notes for platform validation
and download details.
