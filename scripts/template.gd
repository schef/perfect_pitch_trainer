extends Node
@onready var scroll_container : ScrollContainer = $Display/ScrollContainer
@onready var title : Label = $Display/ScrollContainer/MarginContainer/VBoxContainer/Header/Title
@onready var subtitle : Label = $Display/ScrollContainer/MarginContainer/VBoxContainer/Header/Subtitle
@onready var scroll_array : VBoxContainer = $Display/ScrollContainer/MarginContainer/VBoxContainer/ScrollArray
var multiple_array = load("res://components/multiple_array.tscn")
var button = preload("res://components/button.tscn")
var label = preload("res://components/label.tscn")
var rng = RandomNumberGenerator.new()
var back_navigation_pending := false
var practice_info_screen: Node
var menu_scroll_key := ""
var tap_navigation_pending := false
var template_debug_details: Label

func generate_label(index: int, text: String):
	var l = label.instantiate()
	l.name = "LABEL_" + str(index)
	l.text = text.replace(" · ", " - ")
	return l
	
func create_practice_label(node_name: String, text: String = "") -> Label:
	var control = generate_label(0, text)
	control.name = node_name
	control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return control

func create_practice_button(text: String) -> Button:
	var b = button.instantiate()
	var btn
	if (text == "<-"):
		b.text = ""
		btn = load("res://assets/btn_back.tres")
		b.size_flags_horizontal = 0
		b.size_flags_vertical = 0
		b.custom_minimum_size = Vector2(150, 150)
		# Android has system Back navigation. Hidden controls are omitted from
		# container layout, so this also removes the arrow's row and spacing.
		b.visible = not OS.has_feature("android")
	else:
		# Data-driven titles can also contain the unsupported decorative separator.
		b.text = text.replace(" · ", " - ")
		btn = load("res://assets/btn_v%d.tres" % [rng.randi_range(1, 3)])
	b.set_theme(btn)
	return b

func generate_button(index: int, text: String, callback: String):
	var b = create_practice_button(text)
	if scene_file_path in ["res://scenes/root.tscn", "res://scenes/masterclass.tscn"] or index in [-1, -2]:
		b.pressed.connect(on_navigation_tap.bind(b, callback, index))
	else:
		b.connect("pressed", Callable(self, callback).bind(index))
	return b

func on_navigation_tap(control: Button, callback: String, index: int):
	if tap_navigation_pending or back_navigation_pending or Global.scene_change_pending:
		return
	tap_navigation_pending = true
	if TouchControls.touch_mode:
		# Leave the old page visible long enough to render quick-tap feedback.
		# Audio/answer buttons do not use this path and remain immediate.
		await get_tree().create_timer(TouchControls.TAP_HOLD + 0.032).timeout
	if not is_inside_tree() or back_navigation_pending:
		return
	if is_instance_valid(control) and not control.disabled:
		call(callback, index)
	tap_navigation_pending = false
	
func generate_hbox(elements: Array):
	var ma = multiple_array.instantiate()
	for element in elements:
		ma.add_child(element)
	return ma

func find_node_by_name(root, name):
	if(root.get_name() == name): return root
	for child in root.get_children():
		if(child.get_name() == name):
			return child
		var found = find_node_by_name(child, name)
		if(found): return found
	return null

func set_label(index: int, text: String):
	var node = find_node_by_name(get_tree().get_root(), "LABEL_" + str(index))
	node.text = text

func init():
	pass

func init_header():
	pass

func init_scroll_array():
	pass

func _ready():
	Global.begin_core_practice(self)
	init()
	init_header()
	title.text = title.text.replace(" · ", " - ")
	subtitle.text = subtitle.text.replace(" · ", " - ")
	if Global.practice_index >= 0 and name != "PracticeInfoScreen":
		title.text = "%d.%d - %s" % [int(Global.get_masterclass().id), int(Global.get_practice().id) + 1, title.text]
	# Full descriptions belong on the scrollable Info page, not an unbounded header.
	title.max_lines_visible = 3
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	subtitle.max_lines_visible = 3
	subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	init_scroll_array()
	init_practice_info()
	init_template_debug()
	if scene_file_path == "res://scenes/root.tscn":
		menu_scroll_key = "root"
	elif scene_file_path == "res://scenes/masterclass.tscn":
		menu_scroll_key = "class:%s" % Global.get_masterclass().id
	if not menu_scroll_key.is_empty():
		restore_menu_scroll()

