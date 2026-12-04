extends Node

const VERSION = "2.3.1"

var root
var rng
var masterclass_index = -1
var practice_index = -1
const FILE_PATH = "user://perfectpitchtrainer.data"
var file_data = {}
var practice_owners = {}
var phone_progress_persistence = true
# Session-only navigation state, separate from saved practice progress.
var menu_scroll_positions: Dictionary = {}
var scene_change_pending := false
var core_view: Dictionary = {}
var core_view_owner: Node
var core_view_selection := Vector2i(-1, -1)

func begin_core_practice(screen: Node):
	if practice_index < 0 or masterclass_index < 0:
		return
	var source = get_masterclass().practices[practice_index]
	var adapter = preload("res://scripts/core_practice_adapter.gd")
	if not adapter.needs_review(source) or screen.scene_file_path != adapter.scene_path(source):
		return
	core_view = adapter.view(source)
	core_view_owner = screen
	core_view_selection = Vector2i(masterclass_index, practice_index)

func end_core_practice(screen: Node):
	if core_view_owner == screen:
		core_view = {}
		core_view_owner = null
		core_view_selection = Vector2i(-1, -1)

func has_core_view() -> bool:
	return not core_view.is_empty() and is_instance_valid(core_view_owner) and core_view_selection == Vector2i(masterclass_index, practice_index)

func core_progress_key() -> String:
	return "%d:%d:core-review-v1" % [int(get_masterclass().id), int(core_view.id)]

# SceneTree.change_scene_to_file removes the old scene immediately but adds its
# replacement later. Keep the old scene attached until one deferred operation
# can remove it and initialize the replacement without a render between them.
func change_scene_to_file(path: String) -> Error:
	if scene_change_pending:
		return ERR_BUSY
	var packed = load(path) as PackedScene
	if packed == null:
		return ERR_CANT_OPEN
	scene_change_pending = true
	var current = get_tree().current_scene
	_finish_scene_change.call_deferred(packed, current.get_instance_id() if current != null else 0)
	return OK

func _finish_scene_change(packed: PackedScene, previous_id: int):
	var tree = get_tree()
	var previous = tree.current_scene
	var current_id = previous.get_instance_id() if previous != null else 0
	if current_id != previous_id:
		scene_change_pending = false
		return
	var next = packed.instantiate()
	if next == null:
		scene_change_pending = false
		return
	# Exit cleanup (scroll capture and notes-off) must precede the new _ready,
	# and the old controls must not be found by the new screen's label lookups.
	if previous != null:
		tree.root.remove_child(previous)
		previous.queue_free()
	tree.root.add_child(next)
	tree.current_scene = next
	scene_change_pending = false
	tree.scene_changed.emit()

var color_finished = Color("578754")

func load_root():
	root = preload("res://scripts/curriculum_loader.gd").load_root()
	preload("res://scripts/practice_test_catalog.gd").apply(root)
	preload("res://scripts/practice_interaction.gd").apply(root)
	# Source metadata is substantial; avoid repeated deep-dictionary comparisons
	# across the full course when reading/writing formula progress.
	practice_owners.clear()
	for lesson in root.masterclasses:
		for practice in lesson.practices:
			var uid = practice.get("practice_uid", practice.get("source_practice_id", ""))
			if not str(uid).is_empty():
				practice_owners[uid] = int(lesson.id)
	
func load_rng():
	rng = RandomNumberGenerator.new()
	rng.randomize()
		
func _ready():
	# Handle Android Back ourselves instead of letting SceneTree exit immediately.
	get_tree().quit_on_go_back = false
	load_root()
	load_rng()
	load_file()

func _notification(what):
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		navigate_back()

func navigate_back():
	if scene_change_pending:
		return
	var scene = get_tree().current_scene
	if scene != null and scene.has_method("navigate_back"):
		scene.navigate_back()
	else:
		# The splash screen has no parent menu.
		get_tree().quit()
	
func get_root():
	return root
	
func get_masterclass():
	return get_root()["masterclasses"][masterclass_index]

func get_practice():
	if has_core_view():
		return core_view
	return get_masterclass()["practices"][practice_index]

func get_self():
	if (masterclass_index != -1 and practice_index != -1):
		return get_practice()
	elif (masterclass_index != -1 and practice_index == -1):
		return get_masterclass()
	else:
		return get_root()

