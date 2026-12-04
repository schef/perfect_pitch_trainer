extends "res://scripts/template.gd"

var batch
var score = 0
var assisted = false
var debug_panel: VBoxContainer
var listening_octave_offset := 0

func is_listening_only() -> bool:
	return Global.get_practice().get("controls", {}).get("mode") == "listen_only"

func play_configured_notes(notes: Array):
	MidiPlayer.allNotesOff()
	var transposed = []
	for midi in notes:
		transposed.append(clampi(int(midi) + listening_octave_offset * 12, 0, 127))
	MidiPlayer.play_phone_notes([transposed])

func shift_listening_octave(direction: int):
	var bounds = Global.get_practice().controls.octave_range
	listening_octave_offset = clampi(listening_octave_offset + direction, int(bounds[0]), int(bounds[1]))
	MidiPlayer.allNotesOff()
	update_listening_octave()

func update_listening_octave():
	var first = Global.get_practice().controls.tones[0]
	var first_midi = int(first.notes[0] if first.has("notes") else first.midi)
	subtitle.text = "Octave %d" % (int(first_midi / 12) - 1 + listening_octave_offset)

enum ElementIndex {
	BACK = -1,
	CHECK = 0,
	NEXT,
	PLAY_C,
	REPEAT,
	RESTART,
	DEBUG,
	DEBUG_LABEL,
	SCORE,
	SCORE_STATUS,
	INCORRECT,
	FINISH,
	}

func refresh_score():
	set_label(ElementIndex.SCORE_STATUS, session_score_text(score))

func play_question():
	MidiPlayer.allNotesOff()
	MidiPlayer.playMultipleNotesHarmonicly(batch["question"])

func play_anwser():
	MidiPlayer.allNotesOff()
	MidiPlayer.playMultipleNotesMelodicly(batch["anwser"])
	
func show_debug():
	assisted = true
	set_label(ElementIndex.DEBUG_LABEL, str(batch))

func hide_debug():
	set_label(ElementIndex.DEBUG_LABEL, "")

func next_batch():
	batch = Global.get_random_practice_batch()
	assisted = false
	hide_debug()
	refresh_score()
	play_question()
	
func _ready():
	super._ready()
	if not is_listening_only():
		next_batch()

func init_header():
	title.text = Global.get_title()
	subtitle.text = "Tap a note to listen." if is_listening_only() else Global.get_description()
	if is_listening_only() and Global.get_practice().controls.tones[0].has("notes"):
		subtitle.text = "Tap a chord to listen."

func init_scroll_array():
	scroll_array.add_child(generate_button(ElementIndex.BACK, "<-", "on_button_pressed"))
	if is_listening_only():
		var controls = []
		for tone in Global.get_practice().controls.tones:
			var control = create_practice_button(tone.label)
			var notes: Array = tone.notes if tone.has("notes") else [int(tone.midi)]
			control.pressed.connect(play_configured_notes.bind(notes))
			controls.append(control)
		scroll_array.add_child(generate_hbox(controls))
		if Global.get_practice().controls.has("octave_range"):
			var down = create_practice_button("Octave -")
			var up = create_practice_button("Octave +")
			down.pressed.connect(shift_listening_octave.bind(-1))
			up.pressed.connect(shift_listening_octave.bind(1))
			scroll_array.add_child(generate_hbox([down, up]))
			update_listening_octave()
		return
	scroll_array.add_child(generate_hbox([
		generate_button(ElementIndex.CHECK, "Check", "on_button_pressed"),
		generate_button(ElementIndex.REPEAT, "Repeat", "on_button_pressed"),
		]))
	scroll_array.add_child(generate_hbox([
		generate_button(ElementIndex.INCORRECT, "Incorrect", "on_button_pressed"),
		generate_button(ElementIndex.NEXT, "Correct", "on_button_pressed"),
		]))
	if session_is_open():
		scroll_array.add_child(generate_button(ElementIndex.FINISH, "Finish practice", "on_button_pressed"))
	scroll_array.add_child(generate_hbox([
		generate_button(ElementIndex.PLAY_C, "Play C", "on_button_pressed"),
		generate_button(ElementIndex.RESTART, "Restart", "on_button_pressed"),
		]))
	scroll_array.add_child(generate_hbox([
		generate_label(ElementIndex.SCORE, "Score"),
		generate_label(ElementIndex.SCORE_STATUS, "3/20"),
		]))
	debug_panel = VBoxContainer.new()
	debug_panel.name = "IdentificationDebug"
	debug_panel.add_child(generate_button(ElementIndex.DEBUG, "Debug", "on_button_pressed"))
	var debug_label = generate_label(ElementIndex.DEBUG_LABEL, "")
	debug_label.theme = load("res://assets/font_small.tres")
	debug_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	debug_panel.add_child(debug_label)
	scroll_array.add_child(debug_panel)

func init_practice_info():
	if is_listening_only():
		return
	super.init_practice_info()
	if is_instance_valid(debug_panel):
		scroll_array.move_child(debug_panel, scroll_array.get_child_count() - 1)

func on_button_pressed(index: int):
	match index:
		ElementIndex.BACK:
			if not session_is_open():
				Global.set_score(score)
			Global.reset_practice_index()
			Global.change_scene_to_file("res://scenes/masterclass.tscn")
		ElementIndex.CHECK:
			play_anwser()
		ElementIndex.NEXT:
			if not session_is_open() and not assisted:
				score += 1
			next_batch()
		ElementIndex.INCORRECT:
			score = 0
			assisted = true
			refresh_score()
		ElementIndex.FINISH:
			Global.set_score(1)
			Global.reset_practice_index()
			Global.change_scene_to_file("res://scenes/masterclass.tscn")
		ElementIndex.REPEAT:
			play_question()
		ElementIndex.PLAY_C:
			assisted = true
			MidiPlayer.playMultipleNotesHarmonicly([["c'"]])
		ElementIndex.RESTART:
			score = 0
			next_batch()
		ElementIndex.DEBUG:
			show_debug()
