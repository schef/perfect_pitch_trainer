"""Split course definitions and migrate legacy Tests banks to generation rules.

Input is a runtime definition snapshot, never saved user progress. Course
parameters and documentation are preserved; the three historical Tests banks
are replaced by equivalent selection rules.

Usage: python3 tools/split_curriculum.py SNAPSHOT OUTPUT_DIRECTORY
The output directory must not already contain index.json.
"""
import argparse
import json
from pathlib import Path

GENERATORS = ("formula", "mixed_pattern", "reference_pattern", "missing_tone", "meditation", "phone", "example_rule")
SOURCE_FIELDS = set("source_instructions correction completion implementation_decisions uncertainties info audience materials presentation response evidence prerequisites sourceInfo relationship skill app_adaptations source_sha256 instructions source_order source_practice_group variant name purpose source_lesson_id source_audio source_windows review_status actual_form phone_adaptation source_delivery_status".split())


def split(snapshot, destination):
    if (destination / "index.json").exists():
        raise ValueError("Refusing to overwrite an existing curriculum index")
    destination.mkdir(parents=True, exist_ok=True)
    index = {k: snapshot[k] for k in ("title", "description", "version") if k in snapshot}
    index.update(schema_version=1, masterclasses=[])
    for lesson in snapshot["masterclasses"]:
        name = f"class-{int(lesson['id']):02d}"
        document = {k: v for k, v in lesson.items() if k != "practices"}
        document.update(schema_version=1, entries=[], practices=[], listen=[], comments=[], settings=[])
        notes = {}
        for original in lesson["practices"]:
            if original.get("test_fixture"):
                continue
            practice = dict(original)
            if "practiceBatch" in practice:
                if int(lesson["id"]) != 0 or int(practice["id"]) not in (2, 3, 4):
                    raise ValueError("An unmigrated question bank needs explicit generation rules")
                practice.pop("practiceBatch")
                test_id = int(practice["id"])
                formula = {"pitch_classes": [0, 2, 4], "midi_min": 60, "midi_max": 64,
                           "selection": "single", "note_count": 1,
                           "presentation": "simultaneous", "response": "recall"}
                if test_id == 3:
                    formula.update(pitch_classes=[0, 2, 4, 5, 7, 9, 11], midi_max=76,
                                   selection="white_third", note_count=2, response="sing")
                elif test_id == 4:
                    formula.update(pitch_classes=[1, 3, 6, 8, 10], midi_max=70,
                                   cue_midi=[60, 64, 67], response="name")
                practice["example_rule"] = {"formula": formula}
                if test_id == 3:
                    practice["example_rule"]["answer_limit"] = 1
            # Classification is derived by the compatibility adapter, not duplicated.
            practice.pop("interaction_config", None)
            interaction = practice.pop("interaction_type", None)
            template = practice.pop("practiceType")
            source = {key: practice.pop(key) for key in list(practice) if key in SOURCE_FIELDS}
            if source:
                notes[str(int(practice["id"]))] = source
            practice["template"] = template
            if interaction:
                practice["type"] = interaction
            generator = {key: practice.pop(key) for key in GENERATORS if key in practice}
            if generator:
                # Some engines combine a pattern with a tone formula. Preserve both.
                practice["generation"] = generator
            section = {"PLAYER": "listen", "COMMENTS": "comments", "SETTINGS": "settings"}.get(template, "practices")
            document[section].append(practice)
            document["entries"].append({"section": section, "id": practice["id"]})
        document["source_notes"] = f"res://curriculum/notes/{name}.json"
        index["masterclasses"].append({"id": lesson["id"], "title": lesson["title"], "file": f"res://curriculum/lessons/{name}.json"})
        for relative, value in [(f"lessons/{name}.json", document), (f"notes/{name}.json", notes)]:
            path = destination / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(json.dumps(canonical_numbers(value), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (destination / "index.json").write_text(json.dumps(canonical_numbers(index), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def canonical_numbers(value):
    if isinstance(value, dict):
        return {key: canonical_numbers(item) for key, item in value.items()}
    if isinstance(value, list):
        return [canonical_numbers(item) for item in value]
    return int(value) if isinstance(value, float) and value.is_integer() else value


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("snapshot", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    split(json.loads(args.snapshot.read_text()), args.destination)
