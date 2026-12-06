extends "res://scripts/template.gd"

const Interaction = preload("res://scripts/practice_interaction.gd")
const Verification = preload("res://scripts/verification_policy.gd")
# Musical Unicode accidentals trigger system fallback with different metrics.
# Use the existing display font's ASCII accidentals to keep row heights stable.
const NAMES = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
var profile: Dictionary
var notes: Array = []
var answer: Array = []
var checked = false
var recorded = false
var assisted = false
var tuning_cents = 0.0
var comparison_cents = 0.0
var chord_mode = false
var chord_notes: Array = []
var freeplay_octave: int = 48
var freeplay_register_label: Label
var status: Label
var prompt: Label
var check_button: Button
var keyboard: Node
const KEY_PITCHES = ["c", "cis", "d", "es", "e", "f", "fis", "g", "as", "a", "b", "h"]
var colors: Dictionary = {}
var color_index = 0
var color_picker: ColorPickerButton
var color_keys: Array[Button] = []
var previous_instrument = -1
var example_epoch = 0
var intonation_ready = false
var intonation_advance_pending = false
var intonation_playing = false
var intonation_buttons: Array[Button] = []
var verification_label: Label
var example_profile: Dictionary = {}

func init():
	profile = Global.get_practice().phone.duplicate(true)
	previous_instrument = MidiPlayer.instrument_index
	var saved = Global.file_data.get("phone_progress", {}).get(Global.phone_progress_key(Global.get_practice()), {})
	colors = saved.get("colors", {}).duplicate(true)

func init_header():
	title.text = Global.get_title()
	subtitle.text = Interaction.LABELS[profile.interaction]

func text_block(text: String, node_name: String) -> Label:
	var body = create_practice_label(node_name, text)
	scroll_array.add_child(body)
	return body

func action(text: String, node_name: String, callback: Callable, parent: Node = null) -> Button:
	var control = create_practice_button(text)
	control.name = node_name
	control.pressed.connect(callback)
	(parent if parent != null else scroll_array).add_child(control)
	return control

func action_row(entries: Array):
	var row = generate_hbox([])
	row.add_theme_constant_override("separation", 12)
	scroll_array.add_child(row)
	for entry in entries:
		action(entry[0], entry[1], entry[2], row)
	return row

func begin_controls():
	scroll_array.add_child(generate_button(-1, "<-", "on_button_pressed"))
	prompt = text_block("", "PhonePrompt")
	status = text_block("", "PhoneStatus")

func finish_controls():
	verification_label = text_block("", "VerificationStatus")
	next_example()

func select_timbre(index: int):
	MidiPlayer.select_instrument(index, false)
	status.text = "Sound: " + MidiPlayer.INSTRUMENTS[index].name

func make_notes() -> Array:
	if profile.interaction in [Interaction.ADJUSTMENT, Interaction.JUDGMENT]:
		return [profile.target_midi]
	if profile.interaction == Interaction.ASSOCIATION:
		return [profile.occurrences[color_index]]
	return [] # Instrument exploration plays user-selected keys, not questions.

func next_example():
	example_epoch += 1
	intonation_ready = false
	intonation_advance_pending = false
	intonation_playing = false
	MidiPlayer.allNotesOff()
	checked = false
	recorded = false
	assisted = false
	answer.clear()
	notes = make_notes()
	example_profile = profile.duplicate(true)
	if profile.interaction == Interaction.ADJUSTMENT:
		tuning_cents = float(Global.rng.randi_range(-16, 16) * 5)
	if profile.interaction == Interaction.JUDGMENT:
		comparison_cents = [-40.0, 0.0, 40.0][Global.rng.randi_range(0, 2)]
	if profile.interaction == Interaction.ASSOCIATION:
		prompt.text = "Tone %d/%d - %s" % [color_index + 1, profile.occurrences.size(), note_text(notes)]
		update_color_selection()
	else:
		prompt.text = "Ready - %d tone(s) - %s" % [notes.size(), profile.presentation]
	status.text = "Press Play when ready."
	if profile.interaction == Interaction.JUDGMENT:
		prompt.text = "Press Play to start."
		status.text = ""
		status.hide()
	if profile.interaction == Interaction.EXPLORATION:
		# Mode is shown on its control; selected notes belong only in the keyboard.
		prompt.hide()
		status.hide()
	if profile.interaction == Interaction.ADJUSTMENT:
		prompt.text = "Find %s by ear. The adjustment is hidden until Check." % note_text([profile.target_midi])
	refresh_verification()

