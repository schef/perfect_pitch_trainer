extends "res://scripts/template.gd"

const Interaction = preload("res://scripts/practice_interaction.gd")
const Verification = preload("res://scripts/verification_policy.gd")
const NAMES = ["C", "C♯", "D", "E♭", "E", "F", "F♯", "G", "A♭", "A", "B♭", "B"]
var profile: Dictionary
var notes: Array = []
var answer: Array = []
var checked = false
var recorded = false
var assisted = false
var sequence_index = 0
var neighbor_offset = 0
var tuning_cents = 0.0
var comparison_cents = 0.0
var speed_running = false
var speed_elapsed = 0.0
var speed_interval = 2.0
var speed_pending = false
var speed_correct = 0
var speed_total = 0
var chord_intervals = [0, 4, 7]
var chord_mode = false
var chord_notes: Array = []
var status: RichTextLabel
var prompt: RichTextLabel
var settings_panel: VBoxContainer
var check_button: Button
var report_buttons: Array = []
var answer_buttons: Array = []
var answer_grid: GridContainer
var colors: Dictionary = {}
var color_index = 0
var color_picker: ColorPickerButton
var previous_instrument = -1
var references = [45, 50]
var reference_gap = 1
var example_epoch = 0
var intonation_ready = false
var verification_label: RichTextLabel
var example_profile: Dictionary = {}

func init():
	profile = Global.get_practice().phone.duplicate(true)
	references = profile.get("reference_cycle", {}).get("notes", [45, 50]).duplicate()
	reference_gap = int(profile.get("reference_cycle", {}).get("gap", 1))
	previous_instrument = MidiPlayer.instrument_index
	var saved = Global.file_data.get("phone_progress", {}).get(Global.phone_progress_key(Global.get_practice()), {})
	colors = saved.get("colors", {}).duplicate(true)

func init_header():
	title.text = Global.get_title()
	subtitle.text = Interaction.LABELS[profile.interaction]

func text_block(text: String, node_name: String) -> RichTextLabel:
	var body = RichTextLabel.new()
	body.name = node_name
	body.text = text
	body.fit_content = true
	body.scroll_active = false
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size", 32)
	scroll_array.add_child(body)
	return body

func action(text: String, node_name: String, callback: Callable, parent: Node = null) -> Button:
	var control = button.instantiate()
	control.name = node_name
	control.text = text
	control.set_theme(load("res://assets/btn_v1.tres"))
	if parent is GridContainer:
		control.add_theme_font_size_override("font_size", 32)
		control.custom_minimum_size = Vector2(0, 90)
		for state in ["normal", "hover", "pressed", "disabled"]:
			var style = control.get_theme_stylebox(state).duplicate()
			style.content_margin_left = 8
			style.content_margin_right = 8
			style.content_margin_top = 12
			style.content_margin_bottom = 12
			control.add_theme_stylebox_override(state, style)
	control.pressed.connect(callback)
	(parent if parent != null else scroll_array).add_child(control)
	return control

