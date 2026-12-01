extends SceneTree

func _initialize():
	call_deferred("run")

func settle():
	for i in 8:
		await process_frame

func tap_and_wait(button: Button):
	var scene = current_scene
	var base = button.self_modulate
	button.pressed.emit()
	await process_frame
	await process_frame
	assert(current_scene == scene, "Navigation must allow time for quick-tap feedback")
	assert(button.self_modulate != base, "The old screen must show feedback before leaving")
	await create_timer(0.2).timeout
	await settle()

func run():
	root.size = Vector2i(540, 960)
	var global = root.get_node("Global")
	root.get_node("TouchControls").touch_mode = true
	global.menu_scroll_positions.clear()
	global.reset_practice_index()
	global.reset_masterclass_index()
	change_scene_to_file("res://scenes/root.tscn")
	await settle()
	current_scene.scroll_container.scroll_vertical = 400
	await settle()
	var root_position = current_scene.scroll_container.scroll_vertical
	assert(root_position > 0)
	await tap_and_wait(current_scene.scroll_array.get_child(5))
	assert(current_scene.scene_file_path == "res://scenes/masterclass.tscn")
	var selected_class = global.masterclass_index
	current_scene.scroll_container.scroll_vertical = 600
	await settle()
	var class_position = current_scene.scroll_container.scroll_vertical
	assert(class_position > 0)
	# Open Comments, not a scored drill: navigation tests must not save scores.
	await tap_and_wait(current_scene.scroll_array.get_child(2))
	assert(global.practice_index >= 0)
	global.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()
	assert(current_scene.scene_file_path == "res://scenes/masterclass.tscn")
	assert(current_scene.scroll_container.scroll_vertical == class_position, "Back must restore the lesson menu position")
	global.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()
	assert(current_scene.scene_file_path == "res://scenes/root.tscn")
	assert(current_scene.scroll_container.scroll_vertical == root_position, "Back must restore the main menu position")
	await tap_and_wait(current_scene.scroll_array.get_child(selected_class))
	assert(current_scene.scroll_container.scroll_vertical == class_position)
	global.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()
	await tap_and_wait(current_scene.scroll_array.get_child(0))
	assert(current_scene.scroll_container.scroll_vertical == 0, "Other lessons must have independent positions")
	current_scene.queue_free()
	await process_frame
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Menu navigation passed: visible feedback before navigation, root/lesson scroll restoration and independent positions.")
	quit()
