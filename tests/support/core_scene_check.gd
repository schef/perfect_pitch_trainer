extends RefCounted

## Shared check for source-specific suites: preserve their source/formula/plan
## assertions, but exercise the current UI instead of retired implementations.
static func check(tree: SceneTree, source: Dictionary):
	var global = tree.root.get_node("Global")
	var original = source.duplicate(true)
	var progress = global.file_data.duplicate(true)
	var persistence = global.phone_progress_persistence
	global.phone_progress_persistence = false
	var selected = false
	for m in global.root.masterclasses.size():
		for p in global.root.masterclasses[m].practices.size():
			if is_same(global.root.masterclasses[m].practices[p], source):
				global.set_masterclass_index(m)
				global.set_practice_index(p)
				selected = true
				break
		if selected:
			break
	assert(selected, "Source-specific checks require the actual curriculum entry")
	var routing = load("res://scripts/practice_interaction.gd")
	var scene = load(routing.scene_path(source)).instantiate()
	tree.root.add_child(scene)
	for i in 4:
		await tree.process_frame
	assert(scene.is_node_ready())
	if global.has_core_view():
		assert(global.get_practice().has("core_review"))
		assert(not scene.batch.question.is_empty() and not scene.batch.anwser.is_empty())
		assert(scene.session_is_open(), "Deferred special behavior is ordinary open practice")
		assert(not scene.has_method("toggle_speed"))
	assert(source == original, "Rendering must not rewrite source rules")
	scene.queue_free()
	await tree.process_frame
	assert(not global.has_core_view())
	global.file_data = progress
	global.phone_progress_persistence = persistence