func init_scroll_array():
	scroll_array.add_child(generate_button(-1, "<-", "on_button_pressed"))
	# A short action statement is visible; evidence and technical notes stay in Info.
	text_block(profile.instructions, "PhoneInstructions")
	prompt = text_block("", "PhonePrompt")
	status = text_block("", "PhoneStatus")
	verification_label = text_block("", "VerificationStatus")
	var type = profile.interaction
	if type == Interaction.ASSOCIATION:
		build_colors()
	elif type == Interaction.EXPLORATION:
		build_freeplay()
	elif type == Interaction.ADJUSTMENT:
		action("Listen to string", "ListenString", play_tuning)
		action("Lower pitch", "TuneDown", adjust_tuning.bind(-5.0))
		action("Raise pitch", "TuneUp", adjust_tuning.bind(5.0))
		check_button = action("Check against " + note_text([profile.target_midi]), "Check", check_tuning)
		action("New tuning attempt", "Next", next_example)
		if profile.get("choose_timbre", false):
			for index in MidiPlayer.INSTRUMENTS.size():
				action(MidiPlayer.INSTRUMENTS[index].name, "Timbre%d" % index, select_timbre.bind(index))
	elif type == Interaction.JUDGMENT:
		action("Play reference and test tone", "Play", play_intonation)
		for index in 3:
			action(["Flat", "In tune", "Sharp"][index], "Intonation%d" % index, judge_intonation.bind(index - 1))
		action("Next example", "Next", request_next)
	else:
		action("Play example", "Play", play_question)
		if profile.get("timing", "manual") == "continuous":
			action("Start / stop steady stream", "SpeedToggle", toggle_speed)
			action("Don't know", "Skip", skip_speed)
		if type == Interaction.NAMING:
			build_answer_keys()
			action("Clear answer", "Clear", clear_answer)
		check_button = action("Check / hear separate tones", "Check", check_answer)
		if type in [Interaction.MEDITATION, Interaction.EXTRACTION]:
			report_buttons.append(action("Matched (self-check)", "SelfCorrect", report_self.bind(true)))
			report_buttons.append(action("Needs work (self-check)", "SelfIncorrect", report_self.bind(false)))
		if profile.get("semitone_help", false):
			action("Half step up", "HelpUp", neighbor.bind(1))
			action("Half step down", "HelpDown", neighbor.bind(-1))
			action("Original tone", "HelpOriginal", neighbor.bind(0))
		if profile.has("collections"):
			for index in profile.collections.size():
				action("Separate diminished set %d" % (index + 1), "Set%d" % index, select_diminished.bind(index))
		if profile.has("chord_qualities"):
			var qualities = profile.chord_qualities
			for quality in qualities:
				action(quality, "Quality" + quality, select_chord.bind(qualities[quality]))
		if profile.get("choose_timbre", false):
			for index in MidiPlayer.INSTRUMENTS.size():
				action(MidiPlayer.INSTRUMENTS[index].name, "Timbre%d" % index, select_timbre.bind(index))
		action("Next example", "Next", request_next)
	if type in [Interaction.MEDITATION, Interaction.EXTRACTION, Interaction.NAMING]:
		build_settings()
	next_example()

func build_answer_keys():
	answer_grid = GridContainer.new()
	answer_grid.name = "AnswerKeys"
	answer_grid.columns = 3
	scroll_array.add_child(answer_grid)
	for pitch in 12:
		answer_buttons.append(action(NAMES[pitch], "Answer%d" % pitch, enter_note.bind(pitch), answer_grid))

func build_settings():
	action("Practice options / note collection", "Options", toggle_settings)
	settings_panel = VBoxContainer.new()
	settings_panel.name = "PhoneOptions"
	settings_panel.visible = profile.get("choose_pool", false)
	scroll_array.add_child(settings_panel)
	var explanation = Label.new()
	explanation.text = "App choices, not source quotas. Select sounding pitches;\nblue means included. Options apply to the next example."
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings_panel.add_child(explanation)
	if profile.has("exact_notes"):
		var exact_label = Label.new()
		exact_label.text = "Fixed string/fret pitches: " + note_text(profile.exact_notes)
		exact_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		settings_panel.add_child(exact_label)
	else:
		var grid = GridContainer.new()
		grid.columns = 3
		settings_panel.add_child(grid)
		for pitch in 12:
			var control = action(NAMES[pitch], "Pool%d" % pitch, toggle_pool.bind(pitch), grid)
			control.modulate = Color.SKY_BLUE if pitch in profile.pool else Color.WHITE
	if not profile.has("spans") and not profile.get("silent_first", false) and profile.get("timing", "manual") != "continuous" and not profile.get("semitone_help", false) and not profile.has("reference_cycle") and profile.get("stimulus", "audio") != "note_sequence":
		for count in range(1, 6):
			action("%d tone(s)" % count, "Count%d" % count, set_count.bind(count), settings_panel)
		action("Chord / melody", "Presentation", toggle_presentation, settings_panel)
	if not profile.has("exact_notes"):
		action("Lower register", "RegisterDown", shift_register.bind(-12), settings_panel)
		action("Higher register", "RegisterUp", shift_register.bind(12), settings_panel)
	if profile.get("timing", "manual") == "continuous":
		for seconds in [1.0, 2.0, 3.0, 5.0]:
			action("Pace: %.0f seconds" % seconds, "Pace%d" % int(seconds), set_pace.bind(seconds), settings_panel)
	if profile.get("choose_reference", false):
		for reference in [45, 50, 55, 59, 64]:
			action("Reference " + note_text([reference]), "Ref%d" % reference, set_reference.bind(reference), settings_panel)
		for gap in [1, 2, 4, 8]:
			action("%d unknown pairs between references" % gap, "Gap%d" % gap, set_reference_gap.bind(gap), settings_panel)

func toggle_settings():
	settings_panel.visible = not settings_panel.visible

