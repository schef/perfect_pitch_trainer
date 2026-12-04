extends SceneTree

func _initialize():
	call_deferred("run")

func settle():
	for i in 4:
		await process_frame

func run():
	var global = root.get_node("Global")
	var midi = root.get_node("MidiPlayer")
	global.phone_progress_persistence = false
	var original = global.file_data.duplicate(true)
	var instrument = midi.instrument_index
	var count = 0
	var modes = {}
	for m in global.root.masterclasses.size():
		var lesson = global.root.masterclasses[m]
		if lesson.id == 0:
			continue
		for p in lesson.practices.size():
			var practice = lesson.practices[p]
			assert(practice.practiceType != "GUIDED_PRACTICE", "No phone learner may be sent to a guidance-only substitute")
			if not practice.has("phone"):
				continue
			count += 1
			global.set_masterclass_index(m)
			global.set_practice_index(p)
			var source_info = practice.info.duplicate(true)
			var scene = load("res://scenes/practice_phone_practice.tscn").instantiate()
			root.add_child(scene)
			current_scene = scene
			await settle()
			assert(not scene.notes.is_empty(), practice.source_practice_id)
			assert(midi.noteActionQueue.is_empty(), "No automatic starting reference")
			assert(scene.title.text.begins_with("%d.%d" % [int(lesson.id), int(practice.id) + 1]))
			var mode = scene.profile.interaction
			# Exercise independent capabilities as well as the seven responses.
			if scene.profile.get("timing", "manual") == "continuous": mode = "speed"
			if scene.profile.get("semitone_help", false): mode = "neighbors"
			if scene.profile.has("collections"): mode = "diminished"
			if not modes.has(mode):
				# Include the expanded options panel, not only its collapsed state.
				for size in [Vector2i(540, 960), Vector2i(540, 1206), Vector2i(720, 1600)]:
					root.size = size
					if scene.settings_panel:
						scene.settings_panel.show()
					await settle()
					var margins = scene.get_node("Display/ScrollContainer/MarginContainer")
					assert(margins.size.x <= root.get_visible_rect().size.x, "Expanded phone options must fit portrait width: " + mode + " " + str(margins.size))
				var before_notes = scene.notes.duplicate()
				scene.show_practice_info()
				await settle()
				assert(scene.practice_info_screen.get_meta("source_text").contains(practice.source_practice_id))
				scene.practice_info_screen.navigate_back()
				await settle()
				assert(scene.notes == before_notes, "Info must preserve phone example")
			modes[mode] = true
			for sample in 20:
				scene.next_example()
				assert(not scene.notes.is_empty())
				if scene.profile.has("exact_notes"):
					for note in scene.notes:
						assert(note in scene.profile.exact_notes)
				if scene.profile.has("spans"):
					assert(scene.notes[1] - scene.notes[0] in scene.profile.spans)
				if scene.profile.has("min_span"):
					assert(scene.notes.max() - scene.notes.min() >= scene.profile.min_span)
			match mode:
				"pitch_naming", "neighbors", "diminished":
					scene.play_question()
					assert(not midi.noteActionQueue.is_empty())
					if mode == "neighbors":
						scene.neighbor(1)
						assert(scene.assisted and scene.neighbor_offset == 1)
					for pitch in scene.expected_classes():
						scene.enter_note(pitch)
					scene.check_answer()
					assert(scene.checked and scene.recorded)
					var key = global.phone_progress_key(practice)
					var attempts = global.file_data.phone_progress[key].attempts
					scene.check_answer()
					assert(global.file_data.phone_progress[key].attempts == attempts, "Check must not double count")
				"speed":
					scene.toggle_speed()
					scene.enter_note(int(scene.notes[0]) % 12)
					assert(scene.speed_correct == 1 and scene.speed_total == 1)
					scene._process(scene.speed_interval + 0.01)
					assert(scene.speed_pending)
					scene._process(scene.speed_interval + 0.01)
					assert(scene.speed_total == 2, "Unanswered tones must not pause the stream")
					scene.stop_speed()
				"personal_association":
					scene.save_color(Color.RED)
					scene.move_color(12)
					scene.save_color(Color.BLUE)
					assert(scene.colors["0"] != scene.colors["12"], "Octave C has its own chart occurrence")
				"instrument_exploration":
					scene.free_key(60)
					scene.toggle_chord_mode()
					scene.free_key(60)
					scene.free_key(64)
					scene.play_free_chord()
					assert(scene.chord_notes == [60, 64])
				"pitch_adjustment":
					scene.play_tuning()
					scene.adjust_tuning(-5)
					await scene.check_tuning()
					assert(scene.checked and scene.recorded)
				"listening_judgment":
					scene.judge_intonation(0)
					assert(not scene.recorded, "Must hear the comparison before answering")
					await scene.play_intonation()
					scene.judge_intonation(signi(int(scene.comparison_cents)))
					assert(scene.recorded)
				_:
					scene.report_self(true)
					assert(not scene.recorded, "Check is required before self-report")
					scene.check_answer()
					scene.report_self(true)
					assert(scene.recorded)
			assert(practice.info == source_info, "Phone delivery must not rewrite source evidence")
			midi.allNotesOff()
			scene.queue_free()
			await settle()
	assert(count == 78 and modes.size() >= 7, "The handbook is now reading material, not a phone exercise")
	assert(midi.instrument_index == instrument)
	global.file_data = original
	global.phone_progress_persistence = true
	midi.synth.queue_free()
	await create_timer(0.1).timeout
	print("Phone practices passed: %d formerly manual entries, %d interaction modes, source Info preserved, no autoplay, generated samples, answers, timed stream, self-check gating, chart, keyboard, tuning and isolated progress." % [count, modes.size()])
	quit()
