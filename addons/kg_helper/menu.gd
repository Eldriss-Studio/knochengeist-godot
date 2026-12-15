@tool
extends RefCounted

const L := preload("l10n.gd")

const Brain := preload("brain.gd")

enum { STATE, PLAN, INSTALL, SIGN_IN, ASK, SETTINGS, SHOW_LOGS, DEBUG_INFO, ABOUT, COURSE_PAGE, UPDATE, EXPLAIN_ERROR, PICK, GETTING_STARTED }

const LINES := {
	"unpicked": "Pick the AI tool that answers you",
	"checking": "Looking for %s…",
	"ready": "Using %s",
	"missing": "%s not found",
	"signed_out": "Not signed in to %s",
	"not_there": "%s isn't at the file you chose",
	"wont_start": "%s won't start",
	"no_key": "No %s key saved",
	"no_address": "No address saved",
}
const FIXES := {
	"unpicked": ["Pick an AI tool…", PICK],
	"missing": ["Install %s…", INSTALL],
	"signed_out": ["Sign in to %s…", SIGN_IN],
	"wont_start": ["Show log", SHOW_LOGS],
	"not_there": ["Settings…", SETTINGS],
	"no_key": ["Settings…", SETTINGS],
	"no_address": ["Settings…", SETTINGS],
	"bad_model": ["Settings…", SETTINGS],
}
const NAMES_THE_SOURCE := ["ready", "no_key"]     # these lines name what answers (OpenRouter), not the tool that runs it
const RECENT := 5
const RECENT_CHARS := 50

const ASK_SHORTCUT := "knochengeist/ask"


static func fill(menu: PopupMenu, course_up: bool, claude: String, used := "", plan := "", update_to := "", recent := PackedStringArray(), show_past := Callable(), has_error := false) -> void:
	menu.clear()
	var answering := not course_up and claude == "ready"
	_line(menu, state(course_up, claude) + (Brain.JOIN + used if answering and used != "" else ""), STATE)
	if answering and plan != "":
		_line(menu, plan, PLAN)
	var fix: int = -1 if course_up else fix_entry(claude)
	if fix != -1:
		menu.add_item(fix_label(claude), fix)
	menu.add_separator()
	if update_to != "":
		menu.add_item(L.t("Update to version %s…") % update_to, UPDATE)
	menu.add_item(L.t("Ask Cartridge"), ASK)
	var shortcuts := EditorInterface.get_editor_settings()
	if shortcuts.has_shortcut(ASK_SHORTCUT):
		menu.set_item_shortcut(menu.get_item_index(ASK), shortcuts.get_shortcut(ASK_SHORTCUT))
	if has_error:
		menu.add_item(L.t("Explain the last error"), EXPLAIN_ERROR)
	if not recent.is_empty():
		var past: PopupMenu = menu.get_node_or_null("Recent")
		if past == null:
			past = PopupMenu.new()
			past.name = "Recent"
			menu.add_child(past)
		past.clear()
		for i in recent.size():
			past.add_item(recent[i] if recent[i].length() <= RECENT_CHARS else recent[i].left(RECENT_CHARS - 1).strip_edges() + "…", i)
		if show_past.is_valid() and not past.id_pressed.is_connected(show_past):
			past.id_pressed.connect(show_past)
		menu.add_submenu_node_item(L.t("Recent questions"), past)
	if fix != SETTINGS:
		menu.add_item(L.t("Settings…"), SETTINGS)
	if fix != SHOW_LOGS:
		menu.add_item(L.t("Show log"), SHOW_LOGS)
	menu.add_item(L.t("Copy debug info…"), DEBUG_INFO)
	menu.add_item(L.t("Getting started"), GETTING_STARTED)
	menu.add_item(L.t("About Knochengeist"), ABOUT)
	if course_up:
		menu.add_separator()
		menu.add_item(L.t("Open the course page"), COURSE_PAGE)


static func _line(menu: PopupMenu, text: String, id: int) -> void:
	menu.add_item(text, id)
	menu.set_item_disabled(menu.get_item_index(id), true)


## The line that says what's answering. `tool_name` names another tool than the one in use (Settings).
static func state(course_up: bool, claude: String, tool_name := "") -> String:
	var named := tool_name if tool_name != "" else (Brain.shown_name() if claude in NAMES_THE_SOURCE else Brain.tool_name())
	var line: String = L.t(LINES.get(claude, LINES["checking"]))
	return L.t("Using the course page") if course_up else (line % named if line.contains("%s") else line)


static func fix_label(claude: String) -> String:
	if not FIXES.has(claude):
		return ""
	var label: String = L.t(FIXES[claude][0])
	return label % Brain.tool_name() if label.contains("%s") else label


static func fix_entry(claude: String) -> int:
	return FIXES[claude][1] if FIXES.has(claude) else -1


static func can_answer(course_up: bool, claude: String) -> bool:
	return course_up or claude in ["checking", "ready"]


# Registered once: after that the keys are his, kept by Godot through restarts.
static func offer_shortcut() -> void:
	var shortcuts := EditorInterface.get_editor_settings()
	if shortcuts.has_shortcut(ASK_SHORTCUT):
		return
	var keys := InputEventKey.new()
	keys.keycode = KEY_G
	keys.alt_pressed = true
	var shortcut := Shortcut.new()
	shortcut.resource_name = "Ask Cartridge"
	shortcut.events = [keys]
	shortcuts.add_shortcut(ASK_SHORTCUT, shortcut)


static func ask_keys() -> String:
	var shortcuts := EditorInterface.get_editor_settings()
	return shortcuts.get_shortcut(ASK_SHORTCUT).get_as_text() if shortcuts.has_shortcut(ASK_SHORTCUT) else "Option+G"
