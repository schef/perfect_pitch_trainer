extends RefCounted

## The seven learner interactions. Musical material and sequencing are config,
## not new types. Legacy practiceType values remain save/renderer compatibility.
const MEDITATION = "meditation"
const EXTRACTION = "pitch_extraction"
const NAMING = "pitch_naming"
const JUDGMENT = "listening_judgment"
const ADJUSTMENT = "pitch_adjustment"
const ASSOCIATION = "personal_association"
const EXPLORATION = "instrument_exploration"
const LABELS = {
	MEDITATION: "Meditation / recall",
	EXTRACTION: "Pitch extraction / singing",
	NAMING: "Pitch naming",
	JUDGMENT: "Listening judgment",
	ADJUSTMENT: "Pitch adjustment",
	ASSOCIATION: "Personal association",
	EXPLORATION: "Instrument exploration",
}
const SUPPORT = ["PLAYER", "COMMENTS", "SETTINGS", "EXPERIMENTS"]
const LEGACY = {
	"MEDITATION": [MEDITATION, "basic"],
	"MEDITATION_GUIDE": [MEDITATION, "guided"],
	"SPACED_RECALL": [MEDITATION, "persistent_recall"],
	"PITCH_IDENTIFY_DRILL": [EXTRACTION, "basic"],
	"PITCH_NAMING_DRILL": [NAMING, "basic"],
	"MIXED_PATTERN": [NAMING, "mixed_pattern"],
	"REFERENCE_PATTERN": [NAMING, "reference_pattern"],
	"MISSING_TONE": [NAMING, "missing_tone"],
}
const ENGINES = {
	MEDITATION: {"basic": "meditation", "guided": "meditation_guide", "persistent_recall": "spaced_recall"},
	EXTRACTION: {"basic": "pitch_identify_drill"},
	NAMING: {"basic": "pitch_naming_drill", "mixed_pattern": "mixed_pattern", "reference_pattern": "reference_pattern", "missing_tone": "missing_tone"},
}

static func normalize_phone(config: Dictionary) -> Dictionary:
	# JSON numbers arrive as floats; Array membership is type-sensitive in
	# Godot. Normalize integral MIDI/configuration numbers at the boundary.
	var result: Dictionary = preload("res://scripts/verification_policy.gd").canonical_numbers(config)
	if not result.has("interaction"):
		# Migration of the previous catalog's delivery labels. No runtime engine
		# branches on these labels; each becomes an orthogonal option below.
		var mode = result.get("mode", "listen")
		result.interaction = MEDITATION
		match mode:
			"sing", "references": result.interaction = EXTRACTION
			"name", "neighbors", "diminished", "speed": result.interaction = NAMING
			"intonation": result.interaction = JUDGMENT
			"tune": result.interaction = ADJUSTMENT
			"colors": result.interaction = ASSOCIATION
			"freeplay": result.interaction = EXPLORATION
		if mode == "recall": result.silent_first = true
		if mode == "score":
			result.stimulus = "note_sequence"
			result.count = 4
			result.presentation = "sequential"
		if mode == "speed": result.timing = "continuous"
		if mode == "neighbors": result.semitone_help = true
		if mode == "diminished": result.collections = [[0, 3, 6, 9], [2, 5, 8, 11], [1, 4, 7, 10]]
		if mode == "references": result.reference_cycle = {"notes": [45, 50], "gap": 1}
		if mode == "chords": result.chord_qualities = {"Major": [0, 4, 7], "Minor": [0, 3, 7], "Dominant seventh": [0, 4, 7, 10], "Diminished seventh": [0, 3, 6, 9], "Fourth": [0, 5]}
		if mode == "timbre": result.choose_timbre = true
		if mode == "tune": result.target_midi = 45
		if mode == "intonation": result.target_midi = 69
		if mode == "colors": result.occurrences = range(60, 73)
	result.erase("mode")
	return result

