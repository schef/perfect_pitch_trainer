extends "res://scripts/template.gd"

enum ElementIndex {BACK = -1}

func init_header():
	title.text = Global.get_title()
	subtitle.text = Global.get_description()

func init_scroll_array():
	scroll_array.add_child(generate_button(ElementIndex.BACK, "<-", "on_button_pressed"))
	var ElementIndex = 0
	for practice in Global.get_practices():
		# Superfruit has no middle-dot glyph; system fallback stalls menu layout.
		var text = "%d.%d - %s" % [int(Global.get_field("id")), int(practice.id) + 1, Global.get_field_from_object(practice, "title")]
		# Optional is curriculum metadata, not part of the button's name.
		if preload("res://scripts/core_practice_adapter.gd").needs_review(practice):
			if practice.get("show_review_marker", true):
				text += " [needs review]"
		elif not practice.get("optional", false):
			if practice.practiceType == "PHONE_PRACTICE":
				text += " [phone]"
			elif practice.get("implementation_status", "") == "deferred":
				text += " [pending]"
			elif practice.get("implementation_status", "") == "manual_guidance":
				text += " [manual]"
		var btn = generate_button(ElementIndex, text, "on_button_pressed")
		if (Global.is_practice_finished(Global.get_field("id"), practice["id"])):
			btn.modulate = Global.color_finished
		scroll_array.add_child(btn)
		ElementIndex += 1

func on_button_pressed(index: int):
	match index:
		ElementIndex.BACK:
			Global.reset_masterclass_index()
			Global.change_scene_to_file("res://scenes/root.tscn")
		_:
			Global.set_practice_index(index)
			var scene_path = preload("res://scripts/practice_interaction.gd").scene_path(Global.get_practice())
			Global.change_scene_to_file(scene_path)