func request_next():
	next_example()

func restart_practice():
	Global.reset_phone_verification(Global.get_practice(), example_profile)
	next_example()

func refresh_verification():
	var practice = Global.get_practice()
	var policy = Verification.for_practice(practice)
	var state = Global.get_phone_verification_state(practice, example_profile, policy)
	verification_label.text = "Open practice"
	if policy.get("kind") == "consecutive":
		var passed = Verification.passed(state, policy)
		verification_label.text = "Score %d/%d correct" % [int(policy.target) if passed else int(state.get("streak", 0)), int(policy.target)]
		if passed:
			verification_label.text += "\n%d/%d verification rounds passed" % [int(policy.rounds), int(policy.rounds)]
		elif int(policy.rounds) > 1:
			verification_label.text += "\nRound %d/%d" % [int(state.get("rounds_completed", 0)) + 1, int(policy.rounds)]

func play_question():
	if notes.is_empty():
		return
	MidiPlayer.play_phone_notes([notes], example_profile.get("duration", 1000))

func record_attempt(result: String):
	if recorded:
		return
	recorded = true
	Global.record_phone_attempt(result, {"notes": notes, "answer": answer, "interaction": example_profile.interaction,
		"pool": example_profile.pool, "presentation": example_profile.presentation, "count": notes.size(), "assisted": assisted,
		"tuning_cents": tuning_cents, "comparison_cents": comparison_cents}, true, example_profile)
	refresh_verification()

func build_colors():
	action("Listen to selected tone", "Play", play_question)
	var chart = VBoxContainer.new()
	chart.name = "ColorChart"
	scroll_array.add_child(chart)
	keyboard = load("res://components/keyboard.tscn").instantiate()
	chart.add_child(keyboard)
	keyboard.register_on_key_press_callback(self, "on_color_keyboard")
	var assigned = {}
	var extra_keys = generate_hbox([])
	extra_keys.name = "AdditionalColorTones"
	chart.add_child(extra_keys)
	for index in profile.occurrences.size():
		var pitch = int(profile.occurrences[index]) % 12
		var tile: Button
		if not assigned.has(pitch):
			assigned[pitch] = index
			tile = keyboard.get_key_node("KEY_" + KEY_PITCHES[pitch].to_upper())
		else:
			# Repeated octave occurrences retain separate colors (e.g. upper C).
			tile = load("res://components/key_white.tscn").instantiate()
			tile.name = "Color%d" % index
			tile.text = note_text([profile.occurrences[index]])
			tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			tile.pressed.connect(select_color_tone.bind(index))
			extra_keys.add_child(tile)
		color_keys.append(tile)
		if colors.has(str(index)):
			color_key(tile, Color(colors[str(index)]))
	extra_keys.visible = extra_keys.get_child_count() > 0
	for pitch in 12:
		keyboard.get_key_node("KEY_" + KEY_PITCHES[pitch].to_upper()).disabled = not assigned.has(pitch)
	color_picker = ColorPickerButton.new()
	color_picker.name = "ToneColor"
	color_picker.custom_minimum_size = Vector2(0, 110)
	color_picker.color = Color(colors.get(str(color_index), "ffffff"))
	color_picker.color_changed.connect(save_color)
	scroll_array.add_child(color_picker)
	action("Previous tone", "Previous", move_color.bind(-1))
	action("Next tone", "Next", move_color.bind(1))
	update_color_selection()

