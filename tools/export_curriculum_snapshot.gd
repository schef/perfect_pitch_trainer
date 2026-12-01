extends SceneTree

# Migration input only: exports the currently loaded definitions, never progress.
func _initialize():
	call_deferred("run")

func run():
	var args = OS.get_cmdline_user_args()
	assert(args.size() == 1, "Pass an output path after --")
	var file = FileAccess.open(args[0], FileAccess.WRITE)
	assert(file != null)
	var snapshot = root.get_node("Global").root.duplicate(true)
	# Freeze effective policies as explicit data before removing legacy inference.
	for lesson in snapshot.masterclasses:
		for practice in lesson.practices:
			if practice.has("phone"):
				practice.verification = preload("res://scripts/verification_policy.gd").for_practice(practice)
	file.store_string(JSON.stringify(snapshot, "  "))
	file.close()
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	quit()
