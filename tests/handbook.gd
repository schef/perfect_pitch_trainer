extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	root.size = Vector2i(540, 960)
	var global = root.get_node("Global")
	var original_progress = global.file_data.duplicate(true)
	for m in global.root.masterclasses.size():
		if global.root.masterclasses[m].id == 3:
			global.set_masterclass_index(m)
	global.set_practice_index(4)
	var practice = global.get_practice()
	assert(practice.id == 4 and practice.practice_uid == "master-class-03-p03")
	assert(practice.practiceType == "COMMENTS" and not practice.has("phone"))
	var source = FileAccess.get_file_as_string(practice.text_file)
	assert(source.begins_with("# Handbook"))
	assert(source.count("## Page ") == 50 and "recognition errors" in source)
	var path = load("res://scripts/practice_interaction.gd").scene_path(practice)
	assert(path == "res://scenes/practice_comments.tscn")
	change_scene_to_file(path)
	for i in 8:
		await process_frame
	var screen = current_scene
	if not screen.comments.is_ready():
		await screen.comments.finished
	assert(screen.comments.fit_content and not screen.comments.scroll_active)
	var reading = screen.comments.get_parsed_text()
	assert("Page 1" in reading and "Page 50" in reading)
	assert("recognition errors" in reading)
	assert(screen.markdown_reading("[img]not-an-image[/img]") == "[lb]img]not-an-image[lb]/img]", "Document text must not inject BBCode resources")
	assert(global.file_data == original_progress)
	global.navigate_back()
	for i in 8:
		await process_frame
	assert(current_scene.scene_file_path == "res://scenes/masterclass.tscn")
	assert(global.file_data == original_progress, "Back must not mark the handbook as read")
	current_scene.queue_free()
	await process_frame
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Handbook passed: stable 3.5 ID, Comments routing, all 50 OCR pages, scrollable reading, escaped markup and no completion writes.")
	quit()
