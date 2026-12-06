extends SceneTree

const Adapter = preload("res://scripts/core_practice_adapter.gd")
const Interaction = preload("res://scripts/practice_interaction.gd")

func _initialize():
	call_deferred("run")

func run():
	var global = root.get_node("Global")
	global.phone_progress_persistence = false
	var saved = global.file_data.duplicate(true)
	global.file_data = {}
	var reviewed = 0
	var count = 0
	var types = {}
	var renderers = {}
	for m in global.root.masterclasses.size():
		global.set_masterclass_index(m)
		for p in global.get_masterclass().practices.size():
			global.set_practice_index(p)
			var source = global.get_practice()
			if source.practiceType in Interaction.SUPPORT:
				continue
			var original = source.duplicate(true)
			var path = Interaction.scene_path(source)
			if source.interaction_type in [Interaction.JUDGMENT, Interaction.ADJUSTMENT, Interaction.ASSOCIATION, Interaction.EXPLORATION]:
				assert(source.practiceType == source.interaction_type.to_upper(), "Distinct interactions must declare their own template")
			renderers[path] = true
			assert(path == Adapter.scene_path(source), "Every playable activity must use a core template")
			if source.get("source_practice_id") == "master-class-02-p01":
				assert(path == "res://scenes/practice_listening.tscn", "Class 2 uses the dedicated Listening template")
				assert(source.phone.pool == [3, 6], "Keep the source F-sharp/E-flat collection")
			var scene = load(path).instantiate()
			root.add_child(scene)
			await process_frame
			if Adapter.needs_review(source):
				reviewed += 1
				assert(global.get_practice().has("core_review"))
				if global.get_practice().get("controls", {}).get("mode") != "listen_only":
					assert("Needs review" in scene.subtitle.text)
				assert("NEEDS REVIEW" in scene.get_practice_info_text())
				if global.get_practice().get("controls", {}).get("mode") != "listen_only":
					assert(not scene.batch.question.is_empty() and not scene.batch.anwser.is_empty())
				assert(not global.get_practice().has("phone"), "No alternate phone engine behind core naming/recall/extraction")
				assert(not scene.has_method("toggle_speed"), "Speed is learner-paced, not a timer")
				var before_progress = global.file_data.duplicate(true)
				global.set_score(1, false, false)
				assert(not global.is_practice_finished(global.get_masterclass().id, source.id), "Simplified practice cannot pass original verification")
				var after_progress = global.file_data.duplicate(true)
				assert(after_progress.has("review_practice_progress"))
				after_progress.erase("review_practice_progress")
				before_progress.erase("review_practice_progress")
				assert(before_progress == after_progress, "Simplified scores must not change existing source verification")
				global.file_data = {}
			else:
				assert(not global.has_core_view())
			types[source.interaction_type] = true
			assert(source == original, "Source definitions must not be rewritten")
			count += 1
			scene.queue_free()
			await process_frame
			assert(not global.has_core_view())
			assert(global.get_practice() == original)
	assert(types.size() == 7 and reviewed > 0)
	assert(renderers.size() == 8, "Seven distinct practice templates plus unscored Listening")
	for filename in DirAccess.get_files_at("res://scenes"):
		if not filename.begins_with("practice_") or not filename.ends_with(".tscn"):
			continue
		var kind = filename.trim_prefix("practice_").trim_suffix(".tscn").to_upper()
		if kind in Interaction.SUPPORT or kind == "INFO":
			continue
		assert(renderers.has("res://scenes/" + filename), "No unused/alternate practice scene may remain: " + filename)
	global.file_data = saved
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Core templates passed: %d activities use seven core interactions; %d simplified review views; original definitions/progress preserved; no automatic speed timer." % [count, reviewed])
	quit()
