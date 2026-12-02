extends SceneTree

func _initialize():
	call_deferred("run")

func select_practice(global, id: int):
	global.reset_practice_index()
	global.set_masterclass_index(0)
	for index in global.get_masterclass().practices.size():
		if global.get_masterclass().practices[index].id == id:
			global.set_practice_index(index)
			return
	assert(false, "Missing fixture")

func run():
	root.size = Vector2i(540, 960)
	var global = root.get_node("Global")
	preload("res://scripts/practice_test_catalog.gd").apply(global.root, true)
	global.phone_progress_persistence = false
	global.file_data = {}
	select_practice(global, 11)
	var scene = load("res://scenes/practice_phone_practice.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	assert(scene.keyboard.scene_file_path == "res://components/keyboard.tscn")
	assert(scene.answer_buttons.size() == 12)
	for pitch in 12:
		scene.clear_answer()
		scene.answer_buttons[pitch].pressed.emit()
		assert(scene.answer == [pitch], "Keyboard spelling must map to the same pitch class")
	scene.clear_answer()
	var expected = scene.expected_classes()
	for pitch in expected:
		scene.answer_buttons[pitch].pressed.emit()
	assert(scene.answer == expected)
	scene.keyboard.textbox.pressed.emit()
	assert(scene.answer.size() == expected.size() - 1, "Textbox removes the last answer")
	scene.answer_buttons[expected.back()].pressed.emit()
	scene.check_answer()
	assert(scene.recorded and scene.answer == expected)
	scene.keyboard.textbox.pressed.emit()
	assert(scene.answer == expected, "A checked answer cannot be changed")
	scene.next_example()
	assert(scene.answer.is_empty() and scene.keyboard.pitchList.is_empty() and scene.keyboard.textbox.text.is_empty())
	scene.queue_free()
	await process_frame
	select_practice(global, 12)
	scene = load("res://scenes/practice_phone_practice.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.toggle_speed()
	var pitch = int(scene.notes[0]) % 12
	scene.answer_buttons[pitch].pressed.emit()
	assert(scene.speed_correct == 1)
	assert(scene.keyboard.pitchList.is_empty(), "Stream answers must not accumulate in the keyboard")
	scene.answer_buttons[pitch].pressed.emit()
	assert(scene.speed_correct == 1, "Stream examples count only once")
	scene.stop_speed()
	for window_size in [Vector2i(540, 960), Vector2i(360, 800)]:
		root.size = window_size
		var height = -1.0
		var keyboard_y = -1.0
		for text in ["Press Play when ready.", "Name it - 5/12 correct", "Correct - 6/13", "It was C4 - 6/14", "Stopped - 6/14 correct"]:
			scene.status.text = text
			for i in 4:
				await process_frame
			assert(scene.status.get_line_count() == 1, "Streaming status must stay on one line")
			if height < 0:
				height = scene.status.size.y
				keyboard_y = scene.keyboard.position.y
			assert(is_equal_approx(scene.status.size.y, height), "Status changes must not grow the row")
			assert(is_equal_approx(scene.keyboard.position.y, keyboard_y), "Status changes must not move the keyboard")
	scene.queue_free()
	await process_frame
	select_practice(global, 8)
	scene = load("res://scenes/practice_phone_practice.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	assert(scene.keyboard.scene_file_path == "res://components/keyboard.tscn")
	assert(scene.freeplay_octave == 48)
	assert(not scene.prompt.visible and not scene.status.visible, "Exploration must not duplicate instructions or chord notes above the keyboard")
	assert(scene.find_child("ChordMode", true, false).text == "Mode: single notes")
	var midi = root.get_node("MidiPlayer")
	midi.allNotesOff()
	scene.keyboard.get_key_node("KEY_C").pressed.emit()
	assert(not midi.noteActionQueue.is_empty(), "Exploration keyboard plays individual notes")
	var progress_key = global.phone_progress_key(global.get_practice())
	assert(global.file_data.phone_progress[progress_key].history.back().details.notes == [48])
	scene.toggle_chord_mode()
	assert(scene.find_child("ChordMode", true, false).text == "Mode: chord")
	scene.keyboard.get_key_node("KEY_C").pressed.emit()
	scene.shift_freeplay_octave(1)
	scene.keyboard.get_key_node("KEY_E").pressed.emit()
	assert(scene.chord_notes == [48, 64], "Chords can span octaves")
	assert(scene.keyboard.textbox.text == scene.note_text(scene.chord_notes))
	assert(not scene.status.visible, "Selected notes appear only in the keyboard display")
	scene.play_free_chord()
	assert(global.file_data.phone_progress[progress_key].history.back().details.notes == [48, 64])
	scene.keyboard.textbox.pressed.emit()
	assert(scene.chord_notes == [48], "Shared textbox removes the last chord tone")
	scene.shift_freeplay_octave(-1)
	scene.keyboard.get_key_node("KEY_C").pressed.emit()
	assert(scene.chord_notes.is_empty(), "Pressing a selected key toggles it out of the chord")
	scene.shift_freeplay_octave(10)
	assert(scene.freeplay_octave == 72)
	assert(not scene.keyboard.get_key_node("KEY_C").disabled, "Upper C remains available")
	assert(scene.keyboard.get_key_node("KEY_D").disabled, "Do not extend the configured register")
	scene.keyboard.get_key_node("KEY_C").pressed.emit()
	assert(scene.chord_notes == [72])
	scene.clear_free_chord()
	assert(scene.chord_notes.is_empty() and scene.keyboard.textbox.text.is_empty())
	scene.shift_freeplay_octave(-10)
	assert(scene.freeplay_octave == 48)
	scene.queue_free()
	await process_frame
	midi.synth.queue_free()
	await create_timer(0.25).timeout
	print("Shared keyboard passed: naming, continuous recognition, stable status row, exploration playback, octave limits, chord toggling and deletion.")
	quit()
