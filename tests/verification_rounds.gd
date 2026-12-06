extends SceneTree

const Policy = preload("res://scripts/verification_policy.gd")

func _initialize():
	call_deferred("run")

func settle():
	for i in 4:
		await process_frame

func correct_example(scene):
	scene.next_example()
	scene.record_attempt("correct")

func run():
	var global = root.get_node("Global")
	var original = global.file_data.duplicate(true)
	global.phone_progress_persistence = false
	var count = 0
	for lesson in global.root.masterclasses:
		if lesson.id == 0:
			continue
		for practice in lesson.practices:
			if not practice.has("phone"):
				continue
			var policy = Policy.for_practice(practice)
			if policy.kind != "consecutive":
				assert(policy.target == 0, "No made-up quota on open/uncertain source tasks")
				continue
			count += 1
			assert(policy.target == 20)
			var source_number = int(practice.source_practice_id.get_slice("-p", 1))
			var expected_rounds = 2 if practice.source_practice_id.begins_with("master-class-12") and source_number in [17, 19, 22, 24] else 1
			assert(policy.rounds == expected_rounds, "Harmonic doubles/triples require their two rounds")
	assert(count == 19)
	# Pure policy boundary/reset tests. Twenty tones are not twenty examples.
	var policy = {"kind": "consecutive", "target": 20, "rounds": 2}
	var state = {}
	for i in 19:
		state = Policy.advance(state, "correct", policy)
	assert(state.streak == 19 and state.rounds_completed == 0)
	state = Policy.advance(state, "assisted", policy)
	assert(state.streak == 19 and not Policy.passed(state, policy))
	state = Policy.advance(state, "incorrect", policy)
	assert(state.streak == 0)
	for i in 20:
		state = Policy.advance(state, "self_correct", policy)
	assert(state.rounds_completed == 1 and state.streak == 0 and not Policy.passed(state, policy))
	state = Policy.advance(state, "self_needs_work", policy)
	assert(state.rounds_completed == 1 and state.streak == 0)
	for i in 20:
		state = Policy.advance(state, "correct", policy)
	assert(Policy.passed(state, policy))
	# Shared verification/persistence integration through the active judgment
	# template. Actual button/playback flow is covered in listening_verification.
	for m in global.root.masterclasses.size():
		if global.root.masterclasses[m].id == 0:
			global.set_masterclass_index(m)
	var practices = global.get_masterclass().practices
	for p in practices.size():
		if practices[p].id == 5:
			global.set_practice_index(p)
	var practice = global.get_practice()
	var original_policy = practice.verification.duplicate(true)
	practice.verification = policy.duplicate(true)
	var key = global.phone_progress_key(practice)
	global.file_data = {"phone_progress": {key: {"attempts": 500, "correct": 500, "history": []}}}
	assert(not global.is_practice_finished(0, 5), "Legacy attempts are not verification rounds")
	var scene = load("res://scenes/practice_listening_judgment.tscn").instantiate()
	root.add_child(scene)
	await settle()
	for i in 20:
		correct_example(scene)
	state = global.get_phone_verification_state(practice, practice.phone, policy)
	assert(state.rounds_completed == 1 and not global.is_practice_finished(0, 5))
	var attempts = global.file_data.phone_progress[key].attempts
	scene.record_attempt("correct")
	assert(global.file_data.phone_progress[key].attempts == attempts)
	scene.next_example()
	scene.record_attempt("assisted")
	state = global.get_phone_verification_state(practice, practice.phone, policy)
	assert(state.rounds_completed == 1 and state.streak == 0)
	for i in 5:
		correct_example(scene)
	scene.next_example()
	scene.record_attempt("incorrect")
	state = global.get_phone_verification_state(practice, practice.phone, policy)
	assert(state.rounds_completed == 1 and state.streak == 0)
	for i in 20:
		correct_example(scene)
	assert(global.is_practice_finished(0, 5))
	# Another collection cannot inherit this collection's verification score.
	scene.profile.target_midi = 70
	scene.next_example()
	state = global.get_phone_verification_state(practice, scene.example_profile, policy)
	assert(state.is_empty())
	assert("0/20" in scene.verification_label.text)
	scene.queue_free()
	await settle()
	# Reopening restores the original configuration's completed rounds.
	scene = load("res://scenes/practice_listening_judgment.tscn").instantiate()
	root.add_child(scene)
	await settle()
	assert("2/2 verification rounds passed" in scene.verification_label.text)
	scene.queue_free()
	await settle()
	global.file_data = original
	practice.verification = original_policy
	global.phone_progress_persistence = true
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.1).timeout
	print("Verification passed: 19 converted source tasks; 20 consecutive complete examples; correct one/two-round counts; wrong resets current round; help/duplicates excluded; attempts cannot pass rounds; configuration isolation and reopen recovery; no real progress writes.")
	quit()