func stop_speed():
	speed_running = false
	speed_pending = false
	MidiPlayer.allNotesOff()

func toggle_pool(pitch: int):
	stop_speed()
	if pitch in profile.pool:
		if profile.pool.size() == 1:
			return
		profile.pool.erase(pitch)
	else:
		profile.pool.append(pitch)
	var control = settings_panel.find_child("Pool%d" % pitch, true, false)
	control.modulate = Color.SKY_BLUE if pitch in profile.pool else Color.WHITE
	status.text = "Collection: " + classes_text(profile.pool) + ". Press Next to apply."

func set_count(count: int):
	stop_speed()
	profile.count = count
	status.text = "%d tones selected. Press Next to apply." % count

func toggle_presentation():
	stop_speed()
	profile.presentation = "sequential" if profile.presentation == "simultaneous" else "simultaneous"
	status.text = profile.presentation.capitalize() + " selected. Press Next to apply."

func shift_register(delta: int):
	stop_speed()
	var low = clampi(profile.low + delta, 24, 84)
	profile.high += low - profile.low
	profile.low = low
	status.text = "Register %d–%d MIDI. Press Next to apply." % [profile.low, profile.high]

func set_pace(seconds: float):
	stop_speed()
	speed_interval = seconds
	status.text = "Pace %.0f seconds. Start the stream when ready." % seconds

func set_reference(reference: int):
	references = [reference, reference]
	profile.reference_cycle.notes = references.duplicate()
	sequence_index = 0
	next_example()

func set_reference_gap(gap: int):
	reference_gap = gap
	profile.reference_cycle.gap = gap
	sequence_index = 0
	next_example()

func select_chord(intervals: Array):
	chord_intervals = intervals.duplicate()
	next_example()

func select_diminished(index: int):
	profile.pool = profile.collections[index].duplicate()
	next_example()

func select_timbre(index: int):
	MidiPlayer.select_instrument(index, false)
	status.text = "Sound: " + MidiPlayer.INSTRUMENTS[index].name

func make_notes() -> Array:
	if profile.interaction in [Interaction.ADJUSTMENT, Interaction.JUDGMENT]:
		return [profile.target_midi]
	if profile.interaction == Interaction.ASSOCIATION:
		return [profile.occurrences[color_index]]
	if profile.get("stimulus", "audio") == "note_sequence":
		var melody: Array = []
		for i in profile.count:
			melody.append(60 + profile.pool[Global.rng.randi_range(0, profile.pool.size() - 1)])
		return melody
	if profile.has("chord_qualities"):
		var root_note = 48 + profile.pool[Global.rng.randi_range(0, profile.pool.size() - 1)]
		var chord: Array = []
		for interval in chord_intervals:
			chord.append(root_note + interval)
		return chord
	if profile.has("exact_notes"):
		var available: Array = profile.exact_notes.duplicate()
		var selected: Array = []
		for i in mini(profile.count, available.size()):
			var index = Global.rng.randi_range(0, available.size() - 1)
			selected.append(available.pop_at(index))
		selected.sort()
		return selected
	if profile.has("spans"):
		var bottom = Global.rng.randi_range(48, 67)
		return [bottom, bottom + profile.spans[Global.rng.randi_range(0, profile.spans.size() - 1)]]
	# Reuse the existing generator for singles, melodic/harmonic doubles,
	# triples and fours. Five-note extension samples unique MIDI candidates.
	if profile.count <= 4:
		# Reject impossible learner settings before invoking the generator.
		var possible: Array = []
		for midi in range(profile.low, profile.high + 1):
			if midi % 12 in profile.pool:
				possible.append(midi)
		var fits = profile.count == 1 and not possible.is_empty()
		for first in possible.size():
			for last in range(first + 1, possible.size()):
				var span = possible[last] - possible[first]
				if last - first + 1 >= profile.count and span >= profile.get("min_span", 0) and span <= profile.get("max_span", profile.high - profile.low):
					fits = true
		if not fits:
			return []
		var formula = {"pitch_classes": profile.pool, "note_count": profile.count,
			"selection": "single" if profile.count == 1 else "distinct",
			"midi_min": profile.low, "midi_max": profile.high,
			"min_span": profile.get("min_span", 0), "max_span": profile.get("max_span", profile.high - profile.low),
			"presentation": profile.presentation, "direction": "random", "response": "name"}
		var batch = preload("res://scripts/practice_formula.gd").generate(formula, Global.rng)
		if not batch.is_empty():
			return batch.notes
	var candidates: Array = []
	for midi in range(profile.low, profile.high + 1):
		if midi % 12 in profile.pool:
			candidates.append(midi)
	if candidates.size() < profile.count:
		return []
	var result: Array = []
	for i in mini(profile.count, candidates.size()):
		result.append(candidates.pop_at(Global.rng.randi_range(0, candidates.size() - 1)))
	result.sort()
	return result

