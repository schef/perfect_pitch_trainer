extends SceneTree

const Interaction = preload("res://scripts/practice_interaction.gd")

func _initialize():
	call_deferred("run")

func run():
	var global = root.get_node("Global")
	var menu = global.get_masterclass_by_id(0)
	assert(menu.practices.size() == 9)
	var types = {}
	for practice in menu.practices:
		assert(practice.id <= 8)
		if practice.has("interaction_type"):
			types[practice.interaction_type] = true
	assert(types.size() == 7)
	load("res://scripts/practice_test_catalog.gd").apply(global.root, true)
	var ids = []
	for practice in menu.practices:
		assert(not practice.id in ids)
		ids.append(practice.id)
		if practice.practiceType in Interaction.SUPPORT:
			continue
		assert(types.has(practice.interaction_type))
		assert(Interaction.validate(practice).is_empty())
		await load("res://tests/support/core_scene_check.gd").check(self, practice)
	assert(menu.practices.size() == 21 and not ids.has(9) and not ids.has(10))
	var invalid = global.get_practice_by_id(0, 12).duplicate(true)
	invalid.phone.count = 2
	assert(not Interaction.validate(invalid).is_empty())
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Interaction types passed: seven visible core types and all retained configuration variants route through current templates, not archived screens.")
	quit()
