extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var global = root.get_node("Global")
	global.phone_progress_persistence = false
	global.file_data = {}
	for m in global.root.masterclasses.size():
		if global.root.masterclasses[m].id == 0:
			global.set_masterclass_index(m)
	for p in global.get_practices().size():
		if global.get_practices()[p].id == 5:
			global.set_practice_index(p)
			break
	var practice = global.get_practice()
	assert(practice.id == 5 and practice.verification.target == 20)
	var scene = load("res://scenes/practice_listening_judgment.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	assert(scene.verification_label.is_visible_in_tree())
	assert("Score 0/20 correct" in scene.verification_label.text)
	assert(scene.prompt is Label and scene.verification_label is Label, "Use original practice labels, not small white rich text")
	var reference_label = scene.generate_label(999, "Score")
	scene.scroll_array.add_child(reference_label)
	for control in [scene.prompt, scene.verification_label]:
		assert(control.get_theme_font("font") == reference_label.get_theme_font("font"))
		assert(control.get_theme_font_size("font_size") == reference_label.get_theme_font_size("font_size"))
		assert(control.get_theme_color("font_color") == reference_label.get_theme_color("font_color"))
		assert(control.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER)
	reference_label.queue_free()
	assert(scene.find_child("Next", true, false) == null, "Listening judgment advances automatically")
	assert(scene.prompt.text == "Press Play to start.")
	assert(root.get_node("MidiPlayer").noteActionQueue.is_empty(), "Opening must be silent")
	assert(scene.find_child("Intonation0", true, false).get_parent() == scene.find_child("Intonation2", true, false).get_parent())
	var choices = scene.find_child("Intonation0", true, false).get_parent()
	assert(choices.get_child(0).name == "Intonation0" and choices.get_child(1).name == "Intonation1" and choices.get_child(2).name == "Intonation2")
	for choice in scene.intonation_buttons:
		assert(not choice.disabled, "Answer buttons retain their normal appearance")
		assert((choice.size_flags_horizontal & Control.SIZE_EXPAND) != 0, "Three answers fill the available row")
		assert(choice.get_theme_font_size("font_size") == scene.prompt.get_theme_font_size("font_size"))
	assert(scene.find_child("Restart", true, false).get_index() < scene.verification_label.get_index())
	assert(practice.phone.instructions in scene.get_practice_info_text())
	# No answer may count until the comparison is played.
	scene.intonation_buttons[0].pressed.emit()
	assert(not scene.recorded)
	assert(scene.prompt.text == "Press Play to start.")
	assert("Score 0/20 correct" in scene.verification_label.text)
	await scene.play_intonation()
	for choice in scene.intonation_buttons:
		assert(not choice.disabled, "Answers must become available after reference playback")
	scene.intonation_buttons[signi(int(scene.comparison_cents)) + 1].pressed.emit()
	assert("Score 1/20 correct" in scene.verification_label.text)
	assert(scene.prompt.text == "Correct!")
	assert(not scene.status.visible, "Only one feedback line; no duplicate result/cents row")
	for choice in scene.intonation_buttons:
		assert(not choice.disabled, "Do not change answer appearance after scoring")
	scene.judge_intonation(signi(int(scene.comparison_cents)))
	assert("Score 1/20 correct" in scene.verification_label.text, "No double credit")
	var epoch = scene.example_epoch
	await create_timer(2.5).timeout
	assert(scene.example_epoch > epoch and scene.intonation_ready, "Correct automatically generates and plays the next example")
	assert(not scene.recorded)
	var expected = signi(int(scene.comparison_cents))
	var comparison = scene.comparison_cents
	epoch = scene.example_epoch
	scene.judge_intonation(1 if expected != 1 else -1)
	assert(scene.prompt.text == "Incorrect - try again.")
	assert(not scene.status.visible, "Incorrect answers also use only the main feedback line")
	assert("Score 0/20 correct" in scene.verification_label.text, "Wrong answers reset the streak")
	assert(not global.is_practice_finished(0, 5))
	await create_timer(0.4).timeout
	assert(scene.example_epoch == epoch and scene.comparison_cents == comparison, "Wrong answers keep the same example without automatic playback")
	await scene.play_intonation()
	assert(scene.comparison_cents == comparison, "Play replays the mistaken example")
	scene.judge_intonation(expected)
	assert("Score 0/20 correct" in scene.verification_label.text, "Correction is practice, not fresh verification credit")
	assert(scene.intonation_advance_pending, "A successful correction moves on")
	scene.restart_practice()
	await create_timer(0.4).timeout
	assert(scene.prompt.text == "Press Play to start." and not scene.intonation_ready)
	assert(root.get_node("MidiPlayer").noteActionQueue.is_empty(), "Restart cancels pending automatic playback")
	for i in 20:
		scene.next_example()
		scene.intonation_ready = true
		scene.judge_intonation(signi(int(scene.comparison_cents)))
	assert("1/1 verification rounds passed" in scene.verification_label.text)
	assert(global.is_practice_finished(0, 5))
	assert(not scene.intonation_advance_pending, "Stop automatic playback on verification completion")
	# Reopening displays the same in-memory progress, without writing user data.
	scene.queue_free()
	await process_frame
	scene = load("res://scenes/practice_listening_judgment.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	assert("1/1 verification rounds passed" in scene.verification_label.text)
	var progress_key = global.phone_progress_key(practice)
	var progress = global.file_data.phone_progress[progress_key]
	var attempts = progress.attempts
	progress.verification["other-configuration"] = {"streak": 7, "rounds_completed": 0}
	scene.find_child("Restart", true, false).pressed.emit()
	assert(scene.prompt.text == "Press Play to start.")
	assert("Score 0/20 correct" in scene.verification_label.text)
	assert(not global.is_practice_finished(0, 5))
	assert(progress.attempts == attempts, "Restart preserves attempt history")
	assert(progress.verification["other-configuration"].streak == 7, "Restart preserves other configurations")
	scene.queue_free()
	await process_frame
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Listening verification passed: shared layout, silent start/restart, automatic next on correct, correction without credit, wrong-answer replay, duplicate guard and round completion.")
	quit()