static func bind(practice: Dictionary) -> String:
	if practice.practiceType in SUPPORT:
		return ""
	if practice.has("phone"):
		practice.phone = normalize_phone(practice.phone)
		practice.interaction_type = practice.phone.interaction
		practice.interaction_config = {"engine": "phone"}
	elif LEGACY.has(practice.practiceType):
		practice.interaction_type = LEGACY[practice.practiceType][0]
		practice.interaction_config = {"engine": LEGACY[practice.practiceType][1]}
	else:
		return "Unmapped practice: " + str(practice.practiceType)
	return validate(practice)

static func validate(practice: Dictionary) -> String:
	var type = practice.get("interaction_type", "")
	if not LABELS.has(type):
		return "Unknown interaction: " + str(type)
	var engine = practice.get("interaction_config", {}).get("engine", "")
	if engine == "phone":
		var config = practice.get("phone", {})
		if config.get("interaction") != type or config.has("mode"):
			return "Phone configuration must declare one of the seven interactions, not a delivery mode"
		if config.get("pool", []).is_empty():
			return "A nonempty tone collection is required"
		var seen = []
		for pitch in config.pool:
			if not (pitch is int or pitch is float) or int(pitch) != pitch or pitch < 0 or pitch > 11 or pitch in seen:
				return "Pitch classes must be distinct integers 0..11"
			seen.append(pitch)
		if config.get("count", 1) < 1 or config.get("count", 1) > 5:
			return "Phone example size must be 1..5"
		if config.get("low", 48) < 0 or config.get("high", 72) > 127 or config.get("low", 48) > config.get("high", 72):
			return "Invalid MIDI register"
		if config.get("presentation", "simultaneous") not in ["simultaneous", "sequential"]:
			return "Unknown presentation"
		if config.get("timing", "manual") not in ["manual", "continuous"]:
			return "Unknown timing policy"
		if config.get("timing", "manual") == "continuous" and (type != NAMING or config.get("count", 1) != 1):
			return "Continuous recognition currently expects single-tone naming"
		if config.has("reference_cycle") and (type != EXTRACTION or config.get("count") != 2):
			return "The reference-pair generator needs two extracted tones"
		if type == ASSOCIATION and config.get("occurrences", []).is_empty():
			return "Association requires explicit tone occurrences"
		if type in [ADJUSTMENT, JUDGMENT] and not config.has("target_midi"):
			return "A comparison/adjustment target is required"
		if config.get("silent_first", false) and type != MEDITATION:
			return "Silent-first presentation belongs to known-target meditation/recall"
		var policy = preload("res://scripts/verification_policy.gd").for_practice(practice)
		if policy.get("kind") == "consecutive" and (int(policy.get("target", 0)) < 1 or int(policy.get("rounds", 0)) < 1):
			return "Verification requires an explicit positive target and round count"
		return ""
	if not ENGINES.get(type, {}).has(engine):
		return "Unsupported interaction configuration: %s / %s" % [type, engine]
	return ""

static func scene_path(practice: Dictionary) -> String:
	if practice.practiceType in SUPPORT:
		return "res://scenes/practice_%s.tscn" % practice.practiceType.to_lower()
	var error = validate(practice)
	if not error.is_empty():
		push_error(error)
		return ""
	return preload("res://scripts/core_practice_adapter.gd").scene_path(practice)

# Retained only to regression-test the archived specialized implementations.
# Normal application navigation must use scene_path above.
static func legacy_scene_path(practice: Dictionary) -> String:
	if practice.practiceType in SUPPORT:
		return "res://scenes/practice_%s.tscn" % practice.practiceType.to_lower()
	var error = validate(practice)
	if not error.is_empty():
		push_error(error)
		return ""
	var engine = practice.interaction_config.engine
	if engine == "phone":
		return "res://scenes/practice_phone_practice.tscn"
	return "res://scenes/practice_%s.tscn" % ENGINES[practice.interaction_type][engine]

static func apply(root: Dictionary):
	for lesson in root.masterclasses:
		for practice in lesson.practices:
			var error = bind(practice)
			if not error.is_empty():
				push_error("%s / %s: %s" % [lesson.id, practice.id, error])
