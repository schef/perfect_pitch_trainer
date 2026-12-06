extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var global = root.get_node("Global")
	global.set_masterclass_index(0)
	global.set_practice_index(3)
	var scene = load("res://scenes/practice_pitch_identify_drill.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var rows = []
	for child in scene.scroll_array.get_children():
		if child is HBoxContainer and child.get_child(0) is Button:
			rows.append(child)
	assert(rows.size() == 3)
	var expected = [["Check", "Repeat"], ["Incorrect", "Correct"], ["Play C", "Restart"]]
	for index in rows.size():
		assert(rows[index].get_child(0).text == expected[index][0])
		assert(rows[index].get_child(1).text == expected[index][1])
	assert(scene.find_child("PracticeInfo", true, false).get_index() < scene.debug_panel.get_index())
	assert(scene.debug_panel.get_index() == scene.scroll_array.get_child_count() - 2)
	assert(scene.template_debug_details.get_index() == scene.scroll_array.get_child_count() - 1)
	var midi = root.get_node("MidiPlayer")
	for control in rows[0].get_children():
		midi.allNotesOff()
		control.pressed.emit()
		assert(not midi.noteActionQueue.is_empty(), "Both Check and Play must play their respective sounds")
	rows[1].get_child(1).pressed.emit()
	assert(scene.score == 1)
	midi.allNotesOff()
	var batch = scene.batch.duplicate(true)
	rows[1].get_child(0).pressed.emit()
	assert(scene.score == 0 and scene.assisted)
	assert(midi.noteActionQueue.is_empty(), "Incorrect is silent")
	assert(scene.batch == batch, "Keep the target for correction")
	rows[1].get_child(1).pressed.emit()
	assert(scene.score == 0, "Correction must not earn verification credit")
	scene.queue_free()
	await process_frame
	# The same engine handles a three-tone/full-answer definition. Exercise it
	# in memory instead of duplicating an activity in the visible Tests menu.
	var practice = global.get_practice()
	var original_rule = practice.example_rule.duplicate(true)
	practice.example_rule = {"formula": {"pitch_classes": [0, 4, 7], "midi_min": 60,
		"midi_max": 67, "note_count": 3, "selection": "distinct",
		"presentation": "simultaneous", "response": "sing", "answer_order": "ascending_pitch"}}
	scene = load("res://scenes/practice_pitch_identify_drill.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	assert(scene.batch.question == [["c'", "e'", "g'"]])
	assert(scene.batch.anwser == [["c'", "e'", "g'"]], "Check must include all three tones bottom-up")
	midi.allNotesOff()
	scene.on_button_pressed(scene.ElementIndex.CHECK)
	assert(not midi.noteActionQueue.is_empty())
	scene.on_button_pressed(scene.ElementIndex.NEXT)
	assert(scene.score == 1, "A complete three-tone example counts once, not three times")
	midi.allNotesOff()
	scene.on_button_pressed(scene.ElementIndex.INCORRECT)
	assert(scene.score == 0 and midi.noteActionQueue.is_empty())
	scene.queue_free()
	await process_frame
	practice.example_rule = original_rule
	midi.synth.queue_free()
	await create_timer(0.25).timeout
	print("Identification controls passed: shared row order, Debug after Info, Check/Repeat audio, silent Incorrect and three-tone extraction through the same engine.")
	quit()
