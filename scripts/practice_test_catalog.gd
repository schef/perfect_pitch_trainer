extends RefCounted

const CONFIGURATION_FIELDS = ["practiceType", "maxHits", "formula", "example_rule", "session", "meditation", "mixed_pattern", "reference_pattern", "missing_tone", "semitone_assistance"]

static func apply(root: Dictionary, configurations_only: bool = false):
	var tests: Dictionary = {}
	for lesson in root.masterclasses:
		if int(lesson.id) == 0:
			tests = lesson
	if tests.is_empty():
		push_error("Missing Tests class")
		return
	for original in tests.practices:
		if original.practiceType not in ["MEDITATION", "PITCH_IDENTIFY_DRILL", "PITCH_NAMING_DRILL"] or original.has("info"):
			continue
		original.info = {"purpose": original.description, "source_audio": "Original app test example (not a course assignment)",
			"review_status": "app_test_example", "source_windows": [], "source_instructions": []}
	var definitions = JSON.parse_string(FileAccess.get_file_as_string("res://curriculum/interaction_tests.json"))
	# Additional configurations are exercised by automated tests, not duplicated
	# in the visible practice menu. Runtime calls use only the core fixtures.
	var fixtures = definitions.configurations if configurations_only else definitions.fixtures
	for fixture in fixtures:
		var practice = {"id": fixture.id, "title": fixture.title,
			"description": fixture.get("instructions", "Configuration example using the same engine as the course."),
			"practice_uid": "interaction-test-%02d" % int(fixture.id),
			"maxHits": 1, "optional": true, "test_fixture": true}
		if fixture.has("copy_configuration_from"):
			var original: Dictionary = {}
			for lesson in root.masterclasses:
				if int(lesson.id) == 0:
					continue
				for candidate in lesson.practices:
					if candidate.get("practice_uid", candidate.get("source_practice_id", "")) == fixture.copy_configuration_from:
						original = candidate
			if original.is_empty():
				push_error("Missing test configuration source: " + fixture.copy_configuration_from)
				continue
			for field in CONFIGURATION_FIELDS:
				if original.has(field):
					var value = original[field]
					practice[field] = value.duplicate(true) if value is Dictionary or value is Array else value
			practice.fixture_configuration_source = fixture.copy_configuration_from
		else:
			practice.practiceType = "PHONE_PRACTICE"
			practice.session = {"kind": "open", "target": 0, "assessment": "self_report"}
			practice.phone = {"pool": range(12), "count": 1, "low": 48, "high": 72,
				"presentation": "simultaneous", "instructions": fixture.instructions}
			practice.phone.merge(fixture.phone, true)
			if practice.phone.interaction in ["listening_judgment", "pitch_adjustment", "personal_association", "instrument_exploration"]:
				practice.practiceType = practice.phone.interaction.to_upper()
			if fixture.has("verification"):
				practice.verification = fixture.verification.duplicate(true)
		practice.info = {"purpose": practice.description, "source_audio": "Developer test fixture (not a course recording)",
			"review_status": "app_test_example", "source_windows": [],
			"source_instructions": [], "app_adaptations": ["Reusable interaction/configuration test. Not an additional source assignment."]}
		var duplicate = false
		for existing in tests.practices:
			if int(existing.id) == int(practice.id):
				duplicate = true
		if duplicate:
			push_error("Duplicate Tests ID: " + str(practice.id))
		else:
			tests.practices.append(practice)
			if configurations_only:
				var error = preload("res://scripts/practice_interaction.gd").bind(practice)
				if not error.is_empty():
					push_error(error)
