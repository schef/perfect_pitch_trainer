"""Run with: python3 -m unittest discover -s tests -p 'test_curriculum_audit.py'."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location("audit", Path(__file__).resolve().parents[1] / "tools/audit_curriculum.py")
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class CurriculumAuditTests(unittest.TestCase):
    def test_inventory_and_mapping(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "sources/specifications").mkdir(parents=True)
            (root / "sources/specifications/class.json").write_text(json.dumps({
                "practices": [{"id": "mapped"}, {"id": "missing"}]}))
            (root / "masterclasses.json").write_text(json.dumps({"masterclasses": [
                {"id": 1, "practices": [
                    {"id": 0, "practiceType": "PITCH_NAMING_DRILL", "source_practice_id": "mapped", "formula": {}},
                    {"id": 1, "practiceType": "PITCH_NAMING_DRILL", "source_practice_id": "unknown", "practiceBatch": []},
                    {"id": 2, "practiceType": "COMMENTS"}]}]}))
            result = MODULE.audit(root, root)
            self.assertEqual(result["missing_source_assignments"], ["missing"])
            self.assertEqual(result["unknown_source_ids"], ["unknown"])
            self.assertEqual(result["stored_entries"], 3)
            self.assertEqual(result["generator_fields"], {"formula": 1})
            self.assertEqual(len(result["precomputed_batches"]), 1)
            self.assertEqual(len(result["without_source_id"]), 1)

    def test_resource_escape_rejected(self):
        for resource in ["other.json", "res://curriculum/../../outside.json"]:
            with self.assertRaises(ValueError):
                MODULE.resource_path(Path.cwd(), resource)

    def test_external_lessons_and_supplements(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "curriculum").mkdir()
            (root / "masterclasses.json").write_text(json.dumps({
                "masterclasses": [],
                "external_masterclasses": ["res://curriculum/lesson.json"],
                "external_practice_supplements": ["res://curriculum/extra.json"]}))
            (root / "curriculum/lesson.json").write_text(json.dumps({"id": 1, "practices": [{"id": 0}]}))
            extra = root / "curriculum/extra.json"
            extra.write_text(json.dumps({"extensions": [{"masterclass_id": 1, "practices": [{"id": 1}]}]}))
            self.assertEqual(len(MODULE.load_lessons(root)[0]["practices"]), 2)
            extra.write_text(json.dumps({"extensions": [{"masterclass_id": 1, "practices": [{"id": 0}]}]}))
            with self.assertRaisesRegex(ValueError, "Duplicate practice ID"):
                MODULE.load_lessons(root)

    def test_existing_definitions_have_unique_local_ids(self):
        self.assertTrue(MODULE.load_lessons(Path(__file__).resolve().parents[1]))


if __name__ == "__main__":
    unittest.main()
