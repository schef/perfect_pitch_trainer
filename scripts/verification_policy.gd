extends RefCounted

## Separate from interaction and generation. Never turn an attempt into a round.
static func for_practice(practice: Dictionary) -> Dictionary:
	if not practice.has("phone"):
		return practice.get("session", {}).duplicate(true)
	if practice.has("verification"):
		return practice.verification.duplicate(true)
	# Developer fixtures without a quota are open. Course definitions explicitly
	# declare verification; never infer it from source IDs or documentation text.
	return {"kind": "open", "target": 0, "rounds": 0,
		"basis": "No resolved numerical verification requirement", "completion_kind": null}

static func configuration_key(profile: Dictionary, policy: Dictionary) -> String:
	# Presentation, selection and response settings define a verification task.
	# Cosmetic instructions, timbre availability and options visibility do not.
	var fields = ["interaction", "pool", "count", "low", "high", "presentation", "exact_notes", "spans", "min_span", "max_span", "silent_first", "stimulus", "reference_cycle", "timing", "duration", "target_midi"]
	var values: Array = []
	for field in fields:
		var value = profile.get(field)
		if field == "pool" and value is Array:
			value = value.duplicate()
			value.sort()
		values.append(value)
	values.append([policy.get("kind"), policy.get("target"), policy.get("rounds")])
	return JSON.stringify(canonical_numbers(values)).sha256_text()

static func canonical_numbers(value: Variant) -> Variant:
	if value is float and value == int(value):
		return int(value)
	if value is Array:
		var result: Array = []
		for item in value:
			result.append(canonical_numbers(item))
		return result
	if value is Dictionary:
		var result: Dictionary = {}
		var keys = value.keys()
		keys.sort()
		for key in keys:
			result[key] = canonical_numbers(value[key])
		return result
	return value

static func advance(state: Dictionary, result: String, policy: Dictionary) -> Dictionary:
	var updated = state.duplicate(true)
	if policy.get("kind") != "consecutive":
		return updated
	var target = int(policy.target)
	var rounds = int(policy.rounds)
	var passed = int(updated.get("rounds_completed", 0))
	if passed >= rounds:
		return updated
	var streak = int(updated.get("streak", 0))
	if result in ["incorrect", "self_needs_work"]:
		streak = 0
	elif result in ["correct", "self_correct"]:
		streak += 1
	# Assisted examples never earn verification credit. Completed rounds are
	# retained; errors reset the current round, matching existing app policy.
	if streak >= target:
		passed += 1
		streak = 0
	updated.streak = streak
	updated.rounds_completed = passed
	return updated

static func passed(state: Dictionary, policy: Dictionary) -> bool:
	return policy.get("kind") == "consecutive" and int(state.get("rounds_completed", 0)) >= int(policy.rounds)

static func text(state: Dictionary, policy: Dictionary) -> String:
	if policy.get("kind") != "consecutive":
		return "Open practice - no numerical verification round prescribed"
	if passed(state, policy):
		return "%d/%d verification rounds passed" % [policy.rounds, policy.rounds]
	return "Verification round %d/%d - %d/%d consecutive correct" % [int(state.get("rounds_completed", 0)) + 1, policy.rounds, int(state.get("streak", 0)), policy.target]
