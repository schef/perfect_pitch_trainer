extends Node

var touch_mode := false

func _ready():
	touch_mode = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	get_tree().node_added.connect(on_node_added)

func on_node_added(node: Node):
	if touch_mode and node is Button:
		# Wait for the button's parent/theme to be available (including keyboards
		# and instrument buttons created while building the scene).
		call_deferred("style_touch_button", node)
	elif touch_mode and node is RichTextLabel:
		call_deferred("configure_touch_text", node)

func configure_touch_text(label: RichTextLabel):
	if not is_instance_valid(label) or not label.is_inside_tree():
		return
	# Coverage, guidance and Info text grow with the page. They must not trap
	# gestures that belong to the surrounding ScrollContainer.
	if not label.scroll_active:
		label.mouse_filter = Control.MOUSE_FILTER_PASS

func style_touch_button(button: Button):
	if not is_instance_valid(button) or not button.is_inside_tree():
		return
	# Godot emulates mouse input from a touch. Its pointer remains at the last
	# tap position, so hover/focus visuals must not look like a stuck selection.
	button.focus_mode = Control.FOCUS_NONE
	# Let the ScrollContainer see gestures that start on a button. It cancels
	# the button press after the drag threshold, while ordinary taps still click.
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.add_theme_stylebox_override("hover", button.get_theme_stylebox("normal"))
	button.add_theme_stylebox_override("hover_pressed", button.get_theme_stylebox("pressed"))
	button.add_theme_color_override("font_hover_color", button.get_theme_color("font_color"))
	button.add_theme_color_override("font_hover_pressed_color", button.get_theme_color("font_pressed_color"))
	button.add_theme_color_override("icon_hover_color", button.get_theme_color("icon_normal_color"))
	button.add_theme_color_override("icon_hover_pressed_color", button.get_theme_color("icon_pressed_color"))
	if not button.button_down.is_connected(hold_touch_appearance.bind(button)):
		button.button_down.connect(hold_touch_appearance.bind(button))
		button.button_up.connect(restore_touch_appearance.bind(button))

func hold_touch_appearance(button: Button):
	# A finger-down may become a scroll, not a tap. Keep the pre-touch artwork
	# until release; selected toggle buttons retain their selected appearance.
	if button.has_meta("touch_appearance"):
		return
	var state = "pressed" if button.toggle_mode and button.button_pressed else "normal"
	var style = button.get_theme_stylebox(state)
	var font = button.get_theme_color("font_color" if state == "normal" else "font_pressed_color")
	var icon = button.get_theme_color("icon_%s_color" % state)
	var saved = {"styles": {}, "colors": {}}
	for name in ["normal", "hover", "pressed", "hover_pressed"]:
		saved.styles[name] = button.get_theme_stylebox(name)
		for prefix in ["font", "icon"]:
			var color_name = "%s_%s_color" % [prefix, name]
			if color_name == "font_normal_color":
				color_name = "font_color"
			saved.colors[color_name] = button.get_theme_color(color_name)
			button.add_theme_color_override(color_name, font if prefix == "font" else icon)
		button.add_theme_stylebox_override(name, style)
	button.set_meta("touch_appearance", saved)

func restore_touch_appearance(button: Button):
	if not button.has_meta("touch_appearance"):
		return
	var saved = button.get_meta("touch_appearance")
	for name in saved.styles:
		button.add_theme_stylebox_override(name, saved.styles[name])
	for name in saved.colors:
		button.add_theme_color_override(name, saved.colors[name])
	button.remove_meta("touch_appearance")