func next_example():
	example_epoch += 1
	intonation_ready = false
	MidiPlayer.allNotesOff()
	checked = false
	recorded = false
	assisted = false
	neighbor_offset = 0
	answer.clear()
	notes = make_notes()
	example_profile = profile.duplicate(true)
	if profile.has("reference_cycle"):
		if notes.size() < 2:
			return
		var phase = sequence_index % (reference_gap + 3)
		if phase == 0 or phase == reference_gap + 2:
			notes[0] = references[0]
		elif phase == 1:
			notes[1] = references[1]
		sequence_index += 1
	if profile.interaction == Interaction.ADJUSTMENT:
		tuning_cents = float(Global.rng.randi_range(-16, 16) * 5)
	if profile.interaction == Interaction.JUDGMENT:
		comparison_cents = [-40.0, 0.0, 40.0][Global.rng.randi_range(0, 2)]
	if profile.get("silent_first", false):
		prompt.text = "Imagine and sing: " + note_text(notes) + ". Then Check."
	elif profile.get("stimulus", "audio") == "note_sequence":
		prompt.text = "Imagine this sequence silently:\n" + note_text(notes)
	elif profile.interaction == Interaction.ASSOCIATION:
		prompt.text = "Tone %d/%d · %s" % [color_index + 1, profile.occurrences.size(), note_text(notes)]
	else:
		prompt.text = "Ready · %d tone(s) · %s" % [notes.size(), profile.presentation]
	status.text = "No starting tone has been played." if profile.get("silent_first", false) else "Press Play when ready."
	if profile.interaction == Interaction.EXPLORATION:
		prompt.text = "Phone keyboard · tap keys to play"
	if profile.interaction == Interaction.ADJUSTMENT:
		prompt.text = "Find %s by ear. The adjustment is hidden until Check." % note_text([profile.target_midi])
	refresh_controls()
	refresh_verification()
	if notes.is_empty():
		status.text = "This collection/register cannot supply that many tones. Choose fewer tones or a wider collection, then Next."

func request_next():
	stop_speed()
	next_example()

func refresh_verification():
	var practice = Global.get_practice()
	var policy = Verification.for_practice(practice)
	verification_label.text = Verification.text(Global.get_phone_verification_state(practice, example_profile, policy), policy)
	if policy.get("kind") == "consecutive":
		if profile.interaction == Interaction.EXTRACTION:
			verification_label.text += "\nSinging is self-assessed; one full example counts, not each tone."
		if profile.get("choose_pool", false):
			verification_label.text += "\nConfigured phone collection; the source pitch pool/transposition is unresolved."
		verification_label.text += "\nErrors restart the current round. Help earns no credit. Completed rounds are retained (app policy)."

func refresh_controls():
	for control in report_buttons:
		control.disabled = not checked or recorded
	if check_button:
		check_button.disabled = speed_running
	for control in answer_buttons:
		control.disabled = checked and profile.get("timing", "manual") != "continuous"

func groups(separate: bool = false) -> Array:
	if separate or example_profile.presentation == "sequential":
		var result: Array = []
		var ordered = notes.duplicate()
		if example_profile.presentation == "simultaneous":
			ordered.sort()
		for note in ordered:
			result.append([note])
		return result
	return [notes.duplicate()]

func play_question():
	if notes.is_empty():
		return
	if profile.get("silent_first", false):
		check_answer()
		return
	if speed_running:
		return
	MidiPlayer.play_phone_notes(groups(), example_profile.get("duration", 1000))

func expected_classes() -> Array:
	var expected: Array = []
	var ordered = notes.duplicate()
	if example_profile.presentation == "simultaneous":
		ordered.sort()
	for note in ordered:
		expected.append(int(note) % 12)
	return expected

func enter_note(pitch: int):
	if profile.get("timing", "manual") == "continuous":
		if speed_running and speed_pending:
			answer = [pitch]
			finish_speed_answer(pitch == int(notes[0]) % 12)
		return
	if checked:
		return
	if answer.size() < notes.size():
		answer.append(pitch)
	status.text = "Your answer: " + classes_text(answer)

