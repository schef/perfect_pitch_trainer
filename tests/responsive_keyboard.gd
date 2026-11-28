extends SceneTree

func _initialize():
	call_deferred("run")

func settle():
	for i in 12:
		await process_frame

func run():
	var global = root.get_node("Global")
	var selected = false
	for m in global.root.masterclasses.size():
		for p in global.root.masterclasses[m].practices.size():
			if global.root.masterclasses[m].practices[p].practiceType == "PITCH_NAMING_DRILL":
				global.set_masterclass_index(m)
				global.set_practice_index(p)
				selected = true
				break
		if selected:
			break
	assert(selected)
	# The same scene must shrink again after opening on a wide desktop window.
	root.size = Vector2i(1400, 900)
	var scene = load("res://scenes/practice_pitch_naming_drill.tscn").instantiate()
	root.add_child(scene)
	for window_size in [Vector2i(1400, 900), Vector2i(540, 1206), Vector2i(360, 800), Vector2i(540, 960), Vector2i(1200, 800), Vector2i(540, 1206)]:
		root.size = window_size
		await settle()
		var width = root.get_visible_rect().size.x
		var margins = scene.scroll_container.get_node("MarginContainer")
		assert(margins.size.x <= width + 1, "Keyboard must not widen the page after resize")
		assert(scene.title.get_global_rect().position.x >= 0)
		assert(scene.title.get_global_rect().end.x <= width)
		for key_name in ["KEY_C", "KEY_CIS", "KEY_D", "KEY_ES", "KEY_E", "KEY_F", "KEY_FIS", "KEY_G", "KEY_AS", "KEY_A", "KEY_B", "KEY_H", "TEXTBOX"]:
			var key = scene.keyboard.get_key_node(key_name)
			assert(key.get_global_rect().position.x >= 0, "Key clipped on left: " + key_name)
			assert(key.get_global_rect().end.x <= width, "Key clipped on right: " + key_name)
		assert(scene.keyboard.textbox.custom_minimum_size.x == 428)
		print("Responsive keyboard passed: ", window_size)
	# Long answers must wrap rather than becoming another minimum-width source.
	scene.keyboard.textbox.text = "cis, es, fis, as, b, h, c, d, e, f, g, a".repeat(3)
	await settle()
	assert(scene.scroll_container.get_node("MarginContainer").size.x <= root.get_visible_rect().size.x + 1)
	scene.queue_free()
	await process_frame
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Responsive keyboard tests passed: wide-to-phone resize, all 12 keys and long answers.")
	quit()
