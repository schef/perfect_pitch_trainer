extends SceneTree

var presses := 0

func _initialize():
	call_deferred("run")

func settle():
	for i in 8:
		await process_frame

func pointer_down(position: Vector2):
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = position
	Input.parse_input_event(event)

func pointer_up(position: Vector2):
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	Input.parse_input_event(event)

func run():
	root.size = Vector2i(540, 960)
	Input.emulate_touch_from_mouse = true
	Input.emulate_mouse_from_touch = true
	root.get_node("TouchControls").touch_mode = true
	var display = load("res://components/display.tscn").instantiate()
	root.add_child(display)
	var scroll = display.get_node("ScrollContainer")
	var list = display.get_node("ScrollContainer/MarginContainer/VBoxContainer/ScrollArray")
	for i in 20:
		var button = load("res://components/button.tscn").instantiate()
		button.text = "Choice %d" % i
		button.pressed.connect(func(): presses += 1)
		list.add_child(button)
	await settle()
	scroll.scroll_vertical = 300
	await settle()
	var scale = Vector2(root.size) / root.get_visible_rect().size
	var button = list.get_child(1)
	for test_case in [
		{"toggle": false, "selected": false},
		{"toggle": true, "selected": false},
		{"toggle": true, "selected": true},
	]:
		presses = 0
		button.toggle_mode = test_case.toggle
		if test_case.toggle:
			button.set_pressed_no_signal(test_case.selected)
		scroll.scroll_vertical = 300
		await settle()
		var position = button.get_global_rect().get_center() * scale
		var old_scroll = scroll.scroll_vertical
		var original_normal = button.get_theme_stylebox("normal")
		var original_pressed = button.get_theme_stylebox("pressed")
		var expected_style = original_pressed if test_case.selected else original_normal
		var original_tint = button.self_modulate
		pointer_down(position)
		await process_frame
		assert(button.self_modulate == original_tint, "Feedback must wait to distinguish taps from scrolling")
		assert(button.get_theme_stylebox("pressed") == expected_style, "Touching before a swipe must not light up the button")
		assert(button.get_theme_stylebox("normal") == expected_style, "Selected instruments must stay highlighted during touch")
		for i in 5:
			var event = InputEventMouseMotion.new()
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
			position.y -= 30
			event.position = position
			event.relative = Vector2(0, -30)
			event.velocity = Vector2(0, -300)
			Input.parse_input_event(event)
			await process_frame
		pointer_up(position)
		await settle()
		assert(scroll.scroll_vertical > old_scroll + 100, "A swipe starting on a button must scroll")
		assert(presses == 0, "Swiping must not activate the button")
		assert(button.button_pressed == test_case.selected, "Swiping must not change instrument selection")
		assert(button.get_theme_stylebox("normal") == original_normal)
		assert(button.get_theme_stylebox("pressed") == original_pressed)
		assert(not button.has_meta("touch_appearance"), "Scroll cancellation must restore button styling")
		assert(button.self_modulate == original_tint, "Swiping must not produce a release pulse")
		assert(not button.has_meta("touch_feedback"))
		scroll.scroll_vertical = 300
		await settle()
		position = button.get_global_rect().get_center() * scale
		pointer_down(position)
		await process_frame
		pointer_up(position)
		await process_frame
		await process_frame
		assert(button.self_modulate != original_tint, "Quick taps must produce visible feedback on release")
		await settle()
		assert(presses == 1, "An ordinary tap must still activate the button exactly once")
		assert(button.button_pressed == (test_case.toggle and not test_case.selected))
		assert(not button.has_meta("touch_appearance"), "Taps must restore selected/unselected artwork")
		assert(button.get_theme_stylebox("pressed") == original_pressed)
		await create_timer(0.25).timeout
		assert(button.self_modulate == original_tint, "Tap feedback must fade back to the original artwork")
		assert(not button.has_meta("touch_feedback"))
	# A stationary hold shows feedback after the timeout, but can still turn
	# into a scroll without activating the button or leaving a highlight.
	scroll.scroll_vertical = 300
	await settle()
	var hold_position = button.get_global_rect().get_center() * scale
	var hold_tint = button.self_modulate
	var hold_presses = presses
	pointer_down(hold_position)
	await create_timer(0.15).timeout
	assert(button.self_modulate != hold_tint, "Stationary touches should highlight after 100 ms")
	for i in 5:
		var event = InputEventMouseMotion.new()
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		hold_position.y -= 30
		event.position = hold_position
		event.relative = Vector2(0, -30)
		Input.parse_input_event(event)
		await process_frame
	pointer_up(hold_position)
	await create_timer(0.25).timeout
	assert(presses == hold_presses)
	assert(button.self_modulate == hold_tint)
	assert(not button.has_meta("touch_feedback"))
	# A second quick tap must restart the fade, not compound the tint or let
	# the first touch's delayed timer overwrite the newer feedback.
	scroll.scroll_vertical = 300
	await settle()
	var rapid_position = button.get_global_rect().get_center() * scale
	var rapid_presses = presses
	for i in 2:
		pointer_down(rapid_position)
		await process_frame
		pointer_up(rapid_position)
		await create_timer(0.04).timeout
		assert(button.self_modulate != hold_tint)
	assert(presses == rapid_presses + 2)
	await create_timer(0.3).timeout
	assert(button.self_modulate == hold_tint)
	assert(not button.has_meta("touch_feedback"))
	# Navigation may remove a button before its delayed timer fires.
	var temporary = Button.new()
	root.add_child(temporary)
	root.get_node("TouchControls").begin_touch_feedback(temporary)
	temporary.queue_free()
	await create_timer(0.15).timeout
	var coverage = load("res://components/comment.tscn").instantiate()
	coverage.text = "Coverage and source information. Swipe this text to scroll the entire page.\n".repeat(60)
	list.add_child(coverage)
	list.move_child(coverage, 0)
	await settle()
	scroll.scroll_vertical = 500
	await settle()
	assert(coverage.mouse_filter == Control.MOUSE_FILTER_PASS)
	assert(not coverage.scroll_active)
	var text_position = Vector2(root.size.x * 0.5, root.size.y * 0.65)
	var old_scroll = scroll.scroll_vertical
	var old_presses = presses
	pointer_down(text_position)
	for i in 5:
		var event = InputEventMouseMotion.new()
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		text_position.y -= 30
		event.position = text_position
		event.relative = Vector2(0, -30)
		event.velocity = Vector2(0, -300)
		Input.parse_input_event(event)
		await process_frame
	pointer_up(text_position)
	await settle()
	assert(scroll.scroll_vertical > old_scroll + 100, "Swiping coverage text must scroll the page")
	assert(presses == old_presses)
	display.queue_free()
	await process_frame
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Touch scrolling passed: delayed press, quick-tap fade, scroll cancellation, selected artwork and button/text gestures.")
	quit()
