extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var global = root.get_node("Global")
	global.phone_progress_persistence = false
	var before = global.file_data.duplicate(true)
	# Seven core practice types, the two-note listening mode, and Comments.
	for selection in [[0, 2], [0, 3], [0, 4], [0, 5], [0, 6], [0, 7], [0, 8], [2, 2], [0, 1]]:
		global.reset_practice_index()
		for m in global.root.masterclasses.size():
			if global.root.masterclasses[m].id == selection[0]:
				global.set_masterclass_index(m)
		global.set_practice_index(selection[1])
		var path = load("res://scripts/practice_interaction.gd").scene_path(global.get_practice())
		if selection[0] == 0 and selection[1] >= 5:
			assert(path == "res://scenes/practice_%s.tscn" % global.get_practice().interaction_type)
		var scene = load(path).instantiate()
		root.add_child(scene)
		await process_frame
		var buttons = []
		for control in scene.scroll_array.find_children("*", "Button", true, false):
			if control.text == "Debug":
				buttons.append(control)
		assert(buttons.size() == 1, "Reuse existing Debug; do not duplicate it")
		assert(not scene.template_debug_details.visible)
		buttons[0].pressed.emit()
		assert(scene.template_debug_details.visible)
		var text = scene.template_debug_details.text
		assert("Template: " in text and path in text and scene.get_script().resource_path in text)
		if selection[0] == 0 and selection[1] >= 5:
			assert(scene.get_script().resource_path == "res://scripts/practice_%s.gd" % global.get_practice().interaction_type)
		if selection[0] == 2:
			assert("Template: Listening" in text and "dedicated Listening template" in text)
			assert("practice_pitch_identify_drill.gd" not in text)
		scene.queue_free()
		await process_frame
	global.file_data = before
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Template Debug passed: one shared/existing Debug button, actual template/scene/script and listening/review mode identification.")
	quit()
