extends "res://scripts/practice_configurable.gd"

func init_scroll_array():
	assert(profile.interaction == Interaction.EXPLORATION)
	begin_controls()
	build_freeplay()
	finish_controls()