func on_color_keyboard(pitches: Array):
	if not pitches.is_empty():
		var pitch = KEY_PITCHES.find(pitches.back())
		for index in profile.occurrences.size():
			if int(profile.occurrences[index]) % 12 == pitch:
				select_color_tone(index)
				break
	update_color_selection()

func update_color_selection():
	keyboard.pitchList.clear()
	keyboard.textbox.text = note_text([profile.occurrences[color_index]])

func color_key(tile: Button, color: Color):
	# Tint the familiar key artwork, not the label or the shared resource.
	# Use its light version for assigned colors so black keys can show the hue.
	var light_key = load("res://components/key_white.tscn").instantiate()
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var style = light_key.get_theme_stylebox("pressed" if state == "hover_pressed" else state).duplicate() as StyleBoxTexture
		style.modulate_color = color
		tile.add_theme_stylebox_override(state, style)
	light_key.free()
	var ink = Color("100c09") if color.get_luminance() > 0.35 else Color.WHITE
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		tile.add_theme_color_override(state, ink)

func save_color(color: Color):
	colors[str(color_index)] = color.to_html()
	var key = Global.phone_progress_key(Global.get_practice())
	if not Global.file_data.get("phone_progress", {}).has(key):
		Global.record_phone_attempt("color_chart", {"occurrence": color_index}, false)
	Global.file_data.phone_progress[key].colors = colors.duplicate(true)
	color_key(color_keys[color_index], color)
	if Global.phone_progress_persistence:
		Global.save_file()
	status.text = "Personal color saved - %d/%d chosen" % [colors.size(), profile.occurrences.size()]

func move_color(delta: int):
	select_color_tone(clampi(color_index + delta, 0, profile.occurrences.size() - 1))

func select_color_tone(index: int):
	color_index = index
	color_picker.color = Color(colors.get(str(color_index), "ffffff"))
	next_example()
	update_color_selection()

func build_freeplay():
	action("Mode: single notes", "ChordMode", toggle_chord_mode)
	action_row([["Play chord", "PlayChord", play_free_chord], ["Clear chord", "ClearChord", clear_free_chord]])
	action_row([["Octave down", "OctaveDown", shift_freeplay_octave.bind(-1)], ["Octave up", "OctaveUp", shift_freeplay_octave.bind(1)]])
	freeplay_register_label = text_block("", "FreeplayRegister")
	keyboard = load("res://components/keyboard.tscn").instantiate()
	scroll_array.add_child(keyboard)
	keyboard.register_on_key_press_callback(self, "on_freeplay_key")
	freeplay_octave = floori(float(profile.low) / 12.0) * 12
	sync_freeplay_keyboard()

func shift_freeplay_octave(direction: int):
	var first = floori(float(profile.low) / 12.0) * 12
	var last = floori(float(profile.high) / 12.0) * 12
	freeplay_octave = clampi(freeplay_octave + direction * 12, first, last)
	sync_freeplay_keyboard()

func on_freeplay_key(pitches: Array):
	if pitches.is_empty():
		# The shared answer display acts as backspace for the selected chord.
		if chord_mode and not chord_notes.is_empty():
			chord_notes.pop_back()
	else:
		free_key(freeplay_octave + KEY_PITCHES.find(pitches.back()))
	sync_freeplay_keyboard()

func sync_freeplay_keyboard():
	if not is_instance_valid(keyboard):
		return
	keyboard.pitchList.clear()
	keyboard.textbox.text = note_text(chord_notes) if chord_mode else ""
	scroll_array.get_node("ChordMode").text = "Mode: chord" if chord_mode else "Mode: single notes"
	freeplay_register_label.text = "Octave %d" % (freeplay_octave / 12 - 1)
	for pitch in 12:
		var midi = freeplay_octave + pitch
		var key = keyboard.get_key_node("KEY_" + KEY_PITCHES[pitch].to_upper())
		key.disabled = midi < profile.low or midi > profile.high
		key.modulate = Color.SKY_BLUE if chord_mode and midi in chord_notes else Color.WHITE