func restore_menu_scroll():
	var position = Global.menu_scroll_positions.get(menu_scroll_key, 0)
	# Containers need to finish laying out wrapped button labels first.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		scroll_container.scroll_vertical = position

func init_practice_info():
	if Global.practice_index < 0 or not Global.get_practice().has("info"):
		return
	var info_button = generate_button(-2, "Practice info / source", "on_practice_info_pressed")
	info_button.name = "PracticeInfo"
	scroll_array.add_child(info_button)

func init_template_debug():
	if Global.practice_index < 0:
		return
	var debug_button: Button
	for control in scroll_array.find_children("*", "Button", true, false):
		if control.text == "Debug":
			debug_button = control
			break
	if debug_button == null:
		debug_button = create_practice_button("Debug")
		debug_button.name = "TemplateDebug"
		scroll_array.add_child(debug_button)
	debug_button.pressed.connect(show_template_debug)
	template_debug_details = create_practice_label("TemplateDebugDetails")
	template_debug_details.theme = load("res://assets/font_small.tres")
	template_debug_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	template_debug_details.hide()
	scroll_array.add_child(template_debug_details)

func show_template_debug():
	var practice = Global.get_practice()
	var source = Global.get_masterclass().practices[Global.practice_index]
	var template_name = scene_file_path.get_file().get_basename().trim_prefix("practice_").capitalize()
	var lines = PackedStringArray([
		"Template: " + template_name,
		"Scene: " + scene_file_path,
		"Script: " + get_script().resource_path,
		"Activity: %d.%d" % [int(Global.get_masterclass().id), int(practice.id) + 1],
		"Stored definition type: " + str(source.practiceType),
		"Interaction: " + ("listening (unscored)" if scene_file_path == "res://scenes/practice_listening.tscn" else str(practice.get("interaction_type", "supporting screen"))),
	])
	if scene_file_path == "res://scenes/practice_listening.tscn":
		lines.append("Mode: Unscored listening (dedicated Listening template)")
	if practice.has("core_review"):
		lines.append("Adaptation: simplified core-template view")
		lines.append(practice.core_review)
	template_debug_details.text = "\n".join(lines)
	template_debug_details.show()

func on_practice_info_pressed(_index: int):
	show_practice_info()

func show_practice_info():
	if is_instance_valid(practice_info_screen):
		return
	practice_info_screen = load("res://scenes/practice_info.tscn").instantiate()
	practice_info_screen.name = "PracticeInfoScreen"
	practice_info_screen.return_screen = self
	practice_info_screen.return_process_mode = process_mode
	# Keep this exercise in memory: batch, score, assisted state, keyboard input,
	# and scroll position must survive a trip to the instructions.
	MidiPlayer.allNotesOff()
	$Display.hide()
	process_mode = Node.PROCESS_MODE_DISABLED
	practice_info_screen.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(practice_info_screen)

