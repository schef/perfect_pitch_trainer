extends "res://scripts/template.gd"

var comments

enum ElementIndex {
	BACK = -1,
	COMMENTS = 0,
	}

func init():
	comments = load("res://components/comment.tscn").instantiate()
	
func init_header():
	title.text = Global.get_title()
	subtitle.text = Global.get_description()

func init_scroll_array():
	var practice = Global.get_practice()
	if practice.has("text_file"):
		var path = str(practice.text_file)
		if not path.begins_with("res://curriculum/") or ".." in path or not FileAccess.file_exists(path):
			push_error("Missing or invalid reading resource: " + path)
			comments.text = "Reading material is unavailable."
		else:
			var content = FileAccess.get_file_as_string(path)
			comments.threaded = true
			comments.text = markdown_reading(content) if practice.get("text_format") == "markdown" else content.replace("[", "[lb]")
	else:
		comments.text = Global.get_field("text")
	scroll_array.add_child(generate_button(ElementIndex.BACK, "<-", "on_button_pressed"))
	scroll_array.add_child(comments)

func markdown_reading(content: String) -> String:
	# Lightweight reading presentation; retain all wording and source links.
	# Escape document brackets so OCR text cannot introduce BBCode formatting.
	var lines = PackedStringArray()
	for line in content.split("\n"):
		var escaped = line.replace("[", "[lb]")
		if line.begins_with("# ") or line.begins_with("## "):
			lines.append("[b]" + escaped.substr(escaped.find(" ") + 1) + "[/b]")
		elif line.begins_with("> "):
			lines.append("[i]" + escaped.substr(2) + "[/i]")
		else:
			lines.append(escaped)
	return "\n".join(lines)

func on_button_pressed(index: int):
	match index:
		ElementIndex.BACK:
			if Global.get_practice().get("mark_read_on_exit", true):
				Global.set_score(1)
			Global.reset_practice_index()
			Global.change_scene_to_file("res://scenes/masterclass.tscn")
