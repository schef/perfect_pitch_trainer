extends RefCounted

const GENERATORS = ["formula", "mixed_pattern", "reference_pattern", "missing_tone", "meditation", "phone", "example_rule"]

## Explicit JSON definitions adapted to existing exercise engines/save keys.
## Source notes are separate on disk but hydrated once for existing Info screens.
static func read_object(path: String) -> Dictionary:
	if not path.begins_with("res://curriculum/") or ".." in path or not FileAccess.file_exists(path):
		push_error("Invalid curriculum resource: " + path)
		return {}
	var parser = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		push_error("Invalid curriculum JSON: " + path)
		return {}
	return parser.data

static func load_root() -> Dictionary:
	var index = read_object("res://curriculum/index.json")
	if index.get("schema_version") != 1:
		push_error("Unsupported curriculum schema")
		return {}
	var result = index.duplicate(true)
	result.masterclasses = []
	var lesson_ids = {}
	for reference in index.masterclasses:
		var lesson = read_object(reference.file)
		if lesson.get("schema_version") != 1 or lesson.get("id") != reference.id or lesson_ids.has(reference.id):
			push_error("Invalid or duplicate masterclass: " + str(reference.id))
			return {}
		lesson_ids[reference.id] = true
		var notes = read_object(lesson.source_notes)
		var definitions = {}
		for section in ["listen", "comments", "settings", "practices"]:
			for definition in lesson[section]:
				if definitions.has(definition.id):
					push_error("Duplicate practice ID in " + str(reference.id))
					return {}
				var practice = definition.duplicate(true)
				if practice.has("practiceBatch"):
					push_error("Question banks are not supported; declare generation rules")
					return {}
				practice.practiceType = practice.template
				practice.erase("template")
				practice.erase("type")
				for field in practice.get("generation", {}):
					if field not in GENERATORS or not practice.generation[field] is Dictionary:
						push_error("Unknown or invalid generation rule: " + str(field))
						return {}
					practice[field] = practice.generation[field]
				practice.erase("generation")
				if practice.has("phone") and not practice.has("verification"):
					push_error("Course phone interactions require an explicit verification policy")
					return {}
				practice.merge(notes.get(str(int(practice.id)), {}), false)
				var interaction = preload("res://scripts/practice_interaction.gd")
				var error = interaction.bind(practice)
				if not error.is_empty() or definition.get("type", "") != practice.get("interaction_type", ""):
					push_error("Invalid practice type/configuration: " + str(practice.id) + " " + error)
					return {}
				definitions[practice.id] = {"section": section, "practice": practice}
		var ordered = []
		for entry in lesson.entries:
			if not definitions.has(entry.id) or definitions[entry.id].section != entry.section:
				push_error("Invalid curriculum menu entry")
				return {}
			ordered.append(definitions[entry.id].practice)
			definitions.erase(entry.id)
		if not definitions.is_empty():
			push_error("Unlisted curriculum definitions")
			return {}
		for field in ["listen", "comments", "settings", "entries", "source_notes", "schema_version"]:
			lesson.erase(field)
		lesson.practices = ordered
		result.masterclasses.append(lesson)
	return result