func get_practice_info_text() -> String:
	var practice = Global.get_practice()
	var info = practice.info
	var lines = PackedStringArray([
		"Activity: %d.%d" % [int(Global.get_masterclass().id), int(practice.id) + 1],
		"Practice ID: " + practice.get("practice_uid", practice.get("source_practice_id", "unspecified")),
		"Source assignment: " + practice.get("source_practice_id", "unspecified"),
		"Role: " + ("Optional app adaptation; not required class verification" if practice.get("optional", false) else "Source-linked activity"),
		"Practice model: " + str(practice.get("meditation", {}).get("mode", practice.get("formula", {}).get("selection", "manual/guided" if practice.practiceType == "GUIDED_PRACTICE" else "legacy"))),
		str(info.get("purpose", "")),
		"App description: " + Global.get_description(),
		"Source: " + str(info.get("source_audio", "")),
		"Review: " + str(info.get("review_status", "unverified")), ""
	])
	if practice.has("core_review"):
		lines.append("\nNEEDS REVIEW - SIMPLIFIED PRACTICE\n" + practice.core_review)
		lines.append("Specialized behavior is deferred. This simplified session does not verify the original assignment's rounds, timing or sequence. Original source notes below remain authoritative.")
	if practice.has("text_file"):
		lines.append("Reading material: " + practice.text_file)
		lines.append("Supplied OCR transcription; recognition errors are possible. Diagrams and original page layout are not reproduced. Source notes below describe the original assignment.")
	if practice.has("phone_adaptation") and (practice.has("phone") or practice.has("source_phone_instructions")):
		lines.append("Phone delivery: " + practice.phone_adaptation)
		lines.append("Phone instructions: " + practice.get("phone", {}).get("instructions", practice.get("source_phone_instructions", "")))
		lines.append("Phone attempts and verification rounds are recorded separately. Singing is self-assessed; physical instrument technique is not assessed.")
	if practice.has("interaction_type"):
		lines.append("Interaction: " + preload("res://scripts/practice_interaction.gd").LABELS[practice.interaction_type])
		lines.append("Configuration: " + str(practice.interaction_config))
		lines.append("Session / verification policy: " + str(preload("res://scripts/verification_policy.gd").for_practice(practice)))
		if practice.has("phone"):
			lines.append("Verification: errors restart the current round; helped examples earn no credit. Completed rounds are retained until Restart. Restart clears only this configuration's verification progress, not attempt history. Singing is self-assessed; each complete example counts once. Open practice has no numerical passing quota.")
	for window in info.get("source_windows", []):
		lines.append("%s–%s: %s" % [source_time(window.start), source_time(window.end), window.description])
	for field in ["audience", "materials", "presentation", "response", "source_instructions", "correction", "completion", "implementation_decisions", "app_adaptations", "uncertainties"]:
		if info.has(field):
			lines.append("\n" + field.replace("_", " ").capitalize() + ":\n" + str(info[field]))
	lines.append("\nSource timestamps refer to the original recording. Audio is not bundled. Singing is self-assessed, not microphone-verified.")
	return "\n".join(lines)

func source_time(seconds: float) -> String:
	var total = int(seconds)
	return "%02d:%02d:%02d" % [total / 3600, (total / 60) % 60, total % 60]

func session_is_open() -> bool:
	return Global.get_practice().get("session", {}).get("kind", "") == "open"

func session_score_text(score: int) -> String:
	if session_is_open():
		return "Open practice"
	var target = Global.get_practice().get("session", {}).get("target", Global.get_field("maxHits"))
	if Global.get_practice().get("session", {}).get("kind", "") == "count":
		return "%d/%d sung" % [score, target]
	var rounds = Global.get_practice().get("session", {}).get("rounds", 1)
	if rounds > 1:
		if score >= target * rounds:
			return "%d rounds done" % rounds
		return "R%d: %d/%d" % [int(score / target) + 1, int(score) % int(target), target]
	return "%d/%d correct" % [score, target]

func session_total_target() -> int:
	var session = Global.get_practice().get("session", {})
	return int(session.get("target", Global.get_field("maxHits"))) * int(session.get("rounds", 1))

func reset_current_round(score: int) -> int:
	var session = Global.get_practice().get("session", {})
	var target = int(session.get("target", Global.get_field("maxHits")))
	if session.get("rounds", 1) > 1 and target > 0:
		return int(score / target) * target
	return 0

func _exit_tree():
	if not menu_scroll_key.is_empty():
		Global.menu_scroll_positions[menu_scroll_key] = scroll_container.scroll_vertical
	MidiPlayer.allNotesOff()
	Global.end_core_practice(self)

func navigate_back():
	if is_instance_valid(practice_info_screen):
		practice_info_screen.navigate_back()
		return
	if back_navigation_pending:
		return
	back_navigation_pending = true
	# Every child screen uses -1 for its existing back button. Reuse that handler
	# so score saving and lesson selection resets behave identically.
	on_button_pressed(-1)

func on_button_pressed(_index: int):
	pass
