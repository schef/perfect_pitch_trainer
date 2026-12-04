extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	root.size = Vector2i(540, 960)
	var global = root.get_node("Global")
	global.reset_practice_index()
	global.set_masterclass_index(0)
	var menu = load("res://scenes/masterclass.tscn").instantiate()
	var start = Time.get_ticks_usec()
	root.add_child(menu)
	await process_frame
	await process_frame
	var elapsed = (Time.get_ticks_usec() - start) / 1000.0
	for control in menu.scroll_array.get_children():
		if not control is Button:
			continue
		assert("[optional]" not in control.text, "Optional metadata must not clutter practice names")
		if not control.text.is_empty():
			assert(control.text.begins_with("0.") and not control.text.begins_with("0.0."), "Display class.practice, not a decimal class ID")
		var supported = control.get_theme_font("font").get_supported_chars()
		for character in control.text:
			assert(character == " " or character in supported, "Tests menu must not trigger missing-glyph fallback: " + control.text)
	var button = menu.generate_button(100, "Example · configuration", "on_button_pressed")
	assert(button.text == "Example - configuration")
	button.free()
	menu.queue_free()
	await process_frame
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	# Report timings, but test glyph coverage rather than a machine-specific limit.
	print("Menu font passed: all Tests button glyphs supported; menu + two frames %.1f ms." % elapsed)
	quit()
