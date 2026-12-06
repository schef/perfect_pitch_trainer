extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var global = root.get_node("Global")
	var count = 0
	for lesson in global.root.masterclasses:
		if lesson.id == 0:
			continue
		for practice in lesson.practices:
			if not practice.has("phone"):
				continue
			var info = practice.info.duplicate(true)
			await load("res://tests/support/core_scene_check.gd").check(self, practice)
			assert(practice.info == info, "Source evidence remains unchanged")
			count += 1
	assert(count == 78)
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Configured practices passed: 78 source configurations use current templates; source evidence and original progress preserved.")
	quit()
