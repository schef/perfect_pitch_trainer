import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


def module(name):
    spec = importlib.util.spec_from_file_location(name, ROOT / "tools" / (name + ".py"))
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


SPLIT = module("split_curriculum")
AUDIT = module("audit_curriculum")


class CurriculumFormatTests(unittest.TestCase):
    def test_float_id_notes_round_trip(self):
        practice = {"id": 2.0, "title": "Example", "practiceType": "MEDITATION",
                    "formula": {"note_count": 1.0}, "info": {"purpose": "Keep this"},
                    "completion": {"kind": "unresolved"}, "practice_uid": "stable"}
        snapshot = {"title": "App", "masterclasses": [
            {"id": 1.0, "title": "Lesson", "description": "Summary", "practices": [practice]}]}
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            SPLIT.split(snapshot, root / "curriculum")
            self.assertEqual(AUDIT.load_lessons(root)[0]["practices"], [practice])
            with self.assertRaises(ValueError):
                SPLIT.split(snapshot, root / "curriculum")

    def test_all_live_definitions_are_rules_not_banks(self):
        lessons = AUDIT.load_lessons(ROOT)
        self.assertEqual(len(lessons), 26)
        self.assertEqual(sum(len(lesson["practices"]) for lesson in lessons), 449)
        for lesson in lessons:
            for practice in lesson["practices"]:
                self.assertNotIn("practiceBatch", practice)

    def test_source_notes_are_separate(self):
        for path in (ROOT / "curriculum/lessons").glob("*.json"):
            lesson = json.loads(path.read_text())
            self.assertEqual(lesson["schema_version"], 1)
            for section in ("practices", "listen", "comments", "settings"):
                for practice in lesson[section]:
                    self.assertTrue(SPLIT.SOURCE_FIELDS.isdisjoint(practice))
                    self.assertIn("template", practice)
                    generation = practice.get("generation", {})
                    self.assertTrue(set(generation).issubset(SPLIT.GENERATORS))
                    if "phone" in generation:
                        self.assertIn("verification", practice)
                        self.assertEqual(practice["type"], generation["phone"]["interaction"])

    def test_unknown_question_bank_requires_explicit_rules(self):
        snapshot = {"masterclasses": [{"id": 1, "title": "Lesson", "practices": [
            {"id": 2, "practiceType": "MEDITATION", "practiceBatch": []}]}]}
        with tempfile.TemporaryDirectory() as directory:
            with self.assertRaises(ValueError):
                SPLIT.split(snapshot, Path(directory))


if __name__ == "__main__":
    unittest.main()
