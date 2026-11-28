extends RefCounted

## Phone delivery is a separate overlay: the archived source Info stays intact.
## Explicit source IDs, never title parsing or menu positions, select adaptations.
const ALL = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
const WHITE = [0, 2, 4, 5, 7, 9, 11]
const OPEN_STRINGS = [40, 45, 50, 55, 59, 64]

static func profile(source_id: String) -> Dictionary:
	var p = {"mode": "listen", "pool": ALL.duplicate(), "count": 1,
		"low": 48, "high": 72, "presentation": "simultaneous",
		"instructions": "Play, listen, and imagine the tone. Replay whenever you need.",
		"configurable": true}
	match source_id:
		"master-class-02-p01", "master-class-03-p04":
			p.pool = [3, 6]
		"master-class-03-p01":
			p.pool = [3, 6, 8]
			p.high = 84
		"master-class-03-p02":
			p.pool = [3, 6]
			p.mode = "chords"
		"master-class-03-p03":
			p.mode = "handbook"
			p.pool = [3, 6]
		"master-class-04-p01":
			p.mode = "colors"
			p.instructions = "Listen to each tone from C to the next C. Choose your own color for each occurrence; the two Cs can have different colors."
		"master-class-05-p02":
			p.mode = "name"
			p.exact_notes = OPEN_STRINGS.duplicate()
		"master-class-05-p03":
			p.mode = "sing"
			p.count = 2
			p.spans = [3, 4]
		"master-class-05-p04":
			p.mode = "meditate"
			p.pool = [0, 2]
		"master-class-06-p02":
			p.mode = "sing"
			p.count = 2
			p.spans = [1, 2]
		"master-class-06-p04", "master-class-06-p06", "master-class-06-p08", "master-class-06-p10":
			p.mode = "sing"
			p.count = 3 if source_id in ["master-class-06-p08", "master-class-06-p10"] else 2
			p.min_span = 13 if source_id in ["master-class-06-p06", "master-class-06-p10"] else 1
			p.max_span = 24 if p.min_span == 13 else 12
			p.low = 40
		"master-class-06-p11", "master-class-07-p05":
			p.mode = "recall"
			p.pool = [0, 2] if source_id == "master-class-06-p11" else [0]
		"master-class-06-p12", "master-class-06-p13", "master-class-06-p14":
			p.mode = "name"
			p.pool = [0, 2]
			p.count = 1 if source_id == "master-class-06-p12" else 2
			p.presentation = "sequential" if source_id == "master-class-06-p14" else "simultaneous"
		"master-class-07-p02", "master-class-07-p03":
			p.mode = "sing" if source_id == "master-class-07-p02" else "name"
			p.count = 2
			p.exact_notes = OPEN_STRINGS.duplicate()
		"master-class-07-p06", "master-class-07-p09":
			p.mode = "name" if source_id == "master-class-07-p06" else "recall"
			p.pool = [0, 2, 4]
		"master-class-08-p04", "master-class-08-p05":
			p.mode = "name"
			var capo = 1 if source_id == "master-class-08-p04" else 5
			p.exact_notes = []
			for note in OPEN_STRINGS:
				p.exact_notes.append(note + capo)
			p.instructions = "The phone plays capo-transposed open strings. Name their sounding pitches. Switch between one and two tones below."
		"master-class-11-p23", "master-class-11-p24":
			p.mode = "name"
			p.pool = [0, 2, 4, 7]
			p.duration = 1800 if source_id == "master-class-11-p23" else 250
		"master-class-11-p25", "master-class-16-p11", "master-class-17-p01":
			p.mode = "speed"
			p.pool = [0, 2, 4, 7] if source_id == "master-class-11-p25" else [0, 3, 6, 9]
			p.instructions = "Start the steady stream. Tap the note name or Don't know. The next tone arrives without waiting; choose a comfortable pace before starting."
		"master-class-11-p26", "master-class-13-p10":
			p.mode = "freeplay"
		"master-class-13-p01":
			p.mode = "meditate"
			p.pool = [0, 2]
		"master-class-13-p04":
			p.mode = "meditate"
			p.exact_notes = range(50, 63)
		"master-class-13-p08", "master-class-21-p01":
			p.mode = "chords"
		"master-class-14-p01":
			p.pool = WHITE.duplicate()
		"master-class-15-p01":
			p.mode = "readiness"
			p.pool = [0, 2]
		"master-class-16-p12", "master-class-16-p13":
			p.mode = "recall"
			p.pool = [0, 2, 4, 5, 7, 8, 9, 11] if source_id == "master-class-16-p12" else [1, 2, 4, 5, 6, 8, 9, 11]
		"master-class-17-p10", "master-class-17-p11":
			p.mode = "name"
			p.pool = [0, 2, 4, 5, 6, 7, 8, 9, 11] if source_id == "master-class-17-p10" else [0, 1, 2, 4, 5, 6, 8, 9, 11]
		"master-class-18-p01":
			p.mode = "neighbors"
		"master-class-18-p06", "master-class-18-p07":
			p.mode = "meditate"
			p.pool = [0, 2, 3, 4, 5, 6, 7, 8, 9, 11] if source_id == "master-class-18-p06" else [0, 1, 2, 3, 4, 5, 6, 8, 9, 11]
		"master-class-18-p08":
			p.mode = "name"
			p.pool = [3, 8]
		"master-class-19-p04", "master-class-19-p05", "master-class-19-p10", "master-class-19-p11":
			p.mode = "meditate"
			p.pool = [0, 2, 3, 4, 5, 6, 7, 8, 9, 11] if source_id in ["master-class-19-p04", "master-class-19-p10"] else [0, 1, 2, 3, 4, 5, 6, 8, 9, 11]
		"master-class-20-p07":
			p.mode = "meditate"
			p.count = 3
		"master-class-20-p08":
			p.mode = "name"
			p.pool = [0, 2, 3, 5, 6, 8, 9, 11]
		"master-class-21-p03", "master-class-23-p02":
			p.mode = "references"
			p.count = 2
			p.instructions = "Listen to the reference/unknown-tone pattern, then sing or imagine its tones bottom-up and check. A/D references repeat in the stated four-pair cycle; later string work lets you choose the reference and spacing."
		"master-class-21-p06", "master-class-21-p07", "master-class-22-p04", "master-class-22-p05":
			p.mode = "name"
			p.pool = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11] if source_id.begins_with("master-class-21") else ALL.duplicate()
		"master-class-22-p06", "master-class-22-p07":
			p.mode = "diminished"
			p.pool = [1, 4, 7, 10]
		"master-class-23-p01", "master-class-23-p03":
			p.mode = "name"
		"master-class-24-p02":
			p.mode = "sing"
			p.count = 4
			p.low = 36
			p.high = 84
		"master-class-24-p05", "master-class-24-p06":
			p.mode = "tune"
			p.instructions = "Tune the phone's simulated A string by ear. Listen and adjust without hearing a reference first; Check then compares it with A. This trains tuning judgment, not physical guitar technique."
		"master-class-24-p07":
			p.mode = "intonation"
			p.instructions = "Listen to a reference followed by a simulated sung tone. Judge whether the second tone is flat, in tune, or sharp. This is listening practice, not microphone grading."
		"master-class-24-p08", "master-class-24-p09":
			p.mode = "timbre"
		"master-class-24-p10":
			p.mode = "score"
			p.pool = WHITE.duplicate()
		_:
			# Class 12's team variants use the same five exercise forms as the
			# existing naming drills. Guitar pool is learner-selectable because
			# its source assignment is unresolved, not a claimed reconstruction.
			if source_id.begins_with("master-class-12-p"):
				var number = int(source_id.get_slice("-p", 1))
				if number < 15 or number > 24:
					return {}
				var form = (number - 15) % 5
				p.mode = "name"
				p.pool = [0, 2, 4, 5, 7]
				p.count = [1, 2, 2, 3, 3][form]
				p.presentation = "sequential" if form in [1, 3] else "simultaneous"
				p.choose_pool = true
				p.instructions = "Choose the sounding-pitch collection below, then practise with the phone as your partner. The displayed C/D/E/F/G starter pool is an app default, not a resolved guitar/transposition source assignment."
			else:
				return {}
	if p.instructions == "Play, listen, and imagine the tone. Replay whenever you need.":
		match p.mode:
			"sing": p.instructions = "Play the sound. Sing its tones bottom-up, then Check to hear them separately. Judge your own attempt; no microphone is used."
			"name", "diminished": p.instructions = "Play the example, then tap its note names: bottom-up for a chord, in played order for a melody. Check your answer before the next example."
			"recall": p.instructions = "Before hearing a starting tone, imagine and sing the displayed note. Check plays it; compare by ear and report your attempt."
			"meditate": p.instructions = "Listen, imagine the tones silently, sing if comfortable, then Check and compare. Take your own time."
			"freeplay": p.instructions = "Play music on the phone keyboard after ear training. Toggle chord mode to build and play chords. No external instrument is needed."
			"chords": p.instructions = "Choose a chord quality. Listen, imagine the chord and its individual tones, then Check to hear them separately."
			"neighbors": p.instructions = "Name the original tone. If uncertain, ask the phone for cumulative semitone steps up or down, then return to the original. Helped examples are practice, not unassisted answers."
			"handbook": p.instructions = "Phone listening guide: listen gently rather than forcing a color label. Imagine the tone before replaying it; compare F-sharp and E-flat. This short guide does not reproduce or replace the original handbook."
			"readiness": p.instructions = "Check that you feel rested and alert. Try a gentle listen–imagine–check warm-up, or stop and return later. No health regimen or accuracy quota is imposed."
			"timbre": p.instructions = "Choose another installed instrument sound. Listen and imagine its tones, then Check separately. The phone substitutes available sampled sounds; it does not claim to reproduce a plucked piano string."
			"score": p.instructions = "Read the generated note sequence silently and imagine each pitch. When ready, Check plays the sequence. Advance at your own pace; this is phone notation practice, not the original score."
	return p

static func apply(root: Dictionary):
	for lesson in root.masterclasses:
		for practice in lesson.practices:
			if practice.practiceType != "GUIDED_PRACTICE":
				continue
			var delivery = profile(practice.get("source_practice_id", ""))
			if delivery.is_empty():
				push_error("Missing phone adaptation: " + practice.get("source_practice_id", ""))
				continue
			practice["source_delivery_status"] = practice.get("implementation_status", "")
			practice["practiceType"] = "PHONE_PRACTICE"
			practice["implementation_status"] = "phone_adaptation"
			practice["phone"] = delivery
			practice["phone_adaptation"] = "Phone-delivered adaptation. Synthesized playback replaces external instruments and partners. Configurable defaults are app choices, not additional source requirements. Singing is self-assessed."
