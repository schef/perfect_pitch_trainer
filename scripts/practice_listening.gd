extends "res://scripts/template.gd"

var listening_octave_offset := 0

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

func init_header():
	title.text = Global.get_title()
	subtitle.text = "Tap a chord to listen." if Global.get_practice().controls.tones[0].has("notes") else "Tap a note to listen."

func init_scroll_array():
	scroll_array.add_child(generate_button(-1, "<-", "on_button_pressed"))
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

func init_practice_info():
	# Listening has only its configured playback controls, Back and shared Debug.
	pass

func on_button_pressed(index: int):
	if index == -1:
		Global.reset_practice_index()
		Global.change_scene_to_file("res://scenes/masterclass.tscn")
