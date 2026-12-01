extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var global = root.get_node("Global")
	var count = 0
	for lesson in global.root.masterclasses:
		for practice in lesson.practices:
			assert(not practice.has("practiceBatch"), "No stored question banks")
			assert(not practice.has("generation"), "Loader must adapt generation configuration")
			count += 1
	global.set_masterclass_index(0)
	var rng = global.rng
	rng.seed = 12345
	for practice_id in [2, 3, 4]:
		global.set_practice_index(practice_id)
		for i in 100:
			var batch = global.get_random_practice_batch()
			assert(batch.has("question") and batch.has("anwser"))
			assert(batch.anwser.size() == 1 and batch.anwser[0].size() == 1)
			if practice_id == 3:
				assert(batch.question[0].size() == 2)
				assert(batch.anwser[0][0] == batch.question[0][0])
			elif practice_id == 4:
				assert(batch.question.size() == 2 and batch.question[0].size() == 3)
				assert(batch.anwser[0] == batch.question[1])
			else:
				assert(batch.anwser == batch.question)
	root.get_node("MidiPlayer").synth.queue_free()
	await create_timer(0.25).timeout
	print("Curriculum definitions passed: %d entries, no question banks, runtime test generators." % count)
	quit()
