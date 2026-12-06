extends RefCounted

## Runtime-only views: source definitions and saved source verification are never
## rewritten to claim that a simplified activity implements a specialized task.
const CORE = {
	"meditation": "meditation", "pitch_extraction": "pitch_identify_drill",
	"pitch_naming": "pitch_naming_drill", "listening_judgment": "listening_judgment",
	"pitch_adjustment": "pitch_adjustment", "personal_association": "personal_association",
	"instrument_exploration": "instrument_exploration",
}
const BASIC = ["MEDITATION", "PITCH_IDENTIFY_DRILL", "PITCH_NAMING_DRILL", "LISTENING"]

static func needs_review(practice: Dictionary) -> bool:
	if practice.practiceType == "LISTENING":
		return false
	var type = practice.get("interaction_type", "")
	return type in ["meditation", "pitch_extraction", "pitch_naming"] and (practice.has("phone") or practice.practiceType not in BASIC)

static func scene_path(practice: Dictionary) -> String:
	if practice.practiceType == "LISTENING":
		return "res://scenes/practice_listening.tscn"
	return "res://scenes/practice_%s.tscn" % CORE[practice.interaction_type]

static func view(practice: Dictionary) -> Dictionary:
	var result = practice.duplicate(true)
	var rule = {}
	var explanation = "Uses the configured tones in the core %s template. Specialized controls and source verification need review; original instructions remain in Practice Info." % practice.interaction_type.replace("_", " ")
	if practice.has("phone"):
		var config = practice.phone.duplicate(true)
		result.source_phone_instructions = config.get("instructions", "")
		rule = {"kind": "notes", "config": config}
		if config.get("timing") == "continuous":
			explanation = "Normal naming at your own pace; no timer or automatic stream. Set the speed yourself."
		elif config.has("reference_cycle"):
			explanation = "Ordinary tone extraction; follow the source reference-cycle instructions manually. Automatic reference sequencing needs review."
		elif config.has("collections"):
			explanation = "Uses the configured starting collection. Separate-collection selection and verification need review."
		elif config.has("chord_qualities"):
			explanation = "Ordinary recall using the configured tone pool. Chord-quality and timbre selection need review."
		elif config.get("stimulus") == "note_sequence":
			explanation = "Imagine the displayed note sequence and Check it using the core meditation template. Specialized notation needs review."
		if config.has("spans") or config.has("min_span") or config.has("max_span"):
			explanation += " Interval/spacing constraints are not enforced by this simplified version."
		if config.get("semitone_help", false):
			explanation += " Semitone-assistance controls need review; this version uses ordinary unassisted naming."
	elif practice.has("missing_tone"):
		rule = {"kind": "missing", "config": practice.missing_tone.duplicate(true)}
		explanation = "Uses the existing missing-tone generator with the normal naming keyboard. Specialized presentation and verification need review."
	elif practice.has("meditation"):
		var targets = preload("res://scripts/meditation_plan.gd").build(practice.meditation)
		rule = {"kind": "notes", "config": {"exact_notes": targets, "count": 1}}
		explanation = "Recall individual notes from the guided plan at your own pace. The original guided sequence needs review."
	elif practice.has("mixed_pattern") or practice.has("reference_pattern"):
		var config = practice.get("mixed_pattern", practice.get("reference_pattern", {}))
		var pool: Array = []
		for field in ["pitch_classes", "white_pitch_classes", "black_pitch_classes"]:
			for pitch in config.get(field, []):
				if int(pitch) not in pool:
					pool.append(int(pitch))
		var starter_pool = pool.is_empty()
		if starter_pool:
			pool = range(12)
		rule = {"kind": "notes", "config": {"pool": pool, "low": config.get("midi_min", 48), "high": config.get("midi_max", 72), "count": 1}}
		explanation = "Ordinary single-tone naming; follow the original mixed/reference pattern manually. Automatic sequencing and whole-pattern verification need review."
		if starter_pool:
			explanation += " The full chromatic starter pool is an app simplification, not a resolved source collection."
	elif practice.has("formula"):
		rule = {"kind": "formula", "config": practice.formula.duplicate(true)}
		explanation = "Uses the original tone-generation formula in the core template. Spaced scheduling and persistent source verification need review."
	for field in ["phone", "formula", "example_rule", "meditation", "mixed_pattern", "reference_pattern", "missing_tone", "semitone_assistance"]:
		result.erase(field)
	result.core_review = explanation
	result.core_generation = rule
	result.description = "Needs review - simplified practice. " + explanation
	result.session = {"kind": "open", "target": 0}
	result.maxHits = 0
	result.practiceType = CORE[practice.interaction_type].to_upper()
	result.interaction_config = {"engine": "basic"}
	return result

static func generate(rule: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var config = rule.config
	if rule.kind == "formula":
		return preload("res://scripts/practice_formula.gd").generate(config, rng)
	if rule.kind == "missing":
		return preload("res://scripts/missing_tone_formula.gd").generate(config, rng)
	var pool: Array = config.get("exact_notes", []).duplicate()
	if pool.is_empty():
		var classes: Array = []
		for pitch in config.get("pool", range(12)):
			classes.append(int(pitch))
		for midi in range(int(config.get("low", 48)), int(config.get("high", 72)) + 1):
			if midi % 12 in classes:
				pool.append(midi)
	var notes: Array = []
	for i in mini(int(config.get("count", 1)), pool.size()):
		var index = rng.randi_range(0, pool.size() - 1)
		notes.append(int(pool[index]))
		pool.remove_at(index)
	var sequential = config.get("presentation", "simultaneous") == "sequential"
	if not sequential:
		notes.sort()
	var groups: Array = []
	var pitches: Array = []
	for midi in notes:
		var pitch = preload("res://scripts/practice_formula.gd").SPELLINGS[midi % 12]
		var octave = int(midi / 12) - 1
		pitch += "'".repeat(maxi(0, octave - 3)) if octave >= 3 else ",".repeat(3 - octave)
		if sequential:
			groups.append([pitch])
		else:
			pitches.append(pitch)
	if not sequential:
		groups.append(pitches)
	return {"question": groups, "anwser": groups.duplicate(true), "notes": notes}
