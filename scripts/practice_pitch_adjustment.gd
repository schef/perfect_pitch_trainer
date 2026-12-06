extends "res://scripts/practice_configurable.gd"

func init_scroll_array():
	assert(profile.interaction == Interaction.ADJUSTMENT)
	begin_controls()
	action("Listen to string", "ListenString", play_tuning)
	action_row([["Lower pitch", "TuneDown", adjust_tuning.bind(-5.0)], ["Raise pitch", "TuneUp", adjust_tuning.bind(5.0)]])
	check_button = action("Check against " + note_text([profile.target_midi]), "Check", check_tuning)
	if profile.get("choose_timbre", false):
		for index in MidiPlayer.INSTRUMENTS.size():
			action(MidiPlayer.INSTRUMENTS[index].name, "Timbre%d" % index, select_timbre.bind(index))
	action_row([["Next", "Next", request_next], ["Restart", "Restart", restart_practice]])
	finish_controls()