func toggle_chord_mode():
	chord_mode = not chord_mode
	sync_freeplay_keyboard()

func free_key(midi: int):
	if midi < profile.low or midi > profile.high:
		return
	if chord_mode:
		if midi in chord_notes:
			chord_notes.erase(midi)
		else:
			chord_notes.append(midi)
	else:
		MidiPlayer.play_phone_notes([[midi]])
		Global.record_phone_attempt("keyboard_play", {"notes": [midi]})
	sync_freeplay_keyboard()

func clear_free_chord():
	chord_notes.clear()
	sync_freeplay_keyboard()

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
	if intonation_advance_pending:
		return
	example_epoch += 1
	var epoch = example_epoch
	intonation_ready = false
	intonation_playing = true
	MidiPlayer.allNotesOff()
	if not recorded:
		prompt.text = "Flat, in tune, or sharp?"
	MidiPlayer.play_phone_notes([[profile.target_midi]], 800)
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree() or back_navigation_pending or epoch != example_epoch or process_mode == Node.PROCESS_MODE_DISABLED:
		return
	MidiPlayer.play_phone_notes([[profile.target_midi]], 1000)
	MidiPlayer.set_tuning_cents(comparison_cents)
	await get_tree().create_timer(1.05).timeout
	if not is_inside_tree() or back_navigation_pending or epoch != example_epoch or process_mode == Node.PROCESS_MODE_DISABLED:
		return
	intonation_playing = false
	intonation_ready = true

func judge_intonation(direction: int):
	if intonation_advance_pending:
		return
	if not intonation_ready:
		prompt.text = "Listen first." if intonation_playing else "Press Play to start."
		return
	var expected = signi(int(comparison_cents))
	checked = true
	status.text = ""
	status.hide()
	var correct = direction == expected
	# A wrong example can be replayed and corrected, but correcting that same
	# example must not earn fresh verification credit or another attempt record.
	if not recorded:
		record_attempt("correct" if correct else "incorrect")
	prompt.text = "Correct!" if correct else "Incorrect - try again."
	if correct:
		var policy = Verification.for_practice(Global.get_practice())
		var state = Global.get_phone_verification_state(Global.get_practice(), example_profile, policy)
		if Verification.passed(state, policy):
			intonation_ready = false
			prompt.text = "Verification complete!"
		else:
			advance_intonation()

func advance_intonation():
	intonation_advance_pending = true
	intonation_ready = false
	var epoch = example_epoch
	# Briefly show the result, without requiring another button press.
	await get_tree().create_timer(0.3).timeout
	if not is_inside_tree() or back_navigation_pending or epoch != example_epoch:
		return
	if process_mode == Node.PROCESS_MODE_DISABLED:
		intonation_advance_pending = false
		return
	next_example()
	play_intonation()

func note_text(values: Array) -> String:
	var names = PackedStringArray()
	for value in values:
		names.append("%s%d" % [NAMES[int(value) % 12], int(value) / 12 - 1])
	return " - ".join(names)

func on_button_pressed(_index: int):
	# Template.navigate_back() dispatches here. Calling it again only trips its
	# duplicate-navigation guard and leaves the learner stuck on this screen.
	example_epoch += 1
	Global.reset_practice_index()
	Global.change_scene_to_file("res://scenes/masterclass.tscn")

func show_practice_info():
	example_epoch += 1
	super.show_practice_info()

func _exit_tree():
	example_epoch += 1
	super._exit_tree()
	if previous_instrument >= 0 and previous_instrument != MidiPlayer.instrument_index:
		MidiPlayer.select_instrument(previous_instrument, false)
