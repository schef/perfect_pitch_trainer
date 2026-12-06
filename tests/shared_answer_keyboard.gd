extends SceneTree

var received: Array = []

func capture_answer(pitches: Array):
	received = pitches.duplicate()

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
	global.phone_progress_persistence = false
	global.file_data = {}
	var keyboard = load("res://components/keyboard.tscn").instantiate()
	root.add_child(keyboard)
	keyboard.register_on_key_press_callback(self, "capture_answer")
	var spellings = ["c", "cis", "d", "es", "e", "f", "fis", "g", "as", "a", "b", "h"]
	for spelling in spellings:
		keyboard.get_key_node("KEY_" + spelling.to_upper()).pressed.emit()
		assert(received.back() == spelling)
	assert(received.size() == 12)
	keyboard.textbox.pressed.emit()
	assert(received.size() == 11)
	keyboard.clear_text(true)
	assert(keyboard.pitchList.is_empty())
	keyboard.queue_free()
	await process_frame
	select_practice(global, 4)
	var scene = load("res://scenes/practice_pitch_naming_drill.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	assert(scene.keyboard.scene_file_path == "res://components/keyboard.tscn")
	var expected = global.get_flat_pitch_list(scene.batch.anwser)
	for pitch in expected:
		scene.keyboard.get_key_node("KEY_" + pitch.to_upper()).pressed.emit()
	assert(scene.score == 1, "Shared keyboard submits answers to the actual naming template")
	scene.queue_free()
	await process_frame
	select_practice(global, 8)
	scene = load("res://scenes/practice_instrument_exploration.tscn").instantiate()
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
	print("Shared keyboard passed: 12 keys, deletion, naming-template scoring, exploration playback, octave limits and chord selection.")
	quit()
