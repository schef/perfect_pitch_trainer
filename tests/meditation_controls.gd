extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var global = root.get_node("Global")
	global.set_masterclass_index(0)
	global.set_practice_index(2)
	var scene = load("res://scenes/practice_meditation.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var check = scene.find_child("MeditationCheck", true, false)
	var correct = scene.find_child("MeditationCorrect", true, false)
	var incorrect = scene.find_child("MeditationIncorrect", true, false)
	assert(check.text == "Check / Play")
	assert(incorrect.text == "Incorrect" and correct.text == "Correct")
	assert(incorrect.get_parent() == correct.get_parent())
	assert(incorrect.get_index() < correct.get_index())
	assert(check.get_index() < correct.get_parent().get_index())
	var info = scene.find_child("PracticeInfo", true, false)
	assert(info.get_index() < scene.debug_panel.get_index())
	assert(scene.debug_panel.get_index() == scene.scroll_array.get_child_count() - 2)
	assert(scene.template_debug_details.get_index() == scene.scroll_array.get_child_count() - 1)
	check.pressed.emit()
	assert(not root.get_node("MidiPlayer").noteActionQueue.is_empty())
	correct.pressed.emit()
	assert(scene.score == 1)
	root.get_node("MidiPlayer").allNotesOff()
	var current_batch = scene.batch.duplicate(true)
	incorrect.pressed.emit()
	assert(scene.score == 0 and scene.assisted)
	assert(root.get_node("MidiPlayer").noteActionQueue.is_empty(), "Incorrect must not play audio")
	assert(scene.batch == current_batch, "Incorrect keeps the same target for correction")
	correct.pressed.emit()
	assert(scene.score == 0, "Correcting an assisted example must not earn credit")
	scene.show_debug()
	assert(scene.assisted)
	scene.queue_free()
	await process_frame
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Meditation controls passed: Check/Play, Incorrect/Correct row, Debug after Info and unchanged scoring.")
	quit()
