extends RefCounted

## The seven learner interactions. Musical material and sequencing are config,
## not new types. Source practiceType values retain original rule categories;
## only the core adapter selects actual application scenes.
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
const SOURCE_TYPES = {
	"MEDITATION": [MEDITATION, "basic"],
	"LISTENING": [MEDITATION, "listening"],
	"MEDITATION_GUIDE": [MEDITATION, "guided"],
	"SPACED_RECALL": [MEDITATION, "persistent_recall"],
	"PITCH_IDENTIFY_DRILL": [EXTRACTION, "basic"],
	"PITCH_NAMING_DRILL": [NAMING, "basic"],
	"MIXED_PATTERN": [NAMING, "mixed_pattern"],
	"REFERENCE_PATTERN": [NAMING, "reference_pattern"],
	"MISSING_TONE": [NAMING, "missing_tone"],
}
const CONFIGURATION_KINDS = {
	MEDITATION: ["basic", "listening", "guided", "persistent_recall"],
	EXTRACTION: ["basic"],
	NAMING: ["basic", "mixed_pattern", "reference_pattern", "missing_tone"],
}

static func normalize_phone(config: Dictionary) -> Dictionary:
	# JSON numbers arrive as floats; Array membership is type-sensitive in
	# Godot. Normalize integral MIDI/configuration numbers at the boundary.
	return preload("res://scripts/verification_policy.gd").canonical_numbers(config)

static func bind(practice: Dictionary) -> String:
	if practice.practiceType in SUPPORT:
		return ""
	if practice.practiceType == "LISTENING":
		if practice.has("phone"):
			practice.phone = normalize_phone(practice.phone) # Retained archival configuration.
		practice.interaction_type = MEDITATION
		practice.interaction_config = {"engine": "listening"}
	elif practice.has("phone"):
		practice.phone = normalize_phone(practice.phone)
		if not practice.phone.has("interaction"):
			return "Configuration must declare its interaction explicitly"
		if practice.practiceType in ["LISTENING_JUDGMENT", "PITCH_ADJUSTMENT", "PERSONAL_ASSOCIATION", "INSTRUMENT_EXPLORATION"] and practice.practiceType.to_lower() != practice.phone.interaction:
			return "Dedicated template does not match its interaction configuration"
		practice.interaction_type = practice.phone.interaction
		practice.interaction_config = {"engine": "phone"}
	elif SOURCE_TYPES.has(practice.practiceType):
		practice.interaction_type = SOURCE_TYPES[practice.practiceType][0]
		practice.interaction_config = {"engine": SOURCE_TYPES[practice.practiceType][1]}
	else:
		return "Unmapped practice: " + str(practice.practiceType)
	return validate(practice)

static func validate(practice: Dictionary) -> String:
	var type = practice.get("interaction_type", "")
	if not LABELS.has(type):
		return "Unknown interaction: " + str(type)
	var engine = practice.get("interaction_config", {}).get("engine", "")
	if engine == "listening":
		var controls = practice.get("controls", {})
		if practice.practiceType != "LISTENING" or type != MEDITATION or controls.get("mode") != "listen_only":
			return "Listening requires its dedicated template and playback controls"
		var tones = controls.get("tones", [])
		var bounds = controls.get("octave_range", [0, 0])
		if not tones is Array or tones.is_empty() or not bounds is Array or bounds.size() != 2:
			return "Listening needs tones and a valid octave range"
		for bound in bounds:
			if not (bound is int or bound is float) or int(bound) != bound:
				return "Octave offsets must be integers"
		if bounds[0] > 0 or bounds[1] < 0:
			return "Octave range must contain the initial register"
		for tone in tones:
			if not tone is Dictionary or str(tone.get("label", "")).is_empty():
				return "Listening buttons require labels"
			var notes = tone.get("notes", [tone.get("midi")])
			if not notes is Array or notes.is_empty():
				return "Listening buttons require pitches"
			for midi in notes:
				if not (midi is int or midi is float) or int(midi) != midi or midi + bounds[0] * 12 < 0 or midi + bounds[1] * 12 > 127:
					return "Listening pitch/octave range exceeds MIDI bounds"
		return ""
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
	if engine not in CONFIGURATION_KINDS.get(type, []):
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

static func apply(root: Dictionary):
	for lesson in root.masterclasses:
		for practice in lesson.practices:
			var error = bind(practice)
			if not error.is_empty():
				push_error("%s / %s: %s" % [lesson.id, practice.id, error])