func get_field(field):
	return get_self()[field]

func get_field_from_object(object, field):
	return object[field]
		
func get_title():
	return get_field("title")

func get_description():
	return get_field("description")
	
func get_masterclasses():
	return get_field("masterclasses")

func get_practices():
	return get_field("practices")

func get_masterclass_index():
	return masterclass_index

func set_masterclass_index(index: int):
	masterclass_index = index
	
func reset_masterclass_index():
	masterclass_index = -1
	
func set_practice_index(index: int):
	practice_index = index
	
func get_practice_index():
	return practice_index

func reset_practice_index():
	practice_index = -1

func get_random_number_in_range(minNum: int, maxNum: int):
	return rng.randi_range(minNum, maxNum)

func get_random_practice_batch():
	if get_practice().has("core_generation"):
		return preload("res://scripts/core_practice_adapter.gd").generate(get_practice().core_generation, rng)
	if get_practice().has("example_rule"):
		var rule = get_field("example_rule")
		var generated = preload("res://scripts/practice_formula.gd").generate(rule.formula, rng)
		if rule.has("answer_limit") and generated.has("anwser"):
			generated.anwser = [generated.anwser[0].slice(0, int(rule.answer_limit))]
		return generated
	if get_practice().has("formula"):
		return preload("res://scripts/practice_formula.gd").generate(get_field("formula"), rng)
	push_error("Practice has no runtime question generator")
	return {}

func get_flat_pitch_list(pitch_list):
	var flat_list = []
	for list in pitch_list:
		for l in list:
			flat_list.append(PitchParser.getPitchBase(l))
	return flat_list

func save_file():
	var error = preload("res://scripts/progress_file.gd").write(FILE_PATH, file_data)
	if error != OK:
		push_error("Could not save progress: %s" % error)

func load_file():
	file_data = preload("res://scripts/progress_file.gd").read(FILE_PATH)

func set_score(score: int, familiarity_confirmed: bool = false, persist: bool = true):
	if has_core_view():
		if not file_data.has("review_practice_progress"):
			file_data.review_practice_progress = {}
		file_data.review_practice_progress[core_progress_key()] = score
		if persist:
			save_file()
		return
	var masterclass_id = get_masterclass()["id"]
	var practice_id = get_practice()["id"]
	if get_practice().has("formula"):
		if not file_data.has("formula_progress"):
			file_data["formula_progress"] = {}
		file_data["formula_progress"][formula_progress_key(get_practice())] = score
		if get_practice().get("session", {}).get("requires_familiarity", false):
			if not file_data.has("formula_familiarity"):
				file_data["formula_familiarity"] = {}
			file_data["formula_familiarity"][formula_progress_key(get_practice())] = familiarity_confirmed
		if persist:
			save_file()
		return
	if (!file_data.has(masterclass_id)):
		file_data[masterclass_id] = {}
	file_data[masterclass_id][practice_id] = score
	if persist:
		save_file()

func get_score(masterclass_id, practice_id):
	if has_core_view() and get_masterclass().id == masterclass_id and core_view.id == practice_id:
		return file_data.get("review_practice_progress", {}).get(core_progress_key(), 0)
	var practice = get_practice_by_id(masterclass_id, practice_id)
	if practice.has("formula"):
		return file_data.get("formula_progress", {}).get(formula_progress_key(practice), 0)
	if (!file_data.has(masterclass_id)):
		return 0
	if (!file_data[masterclass_id].has(practice_id)):
		return 0
	else:
		return file_data[masterclass_id][practice_id]

func get_masterclass_by_id(masterclass_id) -> Variant:
	for masterclass in get_root()["masterclasses"]:
		if masterclass["id"] == masterclass_id:
			return masterclass
	return null
	
func get_practice_by_id(masterclass_id, practice_id) -> Variant:
	for practice in get_masterclass_by_id(masterclass_id)["practices"]:
		if practice["id"] == practice_id:
			return practice
	return null