func clear_answer():
	if not checked:
		answer.clear()
		status.text = "Answer cleared."

func check_answer():
	if notes.is_empty():
		return
	if speed_running:
		return
	if profile.interaction == Interaction.NAMING and answer.size() != notes.size():
		status.text = "Enter all %d note names before checking." % notes.size()
		return
	checked = true
	MidiPlayer.play_phone_notes(groups(true))
	status.text = "Answer: " + note_text(notes)
	if profile.interaction == Interaction.NAMING and not recorded:
		var correct = answer == expected_classes()
		status.text += "\n" + ("Correct" if correct else "Compare and try another example")
		record_attempt("assisted" if assisted else ("correct" if correct else "incorrect"))
	refresh_controls()

func record_attempt(result: String):
	if recorded:
		return
	recorded = true
	Global.record_phone_attempt(result, {"notes": notes, "answer": answer, "interaction": example_profile.interaction,
		"pool": example_profile.pool, "presentation": example_profile.presentation, "count": notes.size(), "assisted": assisted,
		"tuning_cents": tuning_cents, "comparison_cents": comparison_cents}, true, example_profile)
	refresh_verification()

func report_self(correct: bool):
	if not checked or recorded:
		return
	record_attempt("self_correct" if correct else "self_needs_work")
	status.text += "\nSelf-check recorded. This is not microphone assessment."
	refresh_controls()

func neighbor(delta: int):
	if checked:
		return
	assisted = true
	neighbor_offset = 0 if delta == 0 else clampi(neighbor_offset + delta, -24, 24)
	MidiPlayer.play_phone_notes([[clampi(notes[0] + neighbor_offset, 0, 127)]])
	status.text = "Neighbor offset: %+d semitone(s). Original answer stays the same." % neighbor_offset

func toggle_speed():
	if speed_running:
		if speed_pending:
			finish_speed_answer(false)
		stop_speed()
		status.text = "Stream stopped · %d/%d correct" % [speed_correct, speed_total]
	else:
		speed_running = true
		speed_elapsed = 0.0
		start_speed_tone()
	refresh_controls()

func start_speed_tone():
	next_example()
	speed_pending = true
	MidiPlayer.play_phone_notes(groups(), mini(700, int(speed_interval * 500)))
	status.text = "Tap a note or Don't know · %d/%d correct" % [speed_correct, speed_total]

func finish_speed_answer(correct: bool):
	if not speed_pending:
		return
	speed_pending = false
	speed_total += 1
	if correct:
		speed_correct += 1
	record_attempt("correct" if correct else "incorrect")
	status.text = ("Correct" if correct else "It was " + note_text(notes)) + " · %d/%d" % [speed_correct, speed_total]

func skip_speed():
	if speed_running:
		finish_speed_answer(false)

func _process(delta: float):
	if not speed_running:
		return
	speed_elapsed += delta
	if speed_elapsed >= speed_interval:
		speed_elapsed = fmod(speed_elapsed, speed_interval)
		if speed_pending:
			finish_speed_answer(false)
		start_speed_tone()

func build_colors():
	action("Listen to selected tone", "Play", play_question)
	var chart = GridContainer.new()
	chart.name = "ColorChart"
	chart.columns = 3
	scroll_array.add_child(chart)
	for index in profile.occurrences.size():
		var tile = action(note_text([profile.occurrences[index]]), "Color%d" % index, select_color_tone.bind(index), chart)
		tile.modulate = Color(colors.get(str(index), "ffffff"))
	color_picker = ColorPickerButton.new()
	color_picker.name = "ToneColor"
	color_picker.custom_minimum_size = Vector2(0, 110)
	color_picker.color = Color(colors.get(str(color_index), "ffffff"))
	color_picker.color_changed.connect(save_color)
	scroll_array.add_child(color_picker)
	action("Previous tone", "Previous", move_color.bind(-1))
	action("Next tone", "Next", move_color.bind(1))

func save_color(color: Color):
	colors[str(color_index)] = color.to_html()
	var key = Global.phone_progress_key(Global.get_practice())
	if not Global.file_data.get("phone_progress", {}).has(key):
		Global.record_phone_attempt("color_chart", {"occurrence": color_index}, false)
	Global.file_data.phone_progress[key].colors = colors.duplicate(true)
	scroll_array.get_node("ColorChart/Color%d" % color_index).modulate = color
	if Global.phone_progress_persistence:
		Global.save_file()
	status.text = "Personal color saved · %d/%d chosen" % [colors.size(), profile.occurrences.size()]

