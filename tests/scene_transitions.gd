extends SceneTree

var watching := false
var observed_frames := 0

func _initialize():
	call_deferred("run")

func check_frame():
	if not watching:
		return
	observed_frames += 1
	assert(is_instance_valid(current_scene), "No frame may have an empty current scene")
	assert(current_scene.is_inside_tree() and current_scene.is_node_ready())
	var display = current_scene.get_node("Display")
	assert(display.is_visible_in_tree(), "A menu/practice must remain visible during navigation")

func settle():
	for i in 8:
		await process_frame

func run():
	root.size = Vector2i(540, 960)
	var global = root.get_node("Global")
	global.reset_practice_index()
	global.reset_masterclass_index()
	change_scene_to_file("res://scenes/root.tscn")
	await settle()
	process_frame.connect(check_frame)
	RenderingServer.frame_pre_draw.connect(check_frame)
	watching = true
	for iteration in 3:
		var previous = current_scene
		current_scene.on_button_pressed(0)
		assert(current_scene == previous and previous.is_inside_tree(), "Old menu must stay attached until replacement")
		assert(global.change_scene_to_file("res://scenes/root.tscn") == ERR_BUSY, "Reject duplicate scene switches")
		await settle()
		assert(current_scene.scene_file_path == "res://scenes/masterclass.tscn")
		assert(not is_instance_valid(previous), "Old scene must be freed")
		current_scene.on_button_pressed(1) # Tests / Comments: no score writes.
		await settle()
		assert(current_scene.scene_file_path == "res://scenes/practice_comments.tscn")
		global.navigate_back()
		await settle()
		assert(current_scene.scene_file_path == "res://scenes/masterclass.tscn")
		global.navigate_back()
		await settle()
		assert(current_scene.scene_file_path == "res://scenes/root.tscn")
	watching = false
	current_scene.queue_free()
	await process_frame
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Scene transitions passed: no empty scene at %d frame boundaries, duplicate guard, old-scene cleanup and Back." % observed_frames)
	quit()