func is_practice_finished(masterclass_id, practice_id):
	var practice = get_practice_by_id(masterclass_id, practice_id)
	if has_core_view() and get_masterclass().id == masterclass_id and core_view.id == practice_id:
		return false # Simplified participation is not original source verification.
	if practice.has("phone"):
		var policy = preload("res://scripts/verification_policy.gd").for_practice(practice)
		if policy.get("kind") == "consecutive":
			var state = get_phone_verification_state(practice, practice.phone, policy)
			return preload("res://scripts/verification_policy.gd").passed(state, policy)
		return file_data.get("phone_progress", {}).get(phone_progress_key(practice), {}).get("attempts", 0) > 0
	if practice.get("implementation_status", "") == "deferred":
		return false
	if practice.has("session") and practice.session.kind == "open":
		return get_score(masterclass_id, practice_id) >= 1
	if practice.has("session") and practice.session.kind == "consecutive":
		var numerical_pass = get_score(masterclass_id, practice_id) >= practice.session.target * practice.session.get("rounds", 1)
		var familiarity = not practice.session.get("requires_familiarity", false) or file_data.get("formula_familiarity", {}).get(formula_progress_key(practice), false)
		return numerical_pass and familiarity
	if practice.has("session") and practice.session.kind == "patterns":
		return get_score(masterclass_id, practice_id) >= practice.session.patterns_per_round * practice.session.rounds
	var max_hits = get_practice_by_id(masterclass_id, practice_id)["maxHits"]
	var score = Global.get_score(masterclass_id, practice_id)
	if (score >= max_hits):
		return true
	return false

func phone_progress_key(practice: Dictionary) -> String:
	return "%s:%s:phone-v1" % [get_masterclass_id_for_practice(practice), practice.id]

func get_phone_verification_state(practice: Dictionary, profile: Dictionary, policy: Dictionary) -> Dictionary:
	var key = preload("res://scripts/verification_policy.gd").configuration_key(profile, policy)
	return file_data.get("phone_progress", {}).get(phone_progress_key(practice), {}).get("verification", {}).get(key, {})

func record_phone_attempt(result: String, details: Dictionary = {}, persist: bool = true, profile: Dictionary = {}):
	if not file_data.has("phone_progress"):
		file_data.phone_progress = {}
	var key = phone_progress_key(get_practice())
	var progress = file_data.phone_progress.get(key, {"attempts": 0, "correct": 0, "history": [], "colors": {}})
	progress.attempts += 1
	if result == "correct":
		progress.correct += 1
	progress.history.append({"result": result, "details": details.duplicate(true), "time": Time.get_unix_time_from_system()})
	var policy = preload("res://scripts/verification_policy.gd").for_practice(get_practice())
	if policy.get("kind") == "consecutive" and not profile.is_empty():
		var config_key = preload("res://scripts/verification_policy.gd").configuration_key(profile, policy)
		if not progress.has("verification"):
			progress.verification = {}
		progress.verification[config_key] = preload("res://scripts/verification_policy.gd").advance(progress.verification.get(config_key, {}), result, policy)
	# Bound local history without discarding aggregate counters or the chart.
	if progress.history.size() > 200:
		progress.history.pop_front()
	file_data.phone_progress[key] = progress
	if persist and phone_progress_persistence:
		save_file()

func formula_progress_key(practice: Dictionary) -> String:
	# Leave old counters intact, but do not present them as verified formula progress.
	var definition = JSON.stringify([practice.formula, practice.get("session", {})])
	return "%s:%s:%s" % [get_masterclass_id_for_practice(practice), practice.id, definition.sha256_text()]

func reset_phone_verification(practice: Dictionary, profile: Dictionary):
	var policy = preload("res://scripts/verification_policy.gd").for_practice(practice)
	if policy.get("kind") != "consecutive":
		return
	var progress_key = phone_progress_key(practice)
	var progress = file_data.get("phone_progress", {}).get(progress_key, {})
	var config_key = preload("res://scripts/verification_policy.gd").configuration_key(profile, policy)
	if progress.get("verification", {}).has(config_key):
		progress.verification.erase(config_key)
		if phone_progress_persistence:
			save_file()

func get_masterclass_id_for_practice(practice: Dictionary) -> int:
	var uid = practice.get("practice_uid", practice.get("source_practice_id", ""))
	if practice_owners.has(uid):
		return practice_owners[uid]
	for masterclass in root.masterclasses:
		for candidate in masterclass.practices:
			if candidate == practice:
				return masterclass.id
	return -1

func is_masterclass_finished(masterclass_id):
	for practice in get_masterclass_by_id(masterclass_id)["practices"]:
		if practice.get("optional", false):
			continue
		if (!is_practice_finished(masterclass_id, practice["id"])):
			return false
	return true
