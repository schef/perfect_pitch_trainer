extends "res://scripts/practice_configurable.gd"

func init_scroll_array():
	assert(profile.interaction == Interaction.JUDGMENT)
	begin_controls()
	action("Play", "Play", play_intonation)
	var row = action_row([["Flat", "Intonation0", judge_intonation.bind(-1)], ["In tune", "Intonation1", judge_intonation.bind(0)], ["Sharp", "Intonation2", judge_intonation.bind(1)]])
	row.add_theme_constant_override("separation", 8)
	for control in row.get_children():
		intonation_buttons.append(control)
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for state in ["normal", "hover", "pressed"]:
			var style = control.get_theme_stylebox(state).duplicate()
			style.content_margin_left = 16
			style.content_margin_right = 16
			control.add_theme_stylebox_override(state, style)
	action("Restart", "Restart", restart_practice)
	finish_controls()
