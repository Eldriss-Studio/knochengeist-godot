@tool
extends RefCounted
# Reads JSON that may not be JSON: a tool's output, a file that may be empty, an answer from the network.
# JSON.parse_string prints a red error to Godot's Output for each of those; this never prints.


## What the text holds, or null when it isn't JSON.
static func read(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null
