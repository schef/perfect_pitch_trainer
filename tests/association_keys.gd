extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var global = root.get_node("Global")
	root.size = Vector2i(540, 960)
	global.phone_progress_persistence = false
	global.file_data = {}
	global.set_masterclass_index(0)
	global.set_practice_index(7)
	var scene = load("res://scenes/practice_personal_association.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var keys = scene.color_keys
	assert(scene.keyboard.scene_file_path == "res://components/keyboard.tscn", "Use the original keyboard arrangement")
	assert(keys.size() == 13, "Both C occurrences need their own keys")
	for key in keys:
		assert(key.scene_file_path in ["res://components/key_white.tscn", "res://components/key_black.tscn"])
		assert(key.get_theme_stylebox("normal") is StyleBoxTexture)
	var untouched_color = keys[1].get_theme_stylebox("normal").modulate_color
	scene.select_color_tone(0)
	scene.save_color(Color.RED)
	scene.select_color_tone(12)
	scene.save_color(Color.BLUE)
	assert(keys[0].get_theme_stylebox("normal").modulate_color == Color.RED)
	assert(keys[12].get_theme_stylebox("normal").modulate_color == Color.BLUE)
	assert(keys[1].get_theme_stylebox("normal").modulate_color == untouched_color, "Colors must not alter other keys' shared resources")
	assert(keys[0].modulate == Color.WHITE, "Do not tint lettering with the key background")
	keys[0].pressed.emit()
	assert(scene.color_index == 0 and scene.color_picker.color == Color.RED)
	scene.keyboard.get_key_node("KEY_CIS").pressed.emit()
	assert(scene.color_index == 1, "Shared keyboard selects the matching chart occurrence")
	scene.save_color(Color.GREEN)
	assert(keys[1].get_theme_stylebox("normal").modulate_color == Color.GREEN, "Black keys must also display chosen colors")
	keys[12].pressed.emit()
	assert(scene.color_index == 12 and scene.color_picker.color == Color.BLUE)
	scene.play_question()
	assert(not root.get_node("MidiPlayer").noteActionQueue.is_empty())
	scene.queue_free()
	await process_frame
	scene = load("res://scenes/practice_personal_association.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	keys = scene.color_keys
	assert(keys[0].get_theme_stylebox("normal").modulate_color == Color.RED)
	assert(keys[12].get_theme_stylebox("normal").modulate_color == Color.BLUE)
	assert(keys[1].get_theme_stylebox("normal").modulate_color == Color.GREEN)
	for window_size in [Vector2i(540, 960), Vector2i(360, 800)]:
		root.size = window_size
		var height = -1.0
		var keyboard_y = -1.0
		for index in 13:
			scene.select_color_tone(index)
			for i in 4:
				await process_frame
			for control in [scene.prompt, scene.keyboard.textbox]:
				var supported = control.get_theme_font("font").get_supported_chars()
				for character in control.text:
					assert(character == " " or character in supported, "Note names must not need a fallback font: " + control.text)
			if height < 0:
				height = scene.prompt.size.y
				keyboard_y = scene.keyboard.global_position.y
			assert(is_equal_approx(scene.prompt.size.y, height), "Accidentals must not alter the prompt row height")
			assert(is_equal_approx(scene.keyboard.global_position.y, keyboard_y), "Selecting a sharp/flat must not move the keyboard")
	scene.queue_free()
	await process_frame
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Association keys passed: existing key artwork, 13 independent colors, readable untinted text, playback and saved-color restoration.")
	quit()
