extends "res://scripts/practice_configurable.gd"

func init_scroll_array():
	assert(profile.interaction == Interaction.ASSOCIATION)
	begin_controls()
	build_colors()
	finish_controls()
