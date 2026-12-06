extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var global = root.get_node("Global")
	var midi = root.get_node("MidiPlayer")
	var saved = global.file_data.duplicate(true)
	for m in global.root.masterclasses.size():
		if global.root.masterclasses[m].id == 2:
			global.set_masterclass_index(m)
	global.set_practice_index(2)
	midi.allNotesOff()
	var scene = load("res://scripts/practice_interaction.gd").scene_path(global.get_practice())
	var screen = load(scene).instantiate()
	root.add_child(screen)
	await process_frame
	assert(screen.scene_file_path == "res://scenes/practice_listening.tscn")
	assert(not screen.has_method("next_batch") and not screen.has_method("refresh_score"), "Listening has no identification/scoring implementation")
	assert(midi.noteActionQueue.is_empty(), "Listening-only activities open silently")
	assert(screen.scroll_array.get_child_count() == 4, "Back, note row and shared Debug footer")
	var row = screen.scroll_array.get_child(1)
	assert(row.get_child_count() == 2)
	assert(row.get_child(0).text == "F#" and row.get_child(1).text == "Eb")
	for control in row.get_children():
		midi.allNotesOff()
		control.pressed.emit()
		assert(not midi.noteActionQueue.is_empty())
	assert(global.file_data == saved, "Listening must not record a score or completion")
	screen.queue_free()
	await process_frame
	for m in global.root.masterclasses.size():
		if global.root.masterclasses[m].id == 3:
			global.set_masterclass_index(m)
	global.set_practice_index(2)
	midi.allNotesOff()
	screen = load(load("res://scripts/practice_interaction.gd").scene_path(global.get_practice())).instantiate()
	root.add_child(screen)
	await process_frame
	assert(midi.noteActionQueue.is_empty())
	assert(screen.scroll_array.get_child_count() == 5, "Back, note row, octave row and shared Debug footer")
	row = screen.scroll_array.get_child(1)
	assert(row.get_child_count() == 3)
	assert(row.get_child(0).text == "F#" and row.get_child(1).text == "Eb" and row.get_child(2).text == "Ab")
	var octave_row = screen.scroll_array.get_child(2)
	assert(octave_row.get_child(0).text == "Octave -" and octave_row.get_child(1).text == "Octave +")
	assert(screen.subtitle.text == "Octave 4")
	for offset in [0, 1, -1]:
		screen.shift_listening_octave(offset - screen.listening_octave_offset)
		assert(midi.noteActionQueue.is_empty(), "Octave changes must not autoplay")
		for i in 3:
			row.get_child(i).pressed.emit()
			assert(midi.noteActionQueue.size() == 1)
			assert(midi.noteActionQueue[0].midi == [66, 63, 68][i] + offset * 12)
	screen.shift_listening_octave(-10)
	assert(screen.listening_octave_offset == -1)
	screen.shift_listening_octave(10)
	assert(screen.listening_octave_offset == 1)
	assert(global.file_data == saved)
	screen.queue_free()
	await process_frame
	global.set_practice_index(3)
	midi.allNotesOff()
	screen = load(load("res://scripts/practice_interaction.gd").scene_path(global.get_practice())).instantiate()
	root.add_child(screen)
	await process_frame
	assert(midi.noteActionQueue.is_empty(), "Chord listening opens silently")
	assert(screen.scroll_array.get_child_count() == 5, "Chord listening includes the octave row and Debug footer")
	row = screen.scroll_array.get_child(1)
	assert(row.get_child_count() == 2)
	assert(row.get_child(0).text == "F# major" and row.get_child(1).text == "Eb major")
	var chords = [[54, 58, 61], [51, 55, 58]]
	octave_row = screen.scroll_array.get_child(2)
	assert(octave_row.get_child(0).text == "Octave -" and octave_row.get_child(1).text == "Octave +")
	assert(screen.subtitle.text == "Octave 3")
	for offset in [0, 1, 2, 1, 0, -1]:
		if offset != screen.listening_octave_offset:
			octave_row.get_child(1 if offset > screen.listening_octave_offset else 0).pressed.emit()
		assert(screen.listening_octave_offset == offset)
		assert(midi.noteActionQueue.is_empty(), "Octave controls must stop old sound without autoplay")
		assert(screen.subtitle.text == "Octave %d" % (3 + offset))
		for i in 2:
			row.get_child(i).pressed.emit()
			assert(midi.noteActionQueue.size() == 3, "One major triad, not stacked previous playback")
			for note in 3:
				assert(midi.noteActionQueue[note].midi == chords[i][note] + offset * 12)
				assert(midi.noteActionQueue[note].startTimestamp == midi.noteActionQueue[0].startTimestamp, "Chord tones sound together")
	assert(global.file_data == saved)
	screen.queue_free()
	await process_frame
	global.set_practice_index(5)
	var after_reading = global.get_practice()
	var before_reading = global.get_practice_by_id(3, 2)
	assert(after_reading.controls.tones == before_reading.controls.tones)
	assert(after_reading.controls.octave_range == before_reading.controls.octave_range)
	assert(not after_reading.show_review_marker)
	midi.allNotesOff()
	screen = load(load("res://scripts/practice_interaction.gd").scene_path(after_reading)).instantiate()
	root.add_child(screen)
	await process_frame
	assert(midi.noteActionQueue.is_empty())
	assert(screen.scroll_array.get_child_count() == 5)
	assert(screen.scroll_array.get_child(1).get_child_count() == 3)
	screen.scroll_array.get_child(2).get_child(1).pressed.emit()
	screen.scroll_array.get_child(1).get_child(2).pressed.emit()
	assert(midi.noteActionQueue.size() == 1 and midi.noteActionQueue[0].midi == 80)
	assert(global.file_data == saved)
	screen.queue_free()
	await process_frame
	midi.synth.queue_free()
	await create_timer(0.25).timeout
	print("Listening-only passed: tone/chord layouts, optional octaves, correct simultaneous major triads, silent opening/octave changes and no scoring.")
	quit()
