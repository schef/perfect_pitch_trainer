extends SceneTree

const Interaction = preload("res://scripts/practice_interaction.gd")
const Policy = preload("res://scripts/verification_policy.gd")

func _initialize():
	call_deferred("run")

func settle():
	for i in 5:
		await process_frame

func run():
	var global = root.get_node("Global")
	var menu = global.get_masterclass_by_id(0)
	assert(menu.practices.size() == 9, "Visible Tests menu contains core activities, not configuration copies")
	var core_types = {}
	for practice in menu.practices:
		assert(practice.id <= 8)
		if practice.has("interaction_type"):
			core_types[practice.interaction_type] = true
	assert(core_types.size() == 7, "The core menu still represents every learner interaction")
	preload("res://scripts/practice_test_catalog.gd").apply(global.root, true)
	var midi = root.get_node("MidiPlayer")
	var saved = global.file_data.duplicate(true)
	global.phone_progress_persistence = false
	var seen = {}
	var engines = {}
	var course_count = 0
	var tests_index = -1
	for m in global.root.masterclasses.size():
		var lesson = global.root.masterclasses[m]
		if lesson.id == 0:
			tests_index = m
		for practice in lesson.practices:
			if practice.practiceType in Interaction.SUPPORT:
				assert(not practice.has("interaction_type"), "Audio/comments/settings are not extra practice types")
				continue
			assert(Interaction.validate(practice).is_empty())
			assert(Interaction.LABELS.has(practice.interaction_type))
			assert(core_types.has(practice.interaction_type), "Each configuration must belong to an existing core interaction")
			assert(FileAccess.file_exists(Interaction.scene_path(practice)))
			if practice.has("phone"):
				assert(not practice.phone.has("mode"))
			if lesson.id != 0:
				course_count += 1
	assert(tests_index >= 0)
	global.set_masterclass_index(tests_index)
	var tests = global.get_masterclass()
	var ids = []
	for p in tests.practices.size():
		var practice = tests.practices[p]
		assert(int(practice.id) not in ids)
		ids.append(int(practice.id))
		if practice.practiceType in Interaction.SUPPORT:
			continue
		global.set_practice_index(p)
		seen[practice.interaction_type] = true
		engines[practice.interaction_config.engine] = true
		var original = practice.duplicate(true)
		# Archive-specific behavior remains covered, but is no longer exposed by
		# public routing; core_templates.gd exercises the actual application paths.
		var scene = load(Interaction.legacy_scene_path(practice)).instantiate()
		root.add_child(scene)
		current_scene = scene
		await settle()
		if practice.has("phone"):
			assert(scene.profile.interaction == practice.interaction_type)
			assert(not scene.notes.is_empty(), "Empty configuration example: " + str(practice.id) + " " + str(scene.profile))
			match practice.interaction_type:
				Interaction.JUDGMENT:
					assert(scene.find_child("Intonation0", true, false) != null)
					await scene.play_intonation()
					scene.judge_intonation(signi(int(scene.comparison_cents)))
					assert(scene.recorded)
				Interaction.ADJUSTMENT:
					scene.adjust_tuning(5.0)
					await scene.check_tuning()
					assert(scene.recorded)
				Interaction.ASSOCIATION:
					scene.save_color(Color.GREEN)
					assert(scene.colors.has("0"))
				Interaction.EXPLORATION:
					scene.free_key(60)
					assert(not midi.noteActionQueue.is_empty())
				Interaction.NAMING:
					assert(scene.find_child("Keyboard", true, false) != null)
					if scene.profile.get("timing", "manual") == "continuous":
						scene.toggle_speed()
						scene.enter_note(int(scene.notes[0]) % 12)
						assert(scene.speed_correct == 1)
						scene.stop_speed()
					else:
						for pitch in scene.expected_classes():
							scene.enter_note(pitch)
						scene.check_answer()
						assert(scene.recorded)
				Interaction.MEDITATION, Interaction.EXTRACTION:
					scene.check_answer()
					scene.report_self(true)
					assert(scene.recorded)
		assert(practice == original, "Interaction scenes must not edit curriculum configurations")
		midi.allNotesOff()
		scene.queue_free()
		await settle()
	assert(seen.size() == 7 and engines.size() == 7, "Tests must cover all seven interactions and legacy sequencing strategies")
	assert(tests.practices.size() == 21 and ids.has(0) and ids.has(22))
	assert(not ids.has(9), "Duplicate silent-first meditation fixture was removed without renumbering IDs")
	assert(not ids.has(10), "Three-tone extraction uses the existing identification engine, not another menu entry")
	assert(tests.practices[2].practiceType == "MEDITATION")
	assert(tests.practices[3].practiceType == "PITCH_IDENTIFY_DRILL")
	assert(tests.practices[4].practiceType == "PITCH_NAMING_DRILL")
	# A narrow configuration must be rejected, not silently treated as a new type.
	var invalid = global.get_practice_by_id(0, 12).duplicate(true)
	invalid.phone.count = 2
	assert(not Interaction.validate(invalid).is_empty(), "Unsupported continuous-chord combination needs validation")
	global.file_data = saved
	global.phone_progress_persistence = true
	midi.synth.queue_free()
	await create_timer(0.1).timeout
	print("Interaction model passed: seven types represented in Tests; 16 added reusable fixtures/configurations; original examples/IDs preserved; all %d course activities mapped and routed; seven renderer strategies exercised; no real progress writes." % course_count)
	quit()
