"""Read-only inventory for the definition-driven curriculum migration.

This audits stored definitions, not the additional runtime Tests fixtures or
derived renderer classifications. It does not certify source interpretation.
"""
import argparse
from collections import Counter, defaultdict
import json
from pathlib import Path


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def resource_path(root, resource):
    if not resource.startswith("res://curriculum/"):
        raise ValueError(f"Unsupported curriculum resource: {resource}")
    path = (root / resource.removeprefix("res://")).resolve()
    if not path.is_relative_to((root / "curriculum").resolve()):
        raise ValueError(f"Resource escapes curriculum: {resource}")
    return path


def load_lessons(root):
    if (root / "curriculum/index.json").exists():
        return load_split_lessons(root)
    index = read_json(root / "masterclasses.json")
    lessons = index["masterclasses"]
    for resource in index.get("external_masterclasses", []):
        lessons.append(read_json(resource_path(root, resource)))
    by_id = {}
    for lesson in lessons:
        if lesson["id"] in by_id:
            raise ValueError(f"Duplicate masterclass ID: {lesson['id']}")
        by_id[lesson["id"]] = lesson
    for resource in index.get("external_practice_supplements", []):
        for extension in read_json(resource_path(root, resource))["extensions"]:
            by_id[extension["masterclass_id"]]["practices"].extend(extension["practices"])
    for lesson in lessons:
        ids = [practice["id"] for practice in lesson["practices"]]
        if len(ids) != len(set(ids)):
            raise ValueError(f"Duplicate practice ID in class {lesson['id']}")
    return lessons


def load_split_lessons(root):
    index = read_json(root / "curriculum/index.json")
    if index.get("schema_version") != 1:
        raise ValueError("Unsupported curriculum schema")
    lessons = []
    seen = set()
    for reference in index["masterclasses"]:
        lesson = read_json(resource_path(root, reference["file"]))
        if lesson["id"] != reference["id"] or lesson["id"] in seen:
            raise ValueError("Invalid or duplicate masterclass ID")
        seen.add(lesson["id"])
        notes = read_json(resource_path(root, lesson["source_notes"]))
        definitions = {}
        for section in ("listen", "comments", "settings", "practices"):
            for definition in lesson[section]:
                practice = dict(definition)
                if practice["id"] in definitions:
                    raise ValueError("Duplicate practice ID")
                practice["practiceType"] = practice.pop("template")
                practice.pop("type", None)
                practice.update(practice.pop("generation", {}))
                for key, value in notes.get(str(practice["id"]), {}).items():
                    practice.setdefault(key, value)
                definitions[practice["id"]] = (section, practice)
        ordered = []
        for entry in lesson["entries"]:
            section, practice = definitions.pop(entry["id"])
            if section != entry["section"]:
                raise ValueError("Wrong menu section")
            ordered.append(practice)
        if definitions:
            raise ValueError("Unlisted definitions")
        lesson["practices"] = ordered
        lessons.append(lesson)
    return lessons


def audit(root, source):
    assignments = {}
    for path in sorted((source / "sources/specifications").glob("*.json")):
        for practice in read_json(path).get("practices", []):
            uid = practice["id"]
            if uid in assignments:
                raise ValueError(f"Duplicate source assignment: {uid}")
            assignments[uid] = practice
    if not assignments:
        raise ValueError("No source assignments found")
    mapping = defaultdict(list)
    types = Counter()
    generators = Counter()
    batches = []
    unmapped = []
    entries = 0
    for lesson in load_lessons(root):
        for practice in lesson["practices"]:
            entries += 1
            types[practice["practiceType"]] += 1
            ref = {"masterclass_id": lesson["id"], "practice_id": practice["id"],
                   "practice_uid": practice.get("practice_uid"), "type": practice["practiceType"]}
            source_id = practice.get("source_practice_id")
            if source_id:
                mapping[source_id].append(ref)
            else:
                unmapped.append(ref)
            for key in ("formula", "mixed_pattern", "reference_pattern", "missing_tone", "meditation", "phone", "example_rule"):
                if key in practice:
                    generators[key] += 1
            if "practiceBatch" in practice:
                batches.append(ref)
    return {
        "scope": "Stored definitions before runtime overlays; mapping is not semantic verification",
        "index_bytes": (root / ("curriculum/index.json" if (root / "curriculum/index.json").exists() else "masterclasses.json")).stat().st_size,
        "source_assignments": len(assignments),
        "stored_entries": entries,
        "stored_screen_types": dict(sorted(types.items())),
        "generator_fields": dict(sorted(generators.items())),
        "precomputed_batches": batches,
        "without_source_id": unmapped,
        "missing_source_assignments": sorted(set(assignments) - set(mapping)),
        "unknown_source_ids": sorted(set(mapping) - set(assignments)),
        "source_mapping": dict(sorted(mapping.items())),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--trainer", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--source", type=Path, required=True)
    args = parser.parse_args()
    print(json.dumps(audit(args.trainer, args.source), indent=2))


if __name__ == "__main__":
    main()