func move_color(delta: int):
	select_color_tone(clampi(color_index + delta, 0, profile.occurrences.size() - 1))

func select_color_tone(index: int):
	color_index = index
	color_picker.color = Color(colors.get(str(color_index), "ffffff"))
	next_example()

func build_freeplay():
	action("Single keys / build chord", "ChordMode", toggle_chord_mode)
	action("Play selected chord", "PlayChord", play_free_chord)
	action("Clear chord", "ClearChord", clear_free_chord)
	var grid = GridContainer.new()
	grid.columns = 3
	scroll_array.add_child(grid)
	for midi in range(profile.low, profile.high + 1):
		action(note_text([midi]), "Key%d" % midi, free_key.bind(midi), grid)

func toggle_chord_mode():
	chord_mode = not chord_mode
	status.text = "Build chord: tap notes, then Play selected chord." if chord_mode else "Single-key mode."

func free_key(midi: int):
	if chord_mode:
		if midi in chord_notes:
			chord_notes.erase(midi)
		else:
			chord_notes.append(midi)
		status.text = "Chord: " + note_text(chord_notes)
	else:
		MidiPlayer.play_phone_notes([[midi]])
		Global.record_phone_attempt("keyboard_play", {"notes": [midi]})

func clear_free_chord():
	chord_notes.clear()
	status.text = "Chord cleared."

func play_free_chord():
	if not chord_notes.is_empty():
		MidiPlayer.play_phone_notes([chord_notes])
		Global.record_phone_attempt("keyboard_play", {"notes": chord_notes})

func play_tuning():
	MidiPlayer.play_phone_notes([[profile.target_midi]], 1600)
	MidiPlayer.set_tuning_cents(tuning_cents)

func adjust_tuning(delta: float):
	if checked:
		status.text = "Start a new attempt after checking."
		return
	tuning_cents = clampf(tuning_cents + delta, -100.0, 100.0)
	play_tuning()

func check_tuning():
	if checked:
		return
	checked = true
	var epoch = example_epoch
	# Play the adjusted string, followed by the concert reference.
	play_tuning()
	await get_tree().create_timer(1.7).timeout
	if not is_inside_tree() or back_navigation_pending or epoch != example_epoch or process_mode == Node.PROCESS_MODE_DISABLED:
		return
	MidiPlayer.play_phone_notes([[profile.target_midi]])
	status.text = "Your tone was %+.0f cents from %s. Listen and compare; no source pass tolerance is imposed." % [tuning_cents, note_text([profile.target_midi])]
	record_attempt("tuning_checked")

func play_intonation():
	example_epoch += 1
	var epoch = example_epoch
	intonation_ready = false
	MidiPlayer.play_phone_notes([[profile.target_midi]], 800)
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree() or back_navigation_pending or epoch != example_epoch or process_mode == Node.PROCESS_MODE_DISABLED:
		return
	MidiPlayer.play_phone_notes([[profile.target_midi]], 1000)
	MidiPlayer.set_tuning_cents(comparison_cents)
	intonation_ready = true

func judge_intonation(direction: int):
	if recorded or not intonation_ready:
		return
	var expected = signi(int(comparison_cents))
	checked = true
	status.text = ("Correct" if direction == expected else "Compare again") + " · test tone %+.0f cents" % comparison_cents
	record_attempt("correct" if direction == expected else "incorrect")

func note_text(values: Array) -> String:
	var names = PackedStringArray()
	for value in values:
		names.append("%s%d" % [NAMES[int(value) % 12], int(value) / 12 - 1])
	return " · ".join(names)

func classes_text(values: Array) -> String:
	var names = PackedStringArray()
	for value in values:
		names.append(NAMES[int(value) % 12])
	return " · ".join(names)

func on_button_pressed(_index: int):
	# Template.navigate_back() dispatches here. Calling it again only trips its
	# duplicate-navigation guard and leaves the learner stuck on this screen.
	stop_speed()
	example_epoch += 1
	Global.reset_practice_index()
	get_tree().change_scene_to_file("res://scenes/masterclass.tscn")

func show_practice_info():
	stop_speed()
	example_epoch += 1
	super.show_practice_info()

func _exit_tree():
	MidiPlayer.allNotesOff()
	if previous_instrument >= 0 and previous_instrument != MidiPlayer.instrument_index:
		MidiPlayer.select_instrument(previous_instrument, false)
