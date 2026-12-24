@tool
extends EditorPlugin

const Json := preload("quiet_json.gd")
const L := preload("l10n.gd")
# The Knochengeist helper (#44). Tells the course app what this editor shows, the things on screen
# Stuck? may name (buttons, scene tree rows, inspector properties), and points at the one it names
# with a flying ghost and an inked ring (pointer.gd). The app's side is course/src/lib/server/godot-link.ts.
#
# It talks to the app through app.gd, and reads what's on screen through screen.gd.
# KG_HELPER_URL is the app's address; without it, a headless Godot (the checker's runs) leaves the
# helper off.
#
# In the toolbar it's one quiet button with the ghost: dimmed while the course page is off, with a
# dot in the editor's accent color once it's connected. Godot's own theme colors, scale and focus
# rules are used for that button; only the ghost, its ring and its cards look like Knochengeist.
#
# Option+G (or the button's menu) asks the ghost anything about Godot without leaving it (ask.gd):
# a general Godot helper, not a lesson one. Words first; Show me then points, when the answer named
# something on screen. After he clicks what was shown, it looks at the screen again and goes on to the
# next click, to the end of what he wanted, like a tutor pointing over his shoulder. It can point
# inside dialogs too (Create New Node): each window gets its own ghost.

const Pointer := preload("pointer.gd")
const Bubble := preload("bubble.gd")
const Ask := preload("ask.gd")
const Stream := preload("stream.gd")
const Brain := preload("brain.gd")
const Tags := preload("tags.gd")
const Menu := preload("menu.gd")
const Settings := preload("settings.gd")
const Context := preload("context.gd")
const Updates := preload("updates.gd")
const Answers := preload("answers.gd")
const Hints := preload("hints.gd")
const Mark := preload("mark.gd")
const ROW := "row:"
const MARK_FROM_HINT := 2      # the first hint is words only: a box around the node already shows where to look
const Names := preload("names.gd")
const Errors := preload("errors.gd")
const Manual := preload("manual.gd")
const Ring := preload("ring.gd")
const Docs := preload("docs.gd")
const Screen := preload("screen.gd")
const App := preload("app.gd")
const Walk := preload("walk.gd")
const Hidden := preload("hidden.gd")
const System := preload("system.gd")
const CHECK_UPDATES_AFTER_S := 5.0
const SAVED_LACKING_S := 10.0
const BADGE_RADIUS := 4.5
const BADGE_INK := Color(0.1, 0.1, 0.1)
const SIGN_IN_CHECK := "Reply with the single word OK."
const NOT_CHECKED := "not_checked"
# Where right-click offers "Ask Cartridge about this". The Inspector's spot came in Godot 4.7, so on 4.6 it's left out.
static func slots() -> Array:
	var found := [EditorContextMenuPlugin.CONTEXT_SLOT_SCENE_TREE, EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM, EditorContextMenuPlugin.CONTEXT_SLOT_SCRIPT_EDITOR_CODE]
	var inspector := Context.inspector_slot()
	if inspector >= 0:
		found.append(inspector)
	return found
const CODE_LINES_KEPT := 200
const COURSE_CODE_CHARS := 1200
const NOT_ALLOWED := "%s wasn't run. Ask again to allow it."
const RUNS_HERE := "Knochengeist runs %s on this computer to answer."
const CONSENT_TITLE := "Allow Knochengeist to use %s?"
const README := "https://github.com/Eldriss-Studio/knochengeist-godot#readme"
const RELEASES := "https://github.com/Eldriss-Studio/knochengeist-godot/releases"
const ISSUES := "https://github.com/Eldriss-Studio/knochengeist-godot/issues"
const ALONE := Walk.ALONE
const FROM_THE_PAGE := "the course page"
const CONTRACT := 1              # the version of the messages it speaks; the app refuses another

var url := ""
var button: Button               # in the editor's top bar: the ghost, and whether the course page is connected
var dot: Control
var badge: Control
var menu: PopupMenu
var tools_menu: PopupMenu
var course_shown := false
const TERMINAL_RESULT := "in-terminal-result.txt"   # the closing terminal's report: its exit code, then its last lines
const TERMINAL_LINES_KEPT := 20
const TERMINAL_GIVE_UP_S := 15 * 60
# The script around a terminal command on Mac and Linux. It runs the command, so he sees it work,
# then writes its exit code and last lines where Godot looks, in one move so Godot never reads half.
const CLOSING_SCRIPT := """#!/bin/sh
# runs: {cmd}
# result: {result}
r='{result}'
tty=$(tty)
{ {cmd}; echo $? > "$r.code"; } 2>&1 | tee "$r.out"
{ cat "$r.code" 2>/dev/null || echo 1; tail -n {kept} "$r.out"; } > "$r.part"
rm -f "$r.code" "$r.out"
mv "$r.part" "$r"
{close}exit 0
"""
# The same on Windows. The console shows the command's own output; the result keeps its exit code, then
# the last lines a second run of nothing could keep (cmd has no tee), so it says where to look instead.
const WINDOWS_CLOSING_SCRIPT := "@echo off\r\nrem runs: {cmd}\r\nrem result: {result}\r\ncall {cmd}\r\n(echo %errorlevel%)>\"{result}.part\"\r\nmove /y \"{result}.part\" \"{result}\" >nul\r\n"
# Terminal keeps a window open after its command ends. Once this script has ended, Terminal is asked to
# close the window whose tab has this tty; nohup keeps the asking alive after the script's own exit.
const CLOSE_ON_MAC := """nohup sh -c 'sleep 1; osascript -e "on run argv" -e "tell application \\"Terminal\\"" -e "set found to missing value" -e "repeat with w in windows" -e "repeat with t in tabs of w" -e "if tty of t is item 1 of argv then set found to w" -e "end repeat" -e "end repeat" -e "if found is not missing value then close found" -e "end tell" -e "end run" "$0"' "$tty" >/dev/null 2>&1 &
"""
const SETTLED := ["checking", "ready", "unpicked"]   # states coming back to Godot doesn't check again: nothing he did outside Godot changes them
var claude_state := "checking"     # whether a question can be answered: the tool's state, or what its source still lacks
var tool_state := "checking"       # the AI tool's own state, as its check found it
var consent_window: ConfirmationDialog
var hello_planned := false
var context_menus: Array = []
var updates: Node
var answers := Answers.new()
var thread: Array = []             # this card's questions and answers, oldest first, for follow-ups
var walk_turns: Array = []         # kept apart from thread: closing the card for Show me clears thread
var answer_rated := false
const THREAD_KEPT := 3
const THREAD_ANSWER_CHARS := 600
var answer_record := ""
var ask_sent := ["", ""]           # the system prompt and question last sent for the card, for a name-check retry
var name_retried := false          # this question was already asked again over a name
var name_wrong := PackedStringArray()
var unchecked := PackedStringArray()
var errors := Errors.new()
var errors_seen := 0               # error rows in the Debugger last time it looked
var error_offered := false         # one offer per run of the game
var was_playing := false
var last_error := {}
var errors_in := 0.0
const LOOK_FOR_ERRORS_S := 1.0
const HELLO_WAITS_S := 2.0
const HELLO_S := 9.0
const OFFER_S := 12.0   # names still not in his Godot after the retry: the card says to check them            # the record of the answer on the card, for whether it helped and how the walk ended
const SHARED_UNHELPFUL := 5
const LONG_TEXT_MAX_SHARE := 0.5       # of the editor's height: past that the list of what is sent scrolls
const DEBUG_BOX_MAX_SHARE := 0.75      # of the editor's height: past that the debug text scrolls
var docs: Node
var manual: Node
var ring: Control                  # around the toolbar ghost, once the plan's limit is nearly used up
var update_to := ""                # a newer version, once the check finds one
var update_notes := ""
var asking_about := ""             # what he right-clicked, added to the next question
var asked_about := ""
var hello: Control        # the hello: a ring around the ghost's button, with the words beside it
var ask_box: Control             # Stuck?, asked from here
var ask_stream: RefCounted
var brain: RefCounted
var brain_for := ""
var check_asker: Settings
var tags: RefCounted
var answer_said := ""
var answer_text := ""
var walk_said := ""
var walk_answer := ""
var ask_words := ""
var ask_reply = null             # the answer's last line: { ask, answer, steps, closing }, or why it couldn't
var answer_ask := 0              # the last answer's id and the target it named
var answer_target := ""
var mark: Control                 # the box around the node an answer names
var answer_seen: Hints           # how much of the last answer he has opened
var answer_can_show := false     # Show me is offered with the answer as the card shows it now
var hints_asked := false         # this question went out with the words that ask for hints
var hint_showing := false        # the first hint is on the card while the rest still comes
var answer_reachable := false    # Show me can lead to its first click: on screen, or in a menu, tab or section
var project := ""
var ghost: Texture2D
var note: Control                # a short line under the button: thinking, or done
var in_terminal: GDScript         # the tool whose installer or sign-in runs in a terminal now
var in_terminal_for := ""         # "install" or "sign_in"
var in_terminal_since := 0.0      # when it started, in seconds since Godot started
var after_terminal := ""          # what just finished in a terminal: the next check says what comes next
var answer_plan: Array = []      # the last answer's plan, until he presses Show me
var answer_closing := ""
var walk                         # the walk-through (walk.gd)
var walk_ask: int:
	get: return walk.walk_ask
	set(value): walk.walk_ask = value
var walk_clicked: Array:
	get: return walk.walk_clicked
	set(value): walk.walk_clicked = value
var walk_plan: Array:
	get: return walk.walk_plan
	set(value): walk.walk_plan = value
var walk_i: int:
	get: return walk.walk_i
	set(value): walk.walk_i = value
var walk_closing: String:
	get: return walk.walk_closing
	set(value): walk.walk_closing = value
var walk_target: String:
	get: return walk.walk_target
	set(value): walk.walk_target = value
var typed_in: Dictionary:
	get: return walk.typed_in
	set(value): walk.typed_in = value
var pointers: Dictionary:
	get: return walk.pointers
	set(value): walk.pointers = value
var screen := Screen.new()
var places: Dictionary:          # target id -> screen.gd's Target: what was on screen when it last looked
	get: return screen.things
var app: Node                    # the link to the course app (app.gd)
var app_up: bool:                # the app answered on its port; until then only knock
	get: return app != null and app.app_up
var host: String:
	get: return app.host if app else ""
var port: int:
	get: return app.port if app else 0


func _init() -> void:
	walk = Walk.new(self)


func _enter_tree() -> void:
	L.load_all()                       # its own words in the editor's language, before anything is shown
	var from_env := OS.get_environment("KG_HELPER_URL")
	if DisplayServer.get_name() == "headless" and from_env == "":
		return
	url = (from_env if from_env != "" else "http://127.0.0.1:4173").trim_suffix("/")
	project = ProjectSettings.globalize_path("res://").trim_suffix("/")
	app = App.new(url, project, CONTRACT)
	app.went.connect(_show_up)
	app.refused.connect(_refused)
	app.pointed.connect(_point_came)
	app.next_came.connect(walk.next_came)
	app.pick_came.connect(walk.pick_came)
	add_child(app)
	Brain.offer_settings()
	Menu.offer_shortcut()
	Updates.offer_setting()
	Hints.offer_setting()
	brain = Brain.new()
	brain.piece.connect(_brain_piece)
	brain.done.connect(_brain_done)
	brain.checked.connect(_claude_checked)
	ask_stream = Stream.new()
	ask_stream.line.connect(_answer_line)
	ask_stream.done.connect(_answer_came)
	ghost = _svg("ghost.svg", 44.0)
	ask_box = Ask.new()
	ask_box.mascot = ghost
	ask_box.asked.connect(_ask)
	ask_box.show_me.connect(_show_me)
	ask_box.another_hint.connect(func():
		answer_seen.another()
		_opened_more())
	ask_box.tell_me.connect(func():
		answer_seen.tell()
		_opened_more())
	ask_box.closed.connect(ask_stream.stop)          # he closed the card: the rest of the answer isn't wanted
	ask_box.closed.connect(_stop_answering)
	ask_box.closed.connect(func(): thread.clear())
	ask_box.rated.connect(func(helped: bool, note: String):
		answer_rated = true
		answers.rated(answer_record, helped, note))
	ask_box.closed.connect(func(): asking_about = "")
	ask_box.copied.connect(func(): if ask_box.following: answers.used(answer_record, "copies"))
	ask_box.opened.connect(func(_address: String): if ask_box.following: answers.used(answer_record, "links"))
	ask_box.more.connect(func():
		walk.keep_going()               # before the card closes: closing it at the pause would end the walk
		ask_box.close())
	ask_box.closed.connect(walk.done_at_pause)
	ask_box.stopped.connect(ask_stream.stop)
	ask_box.stopped.connect(_stop_answering)
	ask_box.offered.connect(_offered)
	ask_box.stopped.connect(_stopped)
	mark = Mark.new()
	mark.while_shown = func() -> bool: return ask_box.visible and ask_box.following
	EditorInterface.get_base_control().add_child(mark)
	ask_box.closed.connect(mark.clear)
	EditorInterface.get_base_control().add_child(ask_box)
	_make_button()
	updates = Updates.new(int(_version()), (get_script() as Script).resource_path.get_base_dir())
	updates.found.connect(func(version: String, notes: String):
		update_to = version
		update_notes = notes
		_show_up(course_shown))
	updates.installed.connect(_updated)
	updates.failed.connect(_update_failed)
	add_child(updates)
	docs = Docs.new()
	add_child(docs)
	manual = Manual.new()
	add_child(manual)
	docs.manual = manual
	get_tree().create_timer(CHECK_UPDATES_AFTER_S).timeout.connect(func():
		if is_instance_valid(updates) and not course_shown:      # the course page keeps its own copy in step
			updates.check())
	for slot in slots():
		var menu_plugin := Context.new(slot, _svg("icon.svg", 16.0))
		menu_plugin.picked.connect(_ask_about)
		add_context_menu_plugin(slot, menu_plugin)
		context_menus.append(menu_plugin)
	set_process(true)
	_show_up(false)
	brain.check()


func _exit_tree() -> void:
	L.unload()
	for menu_plugin in context_menus:
		remove_context_menu_plugin(menu_plugin)
	context_menus.clear()
	if is_instance_valid(consent_window):
		consent_window.queue_free()
	if brain:
		brain.stop()
		brain.stop_check()
		brain.kill_all()
	if ask_stream:
		ask_stream.stop()
	for p in pointers.values():
		if is_instance_valid(p):
			p.queue_free()
	if is_instance_valid(mark):
		mark.queue_free()
	if note and is_instance_valid(note):
		note.queue_free()
	if hello:
		hello.queue_free()
	if ask_box:
		ask_box.queue_free()
	if button:
		remove_control_from_container(CONTAINER_TOOLBAR, button)
		button.queue_free()
	if tools_menu:
		remove_tool_menu_item("Knochengeist")       # Godot frees the submenu with it


# Called only when the helper is turned off in Project Settings > Plugins, not when the editor closes.
func _disable_plugin() -> void:
	var settings := EditorInterface.get_editor_settings()
	if settings.has_shortcut(Menu.ASK_SHORTCUT):
		settings.remove_shortcut(Menu.ASK_SHORTCUT)
	for key in ["claude_allowed", "said_hello", Updates.CHECKED_AT]:
		settings.set_project_metadata("knochengeist", key, null)
	_delete_folder(Brain.log_path().get_base_dir())


func _delete_folder(path: String) -> void:
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	for dir in DirAccess.get_directories_at(path):
		_delete_folder(path.path_join(dir))
	DirAccess.remove_absolute(path)


# One of the helper's own drawings, at the editor's scale (and sharp on a dense screen).
func _svg(file: String, px: float) -> Texture2D:
	var path: String = (get_script() as Script).resource_path.get_base_dir().path_join(file)
	var image := Image.new()
	# the drawings are 24 units wide
	if image.load_svg_from_string(FileAccess.get_file_as_string(path), px * EditorInterface.get_editor_scale() * 2.0 / 24.0) != OK:
		return null
	return ImageTexture.create_from_image(image)


func _make_button() -> void:
	var scale := EditorInterface.get_editor_scale()
	button = Button.new()
	button.flat = true
	button.icon = _svg("icon.svg", 21.0)     # the ghost fills about three quarters of its box
	button.add_theme_constant_override("icon_max_width", int(21 * scale))
	button.accessibility_name = L.t("Knochengeist menu")
	ring = Ring.new()
	button.add_child(ring)
	dot = Control.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.set_anchors_preset(Control.PRESET_FULL_RECT)
	dot.draw.connect(func(): dot.draw_circle(Vector2(dot.size.x - 5 * scale, 5 * scale), 3 * scale, button.get_theme_color("accent_color", "Editor")))
	button.add_child(dot)
	badge = Control.new()
	badge.name = "Badge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_preset(Control.PRESET_FULL_RECT)
	badge.visible = false
	badge.draw.connect(_draw_badge)
	button.add_child(badge)
	menu = PopupMenu.new()
	menu.id_pressed.connect(_chose)
	menu.about_to_popup.connect(_hello_leaves)
	menu.about_to_popup.connect(func(): _show_up(course_shown))      # the keys he picked may have changed
	button.add_child(menu)
	tools_menu = PopupMenu.new()
	tools_menu.name = "Knochengeist"
	tools_menu.id_pressed.connect(_chose)
	tools_menu.about_to_popup.connect(_hello_leaves)
	tools_menu.about_to_popup.connect(func(): _show_up(course_shown))
	add_tool_submenu_item("Knochengeist", tools_menu)
	button.pressed.connect(func():
		menu.position = Vector2i(button.get_screen_position() + Vector2(0, button.size.y))
		menu.popup())
	add_control_to_container(CONTAINER_TOOLBAR, button)


func _show_up(up: bool) -> void:
	course_shown = up
	if up and ask_box and ask_box.visible and ask_box.offering == "pick":
		ask_box.close()                  # the course page answers: there's nothing to pick
	dot.visible = up
	var can := Menu.can_answer(up, claude_state)
	badge.visible = not can
	if can and ask_box and ask_box.visible and Menu.FIXES.has(ask_box.offering) and not ask_box.ask_button.visible:
		ask_box.close()                  # fixed while the card that only offered the fix was up
	var state := Menu.state(up, claude_state)
	button.tooltip_text = L.t("Knochengeist: %s.") % state + " " + (L.t("%s to ask.") % Menu.ask_keys() if can else L.t("Click to see what's wrong."))
	if ring and brain and not up:
		ring.show_used(float(brain.limit.get("used", -1.0)), brain.limit.get("status") == "allowed_warning")
		if ring.visible:
			button.tooltip_text += " " + brain.usage_line() + "."
	var newer := update_to if not up else ""
	var recent := PackedStringArray(answers.asked(Menu.RECENT).map(func(record): return str(record.get("question", "")).strip_edges()))
	var nearly_out: bool = ring != null and ring.visible and brain != null and not up
	var used: String = brain.usage_line() if nearly_out else ""
	var plan: String = brain.menu_line(not nearly_out) if brain else ""
	for filled in [menu, tools_menu]:
		Menu.fill(filled, up, claude_state, used, plan, newer, recent, _show_past, not last_error.is_empty())


func _draw_badge() -> void:
	var scale := EditorInterface.get_editor_scale()
	var centre := Vector2(badge.size.x - BADGE_RADIUS * scale, badge.size.y - BADGE_RADIUS * scale)
	badge.draw_circle(centre, BADGE_RADIUS * scale, button.get_theme_color("warning_color", "Editor"))
	var font := button.get_theme_font("bold", "EditorFonts")
	var font_size := int(BADGE_RADIUS * 1.6 * scale)
	var mark_size := font.get_string_size("!", HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	badge.draw_string(font, centre + Vector2(-mark_size.x / 2.0, font.get_ascent(font_size) / 2.0 - font.get_descent(font_size) / 2.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, BADGE_INK)


func _claude_checked(state: String, _path: String) -> void:
	tool_state = state
	var gap := Brain.source_gap() if state in Settings.SOURCE_NEEDS_NO_SIGN_IN else ""
	claude_state = gap if gap != "" else state
	_show_up(course_shown)
	if after_terminal != "" and state != "checking":
		_say_what_next(state)
	if state != "checking" and docs:
		docs.start()                     # after the check, so the two don't compete when Godot starts
		manual.start()
	if state != "checking" and not hello_planned:
		hello_planned = true
		get_tree().create_timer(0.5).timeout.connect(_say_hello)    # once the toolbar is laid out


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and brain and tool_state not in SETTLED:
		brain.check()


func _chose(id: int) -> void:
	match id:
		Menu.ASK:
			_open_ask()
		Menu.EXPLAIN_ERROR:
			_explain_error()
		Menu.SETTINGS:
			_open_settings()
		Menu.PICK:
			_open_settings()
		Menu.INSTALL:
			_install()
		Menu.SIGN_IN:
			_sign_in()
		Menu.SHOW_LOGS:
			if not FileAccess.file_exists(Brain.log_path()):
				Brain.log_line("The log was opened before anything went wrong.")
			System.open(Brain.log_path())
		Menu.DEBUG_INFO:
			_open_debug_info()
		Menu.GETTING_STARTED:
			_say_hello(true)
		Menu.ABOUT:
			_open_about()
		Menu.UPDATE:
			_open_update()
		Menu.COURSE_PAGE:
			System.open(url + "/learn")


func _open_settings() -> void:
	var settings := Settings.new(brain, tool_state, docs)
	settings.sign_in.connect(_sign_in)
	settings.install.connect(_install)
	settings.check_sign_in.connect(_check_sign_in.bind(settings))
	settings.confirmed.connect(brain.check)
	settings.saved_lacking.connect(func(why: String): _note(why, SAVED_LACKING_S))
	EditorInterface.popup_dialog_centered(_closes_itself(settings))
	settings.tool_list.grab_focus()


## What the button on an offer does: pick an AI tool, sign in, or show what went wrong.
func _offered(what: String) -> void:
	ask_box.close()
	if Menu.FIXES.has(what):
		_chose(Menu.fix_entry(what))
		return
	match what:
		"pick":
			_open_settings()
		"sign_in":
			_sign_in()
		"show_log":
			System.open(Brain.log_path())


## After an installer or a sign-in ended in a terminal: what the check found, and what comes next.
func _say_what_next(state: String) -> void:
	after_terminal = ""
	if state == "ready":
		_note(L.t("%s is ready. Press %s to ask me anything.") % [Brain.tool_name(), Menu.ask_keys()], 10.0)
	elif state == "signed_out":
		ask_box.offer(L.t("%s is installed. Next, sign in.") % Brain.tool_name(), L.t("Sign in…"), "sign_in")
		_place_card()
	elif Menu.FIXES.has(claude_state):
		_offer_fix()
	else:
		_note(Brain.problem_text(state), 10.0)


## The card that asks him to pick his AI tool, before anything is checked or run.
func _offer_pick() -> void:
	ask_box.offer(Brain.problem_text("unpicked"), L.t("Pick…"), "pick")
	_place_card()
	if app and app.refused_for > 0.0:
		ask_box.aside(_refused_text())      # this card took the place of the note that said it


## Settings' "Check sign-in now": one short question with nothing of his in it.
func _check_sign_in(asker: Settings) -> void:
	if brain_for != "":                 # a question is being answered: the check would stop it
		asker.sign_in_checked(NOT_CHECKED)
		return
	check_asker = asker
	brain_for = "check"
	_run_claude(SIGN_IN_CHECK, SIGN_IN_CHECK)


func _stop_answering() -> void:
	if brain_for != "check":            # Settings' sign-in check isn't the card's to stop
		brain.stop()


func _sign_in_checked(problem: String) -> void:
	if is_instance_valid(check_asker):
		check_asker.sign_in_checked(problem)
	check_asker = null


func _offer_fix() -> void:
	if claude_state == "unpicked":
		_offer_pick()
		return
	ask_box.offer(Brain.problem_text(claude_state), Menu.fix_label(claude_state), claude_state)
	_place_card()


## Signs in to this tool, or the one in use, in his own setup: Claude Code signs in when it's run,
## Codex with "codex login", Copilot with "copilot login".
func _sign_in(tool: GDScript = null) -> void:
	var adapter: GDScript = tool if tool else Brain.adapter()
	var run: PackedStringArray = adapter.login_args(Brain.find_for(adapter))
	var by_hand := L.t("Open a terminal, run %s, and sign in. Then ask again.") % adapter.LOGIN_HINT
	if run.size() == 1:
		_in_terminal(run, by_hand)       # Claude Code signs in inside its own chat, which he closes himself
	else:
		_in_closing_terminal(adapter, "sign_in", run, by_hand)


## Runs this tool's own installer, or the one in use's, in a terminal he watches. Coming back to Godot
## checks again.
func _install(tool: GDScript = null) -> void:
	var adapter: GDScript = tool if tool else Brain.adapter()
	_in_closing_terminal(adapter, "install", adapter.install_args(), L.t("Open a terminal and install %s from %s. Then ask again.") % [adapter.NAME, adapter.INSTALL_PAGE])


## Runs an installer or a sign-in in a terminal that closes itself when it ends, then says in Godot
## how it went and what comes next. A small script around the command writes its exit code and its
## last lines to RESULT, then closes its window.
func _in_closing_terminal(adapter: GDScript, what: String, run: PackedStringArray, by_hand: String) -> void:
	if in_terminal != null:
		return                           # one at a time: the line under the ghost already says what runs
	var dir := OS.get_user_data_dir().path_join("kg_helper")
	DirAccess.make_dir_recursive_absolute(dir)
	var result := dir.path_join(TERMINAL_RESULT)
	DirAccess.remove_absolute(result)
	var windows := OS.get_name() == "Windows"
	if windows:
		result = result.replace("/", "\\")    # cmd reads a forward slash as the start of an option
	var script := dir.path_join("in-terminal" + (".cmd" if windows else ".command"))
	if windows:
		script = script.replace("/", "\\")
	var file := FileAccess.open(script, FileAccess.WRITE)
	if file == null:
		_in_terminal(run, by_hand)
		return
	file.store_string(_closing_script(run, result, windows))
	file.close()
	if not windows:
		OS.execute("chmod", ["+x", script])
	var terminal := OS.get_environment("KG_HELPER_TERMINAL")
	if terminal != "":
		OS.create_process(terminal, [script])
	elif OS.get_name() == "macOS":
		OS.create_process("open", ["-a", "Terminal", script])
	elif windows:
		OS.create_process("cmd.exe", ["/c", "start", "", "cmd.exe", "/c", script])     # /c: the window closes when the script ends
	elif not _in_terminal(PackedStringArray(["/bin/sh", script]), by_hand):
		return                           # no terminal to open: the note says how to do it by hand
	in_terminal = adapter
	in_terminal_for = what
	in_terminal_since = Time.get_ticks_msec() / 1000.0
	_watch_terminal()


## The script around a terminal command. Its first lines name the command and where it reports, so
## anyone reading it (or a test's stand-in terminal) sees both.
static func _closing_script(run: PackedStringArray, result: String, windows: bool) -> String:
	if windows:
		var line := " ".join(Array(run).map(func(part: String): return ('"%s"' % part) if part.contains(" ") else part))
		return WINDOWS_CLOSING_SCRIPT.format({"cmd": line, "result": result, "kept": TERMINAL_LINES_KEPT})
	var quoted := PackedStringArray()
	for part in run:
		quoted.append("'%s'" % part.replace("'", "'\\''"))
	var cmd := " ".join(quoted)
	return CLOSING_SCRIPT.format({"cmd": cmd, "result": result.replace("'", "'\\''"), "kept": TERMINAL_LINES_KEPT, "close": CLOSE_ON_MAC if OS.get_name() == "macOS" else ""})


## While a terminal command runs: a ticking line under the ghost, then what it came to.
func _watch_terminal() -> void:
	if in_terminal == null:
		return
	var result := OS.get_user_data_dir().path_join("kg_helper").path_join(TERMINAL_RESULT)
	var waited := Time.get_ticks_msec() / 1000.0 - in_terminal_since
	if FileAccess.file_exists(result):
		_terminal_ended(FileAccess.get_file_as_string(result))
		DirAccess.remove_absolute(result)
		return
	if waited > TERMINAL_GIVE_UP_S:
		_note(L.t("%s is still going in the terminal after 15 minutes. When it ends, come back to Godot.") % in_terminal.NAME, 10.0)
		in_terminal = null
		return
	var line := (L.t("Installing %s in a terminal window… %s") if in_terminal_for == "install" else L.t("Signing in to %s in a terminal window… %s")) % [in_terminal.NAME, "%d:%02d" % [int(waited) / 60, int(waited) % 60]]
	if note and is_instance_valid(note) and note.get_meta("terminal", false):
		note.say(line, 250.0)
	else:
		_note(line, TERMINAL_GIVE_UP_S)
		if note:
			note.set_meta("terminal", true)
	get_tree().create_timer(1.0).timeout.connect(_watch_terminal)


func _terminal_ended(said: String) -> void:
	var lines := said.strip_edges().split("\n")
	var ok := lines.size() > 0 and lines[0].strip_edges() == "0"
	var tool := in_terminal
	var what := in_terminal_for
	in_terminal = null
	if note and is_instance_valid(note) and note.get_meta("terminal", false):
		note.queue_free()
	Brain.log_line("%s %s %s. Its last lines: %s" % [tool.NAME, "installer" if what == "install" else "sign-in", "finished" if ok else "failed", " / ".join(lines.slice(1)).strip_edges()])
	if not ok and lines.size() > 1:
		ask_box.offer((L.t("%s couldn't be installed. Show log in Cartridge's menu has what its installer said.") if what == "install" else L.t("Signing in to %s didn't finish. Show log in Cartridge's menu has what it said.")) % tool.NAME, L.t("Show log"), "show_log")
		_place_card()
		return
	if not ok:                           # Windows keeps no lines of what it said
		_note((L.t("%s couldn't be installed. Try Install… again, or install it from %s.") % [tool.NAME, tool.INSTALL_PAGE]) if what == "install" else (L.t("Signing in to %s didn't finish. Try Sign in… again.") % tool.NAME), 12.0)
		return
	if tool != Brain.adapter() or not Brain.picked():
		_note(L.t("%s is installed. Pick it in Settings to use it.") % tool.NAME, 8.0)
		return
	after_terminal = what
	brain.check()


## Opens a terminal running this command line; `by_hand` says what to do when there is no terminal.
func _in_terminal(run: PackedStringArray, by_hand: String) -> bool:
	var terminal := OS.get_environment("KG_HELPER_TERMINAL")
	if terminal != "":
		OS.create_process(terminal, run)
	elif OS.get_name() == "macOS":
		if run.size() == 1:
			OS.create_process("open", ["-a", "Terminal", run[0]])
		else:
			# Terminal opens a file, not a command line: a small .command file runs it.
			var script := OS.get_user_data_dir().path_join("kg_helper").path_join("plain-terminal.command")
			DirAccess.make_dir_recursive_absolute(script.get_base_dir())
			var file := FileAccess.open(script, FileAccess.WRITE)
			if file:
				var line := PackedStringArray()
				for part in run:
					line.append("'%s'" % part.replace("'", "'\\''"))
				file.store_string("#!/bin/sh\nexec %s\n" % " ".join(line))
				file.close()
				OS.execute("chmod", ["+x", script])
				OS.create_process("open", ["-a", "Terminal", script])
	elif OS.get_name() == "Windows":
		var console := PackedStringArray(["/c", "start", "", "cmd.exe", "/k"])
		console.append_array(run)
		OS.create_process("cmd.exe", console)
	else:
		# Linux: the default terminal, or the first common one there is
		for app in [["x-terminal-emulator", "-e"], ["gnome-terminal", "--"], ["konsole", "-e"], ["xterm", "-e"]]:
			var found := _on_path(app[0])
			if found != "":
				var args := PackedStringArray([app[1]])
				args.append_array(run)
				OS.create_process(found, args)
				return true
		_note(by_hand, 10.0)
		return false
	return true


static func _on_path(app: String) -> String:
	for dir in OS.get_environment("PATH").split(":", false):
		if FileAccess.file_exists(dir.path_join(app)):
			return dir.path_join(app)
	return ""


func _run_claude(system: String, prompt: String, working_note := "") -> void:
	if brain_for != "check" and is_instance_valid(check_asker):     # this run replaces a sign-in check still going
		_sign_in_checked(NOT_CHECKED)
	var claude := Brain.find_claude()
	var settings := EditorInterface.get_editor_settings()
	if not Brain.picked() or not FileAccess.file_exists(claude) or settings.get_project_metadata("knochengeist", "claude_allowed", "") == Brain.consent_key():
		brain.ask(system, prompt)          # with no Claude Code, the brain says how to install it
		return
	if is_instance_valid(consent_window):
		consent_window.queue_free()
	var window := ConfirmationDialog.new()
	consent_window = window
	var asked_for := brain_for
	var card_waits: bool = asked_for == "ask" and ask_box.musing
	if card_waits:
		ask_box.waiting()
	window.title = L.t(CONSENT_TITLE) % Brain.tool_name()
	window.add_child(_what_goes_where())
	window.ok_button_text = L.t("Allow")
	window.cancel_button_text = L.t("Don't allow")
	window.min_size = Vector2i(460, 0) * EditorInterface.get_editor_scale()
	window.confirmed.connect(func():
		settings.set_project_metadata("knochengeist", "claude_allowed", Brain.consent_key())
		var still_wanted := ask_box.visible if asked_for == "ask" else (walk_ask != 0 or asked_for == "check")
		if still_wanted:
			if card_waits:
				ask_box.thinking()
			elif asked_for != "ask" and asked_for != "check":
				_note(working_note, 60.0, true)
			brain.ask(system, prompt))
	window.canceled.connect(func():
		if asked_for == "ask":
			if ask_box.visible:
				ask_box.failed(L.t(NOT_ALLOWED) % Brain.tool_name())
		elif asked_for == "check":
			brain_for = ""
			_sign_in_checked(NOT_CHECKED)
		else:
			walk.ended(walk.REFUSED, L.t(NOT_ALLOWED) % Brain.tool_name(), 6.0))
	EditorInterface.popup_dialog_centered(_closes_itself(window))


func _asking_permission() -> bool:
	return is_instance_valid(consent_window) and consent_window.visible


func _version() -> String:
	var cfg := ConfigFile.new()
	cfg.load((get_script() as Script).resource_path.get_base_dir().path_join("plugin.cfg"))
	return str(cfg.get_value("plugin", "version", "?"))


func _open_debug_info() -> void:
	var window := AcceptDialog.new()
	window.title = L.t("Knochengeist debug info")
	window.ok_button_text = L.t("Copy")
	window.add_cancel_button(L.t("Close"))
	var box := VBoxContainer.new()
	var info := TextEdit.new()
	var base: String = brain.debug_info(_version())
	info.text = base
	info.editable = false
	info.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	info.custom_minimum_size = Vector2(520, 200) * EditorInterface.get_editor_scale()
	box.add_child(info)
	var share := CheckBox.new()
	share.text = L.t("Include my last %d answers that didn't help") % SHARED_UNHELPFUL
	var shortest := info.custom_minimum_size.y
	share.toggled.connect(func(on: bool):
		info.text = base + (_unhelpful_text() if on else "")
		await get_tree().process_frame                  # the lines wrap to the box's width a frame after the text changes
		if not is_instance_valid(window):
			return
		var needed := info.get_total_visible_line_count() * info.get_line_height() + info.get_theme_stylebox("normal").get_minimum_size().y
		info.custom_minimum_size.y = clampf(needed, shortest, EditorInterface.get_base_control().size.y * DEBUG_BOX_MAX_SHARE)
		window.reset_size()
		window.move_to_center())
	box.add_child(share)
	window.add_child(box)
	window.confirmed.connect(func(): System.copy(info.text))
	EditorInterface.popup_dialog_centered(_closes_itself(window))


# The conversation so far on this card, for a follow-up: its last few questions and answers.
func _earlier() -> String:
	if thread.is_empty():
		return ""
	var lines := PackedStringArray(["", "Earlier in this conversation:"])
	for said in thread.slice(max(0, thread.size() - THREAD_KEPT)):
		lines.append("They asked: " + str(said["question"]).strip_edges())
		lines.append("You answered: " + str(said["answer"]).left(THREAD_ANSWER_CHARS).replace("\n", " "))
	return "\n".join(lines) + "\n"


# The answer as far as he has opened it: the hint he is on, or all of it.
func _show_answer(whole: String) -> void:
	if answer_seen == null or answer_seen.full():
		ask_box.answered(whole, answer_can_show, answer_rated)
	else:
		ask_box.hinted(answer_seen.hint(), answer_seen.level, answer_can_show, answer_seen.has_another())
	mark.show_on(_node_named() if answer_seen == null or answer_seen.full() or answer_seen.level >= MARK_FROM_HINT else "")


# The node of his scene the answer is about: the Scene dock row its first step names, or "" for any other answer.
func _node_named() -> String:
	var first := str(answer_plan[0].get("id", "")) if answer_plan.size() > 0 and answer_plan[0] is Dictionary else ""
	var row := answer_target if answer_target.begins_with(ROW) else first      # the row as the Scene dock spells it, when the answer wrote "player."
	return row.trim_prefix(ROW) if row.begins_with(ROW) else ""


# He asked for the next hint or for the answer: the card, the record and the next follow-up go by it.
func _opened_more() -> void:
	var typed: String = ask_box.field.text
	answers.hinted(answer_record, answer_seen.hints, answer_seen.level)
	if answer_ask != ALONE:
		app.tell_opened(answer_ask, answer_seen.level)
	if not thread.is_empty():
		thread[-1]["answer"] = answer_seen.seen()
	_show_answer(answer_seen.answer)
	ask_box.fade_in()
	if not thread.is_empty() and str(thread[-1].get("note", "")) != "":
		ask_box.note(thread[-1]["note"], true)
	ask_box.field.text = typed
	if ask_box.get_viewport().gui_get_focus_owner() == null:
		ask_box.words.grab_focus()
	_place_card()


# A question from Recent questions: its answer again, from this computer, ready for a follow-up.
func _show_past(i: int) -> void:
	var found: Array = answers.asked(Menu.RECENT)
	if i >= found.size():
		return
	var record: Dictionary = found[i]
	if not _open_ask():
		return
	answer_said = str(record.get("question", ""))
	answer_record = str(record.get("id", ""))
	answer_ask = ALONE
	answer_plan = []
	var answer := str(record.get("answer", "")).replace("[lb]", "[")     # answers kept before version 56 were stored escaped
	answer_text = answer
	answer_seen = Hints.new(PackedStringArray(record.get("hints", [])), answer, int(record.get("hint_level", Hints.FULL)))
	thread = [{"question": answer_said, "answer": answer_seen.seen()}]
	answer_rated = false
	answer_can_show = false
	ask_box.prepare_above([], answer_said)
	_show_answer(answer)
	_place_card()


# The answers he marked as not helpful, as he'll see them before copying.
func _unhelpful_text() -> String:
	var found: Array = answers.recent_unhelpful(SHARED_UNHELPFUL)
	if found.is_empty():
		return "\n\nAnswers that didn't help: none yet."
	var lines := PackedStringArray(["", "", "Answers that didn't help:"])
	for i in found.size():
		lines.append("%d. Question: %s" % [i + 1, found[i].get("question", "")])
		lines.append("   Answer: %s" % str(found[i].get("answer", "")).replace("\n", " "))
		lines.append("   Note: %s" % found[i].get("note", ""))
	return "\n".join(lines)


func _open_about() -> void:
	var about := AcceptDialog.new()
	about.title = L.t("About Knochengeist")
	var box := VBoxContainer.new()
	var words := Label.new()
	words.text = L.t("Knochengeist, version %s.\nAsk anything about Godot with %s. Answers come from your %s.") % [_version(), Menu.ask_keys(), Brain.tool_name()] + (" " + L.t("With the course page open, answers come from it.") if course_shown else "")
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(460, 0) * EditorInterface.get_editor_scale()
	box.add_child(words)
	var sends := LinkButton.new()
	sends.text = L.t("What it sends to %s") % Brain.company()
	sends.pressed.connect(func():
		about.hide()                  # Godot opens one exclusive window at a time
		_open_disclosure.call_deferred())
	box.add_child(sends)
	for each in [["Read how it works", README], ["What's new in each version", RELEASES], ["Report a problem", ISSUES]]:
		var link := LinkButton.new()
		link.text = L.t(each[0])
		link.uri = each[1]
		box.add_child(link)
	var credit := Label.new()
	credit.text = L.t("The Godot manual pages: CC BY 3.0, by Juan Linietsky, Ariel Manzur and the Godot community.")
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credit.custom_minimum_size = Vector2(460, 0) * EditorInterface.get_editor_scale()
	credit.modulate = Color(1, 1, 1, 0.7)
	box.add_child(credit)
	var license := LinkButton.new()
	license.text = L.t("The CC BY 3.0 license")
	license.uri = "https://creativecommons.org/licenses/by/3.0/"
	box.add_child(license)
	about.add_child(box)
	EditorInterface.popup_dialog_centered(_closes_itself(about))


func _open_update() -> void:
	_hello_leaves()
	var window := ConfirmationDialog.new()
	window.title = L.t("Update Knochengeist")
	window.ok_button_text = L.t("Update")
	window.cancel_button_text = L.t("Not now")
	var words := Label.new()
	var notes := update_notes.replace("**", "").strip_edges()
	words.text = L.t("Version %s is out. You have version %s.\n\nWhat's new:\n%s\n\nUpdating replaces Knochengeist's folder, then asks you to reload the project.") % [update_to, _version(), notes if notes != "" else "See the release notes on GitHub."]
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(460, 0) * EditorInterface.get_editor_scale()
	window.add_child(words)
	window.confirmed.connect(updates.install)
	EditorInterface.popup_dialog_centered(_closes_itself(window))


func _updated(version: String) -> void:
	update_to = ""
	var window := ConfirmationDialog.new()
	window.title = L.t("Knochengeist updated")
	window.ok_button_text = L.t("Reload")
	window.cancel_button_text = L.t("Later")
	window.dialog_text = L.t("Version %s is installed. Reload the project to use it.") % version
	window.confirmed.connect(func(): EditorInterface.restart_editor(true))
	EditorInterface.popup_dialog_centered(_closes_itself(window))


func _update_failed(why: String) -> void:
	var window := AcceptDialog.new()
	window.title = L.t("Knochengeist didn't update")
	window.dialog_text = why + " " + L.t("Show log in Cartridge's menu has the details.")
	EditorInterface.popup_dialog_centered(_closes_itself(window))


func _open_disclosure() -> void:
	var window := AcceptDialog.new()
	window.title = L.t("What Knochengeist sends")
	var whole := _scrolling(Brain.disclosure())
	window.add_child(whole)
	EditorInterface.popup_dialog_centered(_closes_itself(window))
	_fit_in_the_editor(whole)


func _what_goes_where() -> Control:
	var box := VBoxContainer.new()
	var lead := _wrapped(Brain.goes_to())
	lead.add_theme_font_override("font", EditorInterface.get_editor_theme().get_font("bold", "EditorFonts"))
	box.add_child(lead)
	var runs_here := _wrapped(L.t(RUNS_HERE) % Brain.tool_name())
	box.add_child(runs_here)
	var whole := _scrolling(Brain.disclosure())
	whole.visible = false
	var list := whole.get_child(0) as Label
	list.focus_mode = Control.FOCUS_ALL
	var more := Button.new()
	more.text = L.t("What it sends")
	more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	more.pressed.connect(func():
		whole.visible = true
		list.grab_focus()
		for said_in_the_list: Control in [lead, runs_here, more]:
			said_in_the_list.visible = false
		_fit_in_the_editor(whole))
	box.add_child(more)
	box.add_child(whole)
	return box


func _scrolling(text: String) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var words := _wrapped(text)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(words)
	scroll.custom_minimum_size.x = words.custom_minimum_size.x + scroll.get_v_scroll_bar().get_combined_minimum_size().x
	return scroll


func _fit_in_the_editor(scroll: ScrollContainer) -> void:
	await get_tree().process_frame                  # the text wraps, and so has its height, a frame after it shows
	if not is_instance_valid(scroll) or not scroll.is_inside_tree():
		return
	var tallest := EditorInterface.get_base_control().size.y * LONG_TEXT_MAX_SHARE
	scroll.custom_minimum_size.y = minf((scroll.get_child(0) as Control).get_combined_minimum_size().y, tallest)
	var window := scroll.get_window()
	window.reset_size()
	window.move_to_center()


func _wrapped(text: String) -> Label:
	var words := Label.new()
	words.text = text
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(460, 0) * EditorInterface.get_editor_scale()
	return words


func _closes_itself(dialog: AcceptDialog) -> AcceptDialog:
	dialog.set_meta(Screen.OWN_WINDOW, true)
	dialog.visibility_changed.connect(func(): if not dialog.visible: dialog.queue_free())
	return dialog


func _say_hello(asked_for := false) -> void:
	if not asked_for and not _first_hello_is_due():
		return
	if asked_for:
		ask_box.close()
		_note_leaves()
	_hello_leaves()
	hello = Pointer.new()
	hello.ghost = ghost
	hello.greets = true
	hello.longest_s = HELLO_S
	EditorInterface.get_base_control().add_child(hello)
	var said := hello
	hello.finished.connect(func(_clicked, _cancelled, _gave_up, _by_key): said.queue_free())
	hello.point(func(): return button.get_global_rect() if button.is_visible_in_tree() else null, _hello_text(), button)


func _first_hello_is_due() -> bool:
	if not course_shown and claude_state == "unpicked":
		_offer_pick()                     # every start until he picks: it's the one thing to do first
		return false
	var settings := EditorInterface.get_editor_settings()
	if settings.get_project_metadata("knochengeist", "said_hello", false):
		return false
	if ask_box.visible or walk.is_pointing():
		_hello_not_needed()
		return false
	if (note and is_instance_valid(note)) or not button.is_visible_in_tree():
		get_tree().create_timer(HELLO_WAITS_S).timeout.connect(_say_hello)      # something else is speaking: the hello waits its turn
		return false
	settings.set_project_metadata("knochengeist", "said_hello", true)
	return true


func _hello_text() -> String:
	if Menu.can_answer(course_shown, claude_state):
		return L.t("[b]I'm here.[/b] Press %s to ask me anything about Godot, and I'll show you where to click.") % Menu.ask_keys()
	else:
		return L.t("[b]I'm here[/b], but there's a problem: %s. Click Cartridge to fix it.") % Menu.state(course_shown, claude_state).to_lower().replace(Brain.tool_name().to_lower(), Brain.tool_name()).replace(Brain.shown_name().to_lower(), Brain.shown_name())


func _process(delta: float) -> void:
	if url == "":
		return
	if note and is_instance_valid(note) and note.visible:
		note.position = _under_button(note)      # it grows as its words change: keep it inside the window
	if ask_box.visible:
		_place_card()
	walk.tick(delta)
	errors_in -= delta
	if errors_in <= 0.0:
		errors_in = LOOK_FOR_ERRORS_S
		_look_for_errors()
	ask_stream.poll(delta)
	brain.poll(delta)
	app.poll(delta, _state)


# The app speaks another contract version: app.gd stops knocking for a while.
func _refused() -> void:
	_show_up(false)
	_note(_refused_text(), App.REFUSED_S)


func _refused_text() -> String:
	return L.t("The course page and Knochengeist are different versions. Choose Project > Reload Current Project.")


func _point_came(answer: Dictionary) -> void:
	if places.has(answer["target"]):
		# he pressed Show me on the course page: start (or restart) the walk from that ask
		if walk.paused:
			ask_box.close()             # the earlier walk's question no longer stands
		walk_ask = int(answer["ask"]) if answer.get("ask") != null else 0
		walk_turns = []
		walk.fresh()
		typed_in = {}
		walk.follow(answer["target"], answer["steps"] if answer.get("steps") is Array else [], answer["closing"] if answer.get("closing") is String else "")


# ---------------------------------------------------------------- pointing, and going on (walk.gd)

func _point(id: String, text: String) -> void:
	walk.point(id, text)


func _stop_pointing() -> void:
	walk.stop_pointing()


func _next_reply(reply: Dictionary) -> void:
	walk.next_reply(reply)


# A short line under the helper's button, for a few seconds.
func _note(text: String, seconds: float, working := false) -> void:
	_hello_leaves()
	if note and is_instance_valid(note):
		note.queue_free()
	note = null
	if ask_box.visible:
		if text != "":
			ask_box.aside(text)       # a bubble here would be drawn over the answer
		return
	note = Bubble.new()
	note.mascot = ghost
	if text == "" or working:
		note.muse(text)                # working out the next click, saying first why when it has a reason
	else:
		note.say(text, 250.0)
	EditorInterface.get_base_control().add_child(note)
	note.position = _under_button(note)
	_free_later(note, seconds)


func _walk_ended(reason: String, words: String, seconds: float) -> void:
	var turns := walk_turns
	walk_turns = []
	if turns.is_empty() or not reason in walk.ANSWER_BACK:
		if words != "":
			_note(words, seconds)
		return
	_answer_back.call_deferred(turns, words, seconds, reason != walk.FINISHED)     # after the Esc that stopped the walk: it would close the card too


func _answer_back(turns: Array, words: String, seconds: float, can_show: bool) -> void:
	if ask_box.visible:
		if words != "":
			_note(words, seconds)
		return
	thread = turns
	var newest: Dictionary = turns[-1]
	_state()
	answer_reachable = places.has(answer_target) or _first_step_hidden() or _first_step_shared()
	ask_box.prepare_above(turns.slice(0, -1), str(newest["question"]))
	ask_box.said_aside = ""
	answer_can_show = can_show and answer_reachable
	_show_answer(str(newest["answer"]))
	if str(newest.get("note", "")) != "":
		ask_box.note(newest["note"], true)
	if words != "":
		ask_box.aside(words.replace("[lb]", "["))
	_place_card()


# A walk-through that went off its plan has taken many clicks: the card asks whether it goes on.
func _offer_more(clicks: int) -> void:
	if note and is_instance_valid(note):
		note.queue_free()
	ask_box.keep_going(clicks)
	_place_card()


# Only one of the hello, a note and the card speaks at a time.
func _hello_leaves() -> void:
	if hello and is_instance_valid(hello):
		hello.stop()
		hello.queue_free()
	hello = null


# He asked or is in a walk before the hello could show: it would only tell him what he just did.
func _hello_not_needed() -> void:
	EditorInterface.get_editor_settings().set_project_metadata("knochengeist", "said_hello", true)


func _note_leaves() -> void:
	if note and is_instance_valid(note):
		if note.get_meta("error_offer", false):
			error_offered = false         # he never got to click it: it is offered again
			errors_seen = maxi(0, errors_seen - 1)
		note.queue_free()
	note = null


func _place_card() -> void:
	_hello_leaves()
	_note_leaves()
	ask_box.position = ask_box.place(_under_button(ask_box))


# Frees a card after a while, unless something freed it sooner. The timer keeps the card's id, not the
# card: Godot prints an error when it calls a function that captured a node freed since.
func _free_later(card: Node, seconds: float) -> void:
	var id := card.get_instance_id()
	get_tree().create_timer(seconds).timeout.connect(func():
		if is_instance_id_valid(id):
			instance_from_id(id).queue_free())


# Where a card goes: under the helper's button, kept on screen.
func _under_button(card: Control) -> Vector2:
	var base := EditorInterface.get_base_control()
	var at := button.get_global_rect()
	var scale := EditorInterface.get_editor_scale()
	var x := clampf(at.end.x - card.size.x, 8, base.size.x - card.size.x - 14 * scale)
	var inspector := EditorInterface.get_inspector().get_global_rect()
	var left_of_it := inspector.position.x - card.size.x - 8 * scale
	if inspector.has_area() and x + card.size.x > inspector.position.x and left_of_it >= 8:
		x = left_of_it                # keep the Inspector in view: he may be asking about it
	return Vector2(x, at.end.y + 8 * scale) - base.get_global_rect().position


# _input, not _shortcut_input: that one comes after the box he is typing in, and on Windows and Linux the
# code editor keeps Alt+G for itself, so the shortcut did nothing while his caret was in a script.
func _input(event: InputEvent) -> void:
	if url == "" or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var typing_in := get_viewport().gui_get_focus_owner()
	if typing_in and ask_box.is_ancestor_of(typing_in):
		return                        # in the ghost's own card the keys are his to type
	var shortcuts := EditorInterface.get_editor_settings()
	if shortcuts.has_shortcut(Menu.ASK_SHORTCUT) and shortcuts.get_shortcut(Menu.ASK_SHORTCUT).matches_event(event):
		_open_ask()
		get_viewport().set_input_as_handled()


## Opens the card for a question. False when it asks him to pick an AI tool first instead.
func _open_ask() -> bool:
	if not Menu.can_answer(course_shown, claude_state) and not brain.checking_now():
		_offer_fix()
		return false
	_hello_not_needed()
	walk.done_at_pause()            # a new question at a long walk's pause ends that walk
	walk.ended(walk.REPLACED)
	mark.clear()
	asking_about = ""
	thread.clear()
	_stop_pointing()
	ask_box.open(app_up)
	_place_card()
	return true


# Opens the card with a question about what he right-clicked, ready to send or change.
func _ask_about(kind: String, what: Dictionary) -> void:
	var question := ""
	var note := ""
	var about := ""
	match kind:
		"node":
			question = L.t("What does the %s node (%s) do, and what can I do with it?") % [what["name"], what["type"]]
			about = "They are asking about the node %s (a %s) at %s in the open scene." % [what["name"], what["type"], what["path"]]
		"file":
			question = L.t("What is %s for?") % what["path"]
			about = "They are asking about the file %s." % what["path"]
		"property":
			question = L.t("What does the %s property of %s do?") % [what["property"], what["class"]] if what["class"] != "" else L.t("What does the %s property do?") % what["property"]
			about = "They are asking about the %s property of a %s in the Inspector." % [what["property"], what["class"]]
		"error":
			question = L.t("What does this error mean, and how do I fix it?")
			var where := L.t("line %d of %s") % [what["line"], str(what["file"]).get_file()] if str(what["file"]) != "" else ""
			about = "They ran their game and it stopped with this error:\n%s" % str(what["details"]).strip_edges()
			var code := Errors.lines_around(str(what["file"]), int(what["line"]))
			if code != "":
				about += "\nIn %s, around line %d (the line marked >):\n```gdscript\n%s\n```" % [what["file"], what["line"], code]
			note = L.t("With the error and %s.") % where if where != "" else L.t("With the error.")
		"code":
			var lines: PackedStringArray = str(what["code"]).split("\n")
			var kept := "\n".join(lines.slice(0, CODE_LINES_KEPT))
			question = L.t("Explain this code from %s.") % what["path"] if what["path"] != "" else L.t("Explain this code.")
			about = "They are asking about these lines%s:\n```gdscript\n%s\n```" % [(" of " + what["path"]) if what["path"] != "" else "", kept]
			note = L.t_n("With %d selected line.", "With %d selected lines.", mini(lines.size(), CODE_LINES_KEPT)) % mini(lines.size(), CODE_LINES_KEPT)
	if not _open_ask():
		return
	asking_about = about
	ask_box.ask_about(question, note)


# Errors from a run of his game: the first one of a run gets an offer to explain it, never sent on its own.
func _look_for_errors() -> void:
	var playing := EditorInterface.is_playing_scene()
	if playing and not was_playing:
		error_offered = false          # a new run
	was_playing = playing
	var found: Array = errors.all()
	if found.size() > errors_seen:
		if ask_box.visible and not error_offered:
			return                    # the offer is a note he clicks: it waits for the card to close
		last_error = found[-1]
		_show_up(course_shown)
		if not error_offered and Menu.can_answer(course_shown, claude_state):
			error_offered = true
			Brain.log_line("Offered to explain an error.")
			_note(L.t("Your game hit an error. Click me to have it explained."), OFFER_S)
			note.set_meta("error_offer", true)
			note.mouse_filter = Control.MOUSE_FILTER_STOP
			note.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			note.gui_input.connect(func(event: InputEvent):
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					_explain_error())
	errors_seen = found.size()


func _explain_error() -> void:
	if last_error.is_empty():
		return
	if note and is_instance_valid(note):
		note.queue_free()
	note = null
	_ask_about("error", last_error)


# The class reference passages the question needs, as a block for the prompt: empty when it names
# nothing in Godot, or when the index isn't ready.
func _from_the_docs(text: String) -> String:
	if docs == null:
		return ""
	var found: Array = docs.passages_for(text)
	if found.is_empty():
		return ""
	var lines := PackedStringArray(["", "From the class reference of their Godot %s (trust these over memory when they disagree):" % _godot_version()])
	for passage in found:
		lines.append("- [%s] %s" % [passage["id"], passage["text"]])
	return "\n".join(lines) + "\n"


# The manual's pages that answer the question, as a block for the prompt, with their links: empty
# when none matches, or when the manual isn't there.
func _from_the_manual(text: String) -> String:
	if manual == null:
		return ""
	var found: Array = manual.search(text)
	if found.is_empty():
		return ""
	var lines := PackedStringArray(["", "From the Godot manual for their Godot %s (trust these over memory when they disagree; link a page when it helps):" % manual.minor])
	for page in found:
		lines.append("- %s (%s): %s" % [page.get("title", ""), page.get("url", ""), str(page.get("text", "")).replace("\n", " ").left(900)])
	return "\n".join(lines) + "\n"


func _godot_version() -> String:
	return (docs.version if docs and docs.version != "" else Docs.running_version()).rsplit(".", true, 1)[0]


func _ask(said: String) -> void:
	mark.clear()
	name_retried = false
	unchecked = PackedStringArray()
	ask_box.prepare_above(thread, said)
	ask_box.thinking()
	ask_words = ""
	ask_reply = null
	answer_said = said
	asked_about = asking_about
	var earlier := _earlier()
	if not app_up:
		brain_for = "ask"
		tags = Tags.new()
		var about := ("\n" + asking_about + "\n") if asking_about != "" else ""
		about += _from_the_docs(said + "\n" + asking_about) + _from_the_manual(said)
		asking_about = ""
		hints_asked = Hints.on()
		hint_showing = false
		ask_sent = [_prompt("godot") + (" " + _prompt(Hints.WORDS) if hints_asked else ""), _screen(_state(), "plan") + about + earlier + "\nTheir question: " + (said.strip_edges() if said.strip_edges() != "" else "They are stuck, and did not say on what.")]
		_run_claude(ask_sent[0], ask_sent[1])
		return
	var from_docs := _from_the_docs(said + "\n" + asking_about)
	if asking_about != "":
		said = said + "\n\n" + asking_about.left(COURSE_CODE_CHARS)
		asking_about = ""
	if earlier != "":
		said = earlier.strip_edges() + "\n\nTheir question: " + said
	said += from_docs + _from_the_manual(said)
	hints_asked = Hints.on()
	hint_showing = false
	if not ask_stream.post(host, port, "/api/godot/ask", app.headers(true), JSON.stringify({"project": project, "said": said, "stream": true, "hints": hints_asked})):
		ask_box.failed(L.t("That didn't work. Try again."))


# One line of the answer: { hint } is its first hint, { say } is the next words, anything else is its
# last line.
func _answer_line(text: String) -> void:
	var message = Json.read(text)
	if not (message is Dictionary):
		return
	if message.get("hint") is String:
		hint_showing = true
		ask_box.hinting(message["hint"])
		_place_card()
		return
	if not (message.get("say") is String):
		ask_reply = message
		return
	if hint_showing:
		return
	ask_words += message["say"]
	ask_box.saying(ask_words)
	_place_card()


func _answer_came(ok: bool, code: int) -> void:
	var reply = ask_reply
	if not ok or not (reply is Dictionary):
		ask_box.failed(L.t("That didn't work. Is the course page still running?"))
		return
	if code == HTTPClient.RESPONSE_UPGRADE_REQUIRED:
		app.refuse()
	if code != 200 or reply.has("code"):
		var problem: String = str(reply.get("code", ""))
		var fixable := problem in ["signed_out", "missing"]
		ask_box.failed(Brain.problem_text(problem) if fixable else str(reply.get("message", L.t("That didn't work. Try again."))), Menu.fix_label(problem) if fixable else "", problem)
		return
	_answered(reply)


func _answered(reply: Dictionary) -> void:
	answer_ask = int(reply.get("ask", 0))
	answer_plan = reply["steps"] if reply.get("steps") is Array else []
	answer_closing = str(reply.get("closing", ""))
	answer_text = str(reply.get("answer", ""))
	_state()
	answer_target = _find(str(answer_plan[0].get("id", ""))) if answer_plan.size() > 0 else ""
	var steps := PackedStringArray(answer_plan.map(func(step): return str(step.get("say", "")) if step is Dictionary else ""))
	answer_record = answers.added(answer_said, answer_text.strip_edges(), steps, brain.answered_by if not app_up else FROM_THE_PAGE, _version(), Brain.answered_from() if not app_up else FROM_THE_PAGE)
	var hints = reply.get("hints")
	answer_seen = Hints.new(PackedStringArray(hints if hints is Array or hints is PackedStringArray else []), answer_text.strip_edges())
	if app_up and hints_asked and answer_seen.hints.is_empty():
		Brain.log_line(Hints.NONE_CAME)
	if not answer_seen.full():
		answers.hinted(answer_record, answer_seen.hints, answer_seen.level)
	if not answer_plan.is_empty():
		answers.planned(answer_record, PackedStringArray(answer_plan.map(func(step): return str(step.get("id", "")) if step is Dictionary else "")))
	thread.append({"question": answer_said, "answer": answer_seen.seen()})
	answer_rated = false
	_show_up(course_shown)
	answer_reachable = places.has(answer_target) or _first_step_hidden() or _first_step_shared()
	answer_can_show = answer_reachable
	_show_answer(answer_text)
	if not unchecked.is_empty():
		thread[-1]["note"] = L.t("I couldn't find %s in your Godot %s, so check that name.") % [", ".join(unchecked), _godot_version()]
		ask_box.note(thread[-1]["note"], true)
	_place_card()


func _stopped() -> void:
	brain_for = ""
	ask_words = ""
	ask_reply = null
	asking_about = asked_about        # asking again sends what it was about too
	answers.stopped(answer_said, Brain.model() if not app_up else FROM_THE_PAGE, _version())


func _brain_piece(piece: String) -> void:
	if brain_for != "ask":
		return
	var words: String = tags.push(piece)
	if tags.has_clicks:
		ask_box.preparing()
	ask_words += words
	if not tags.hints.is_empty():
		if not hint_showing:
			hint_showing = true
			ask_box.hinting(tags.hints[0])
			_place_card()
		return
	if words == "":
		return
	ask_box.saying(ask_words)
	_place_card()


func _brain_done(whole: String, problem: String) -> void:
	var asked_for := brain_for
	brain_for = ""
	if asked_for == "check":
		_sign_in_checked(problem)
		return
	if asked_for == "pick":
		var number := RegEx.create_from_string("\\d+").search(whole.strip_edges())
		walk.picked(int(number.get_string()) if problem == "" and number else 0)
		return
	if asked_for == "next":
		if walk_ask != ALONE:
			return
		if problem != "":
			walk.ended(walk.PROBLEM, brain.problem_message(problem), 8.0)
			return
		var said: String = tags.push(whole) + tags.end()
		var plan: Dictionary = Tags.plan_of(whole)              # every click left, when it planned them
		var steps: Array = plan["steps"]
		var target: String = tags.point if tags.point != "" else (_find(str(steps[0].get("id", ""))) if steps.size() > 0 else "")
		_next_reply({"say": said.strip_edges(), "target": target if target != "" else null, "steps": steps, "closing": plan["closing"]})
		return
	if asked_for != "ask":
		return
	if problem == "unpicked":
		_offer_pick()
		return
	if problem != "":
		ask_box.failed(brain.problem_message(problem), Menu.fix_label(problem), problem)
		return
	_show_up(course_shown)               # the ring and tooltip follow this run's limit
	var heads_up: String = brain.warning()
	if heads_up != "":
		_note(heads_up, 10.0)
	ask_words += tags.end()
	var plan: Dictionary = Tags.plan_of(whole)
	var steps: Array = plan["steps"]
	if steps.is_empty() and tags.point != "":
		steps = [{"id": tags.point, "say": ""}]
	if _names_wrong(ask_words + "\n" + "\n".join(tags.hints) + "\n" + "\n".join(steps.map(func(step): return str(step.get("say", ""))))):
		return
	if hints_asked and tags.hints.is_empty():
		Brain.log_line(Hints.NONE_CAME)
	_answered({"ask": ALONE, "answer": ask_words.strip_edges(), "steps": steps, "closing": plan["closing"], "hints": tags.hints})


# The name check: Godot names in the answer that his Godot doesn't have. The first time, asks again
# with the real reference and returns true; after that, the card shows the answer with a note.
func _names_wrong(said: String) -> bool:
	if docs == null or docs.state != "ready":
		return false
	var wrong := Names.missing(said, answer_said, docs.knows)
	if name_retried:
		Brain.log_line("Name check: %s isn't in Godot %s; asked again: %s." % [", ".join(name_wrong), _godot_version(), "still there" if not wrong.is_empty() else "fixed"])
		unchecked = wrong
		return false
	if wrong.is_empty():
		return false
	name_retried = true
	name_wrong = wrong
	var lines := PackedStringArray(["", "", "Your last answer named these, but they aren't in their Godot %s: %s. Don't use them. From the class reference of their Godot, the closest real ones:" % [_godot_version(), ", ".join(wrong)]])
	for passage in docs.search(answer_said + " " + " ".join(wrong), 5):
		lines.append("- [%s] %s" % [passage["id"], passage["text"]])
	lines.append("Answer their question again, with names from their Godot.")
	ask_words = ""
	tags = Tags.new()
	hint_showing = false
	brain_for = "ask"
	ask_box.working_out = false
	ask_box.saying(L.t("Checking a name against your Godot…"))
	_run_claude(ask_sent[0], ask_sent[1] + "\n".join(lines))
	return true


func _prompt(name: String) -> String:
	return FileAccess.get_file_as_string((get_script() as Script).resource_path.get_base_dir().path_join("prompts/%s.txt" % name)).strip_edges()


# What Godot shows, then what to do with it (`then` names a prompt): the course app builds the same.
func _screen(state: Dictionary, then: String) -> String:
	var lines: Array = (state.get("targets", []) as Array).map(func(t): return "- %s: %s" % [t["id"], t["label"]])
	var scene := str(state.get("scene", ""))
	var selected := str(state.get("selected", ""))
	var shown := _fill(_prompt("screen"), {"scene": scene if scene != "" else "none", "selected": selected if selected != "" else "none", "targets": "\n".join(lines)})
	var greyed: Array = state.get("greyed", [])
	if not greyed.is_empty():
		shown += "\n" + _fill(_prompt("greyed"), {"greyed": ", ".join(greyed)})
	var message := str(state.get("message", ""))
	if message != "":
		shown += "\n" + _fill(_prompt("message"), {"message": message})
	return "\n%s\n%s\n" % [shown, _prompt(then)]


# Fills a prompt's {name} places in one pass, so a value can't fill a later place.
func _fill(template: String, values: Dictionary) -> String:
	var out := ""
	var from := 0
	for m in RegEx.create_from_string("\\{(\\w+)\\}").search_all(template):
		out += template.substr(from, m.get_start() - from) + str(values.get(m.get_string(1), m.get_string()))
		from = m.get_end()
	return out + template.substr(from)


# Words first, then where: he asked to be shown what the answer named.
func _show_me() -> void:
	if not answer_reachable:
		return
	var turns := thread.duplicate(true)
	ask_box.close()
	walk_turns = turns
	walk_ask = answer_ask
	walk_said = answer_said
	walk_answer = answer_text
	walk.fresh()
	typed_in = {}
	if places.has(answer_target):
		walk.follow(answer_target, answer_plan, answer_closing)
	else:
		walk.begin(answer_plan, answer_closing)
	if answer_ask != ALONE:
		app.tell_shown(answer_ask)


# The plan's first click names a thing two things on screen share: the pick-one question says which.
func _first_step_shared() -> bool:
	return answer_plan.size() > 0 and walk._same_named(str(answer_plan[0].get("id", "")), "").size() > 1


# The plan's first click is somewhere he can be led to: a menu, another tab, a folded section.
func _first_step_hidden() -> bool:
	return answer_plan.size() > 0 and not Hidden.way_in(str(answer_plan[0].get("id", ""))).is_empty()


# A planned click on today's screen: the thing with that id, give or take capitals and a full stop
# (the plan predicts names for things that weren't on screen when it was made). "" when it isn't
# here. Nothing looser than that: "Create" is not "Add/Create a New Node" nor "Create a new resource",
# and an entry in a dialog's list is not the node of the same name in the Scene dock. When the plan
# and the screen disagree, the helper asks what's next instead of guessing.
func _find(id: String) -> String:
	if places.has(id):
		return id
	var want := id.to_lower().trim_suffix(".").strip_edges()
	for other in places:
		if str(other).to_lower().trim_suffix(".").strip_edges() == want:
			return other
	# A box or an item planned before its dialog opened has a guessed name ("Search Nodes" for
	# "Search"): take the one on screen of the same kind whose name holds the other, if only one does.
	if not _changes_what_is_made(id) or Hidden.names_code_line(id):
		return ""
	var kind := want.get_slice(":", 0) + ":"
	var name := want.trim_prefix(kind)
	var near: Array = []
	for other in places:
		var theirs := str(other).to_lower().trim_suffix(".").strip_edges()
		if theirs.begins_with(kind) and name != "" and (theirs.trim_prefix(kind).contains(name) or name.contains(theirs.trim_prefix(kind))):
			near.append(other)
	return near[0] if near.size() == 1 else ""


func _changes_what_is_made(id: String) -> bool:
	return id.begins_with("field:") or id.begins_with("item:")


# What the ghost says beside the thing: the action, and the thing's own name.
func _say(id: String) -> String:
	var kind := id.get_slice(":", 0)
	var name := id.substr(kind.length() + 1).trim_suffix(".")
	match kind:
		"button": return "[b]%s[/b] " % L.t("Click here:") + name
		"row": return "[b]%s[/b] " % L.t("This node:") + name
		"prop": return "[b]%s[/b] " % L.t("This property:") + name
		"item": return "[b]%s[/b] " % L.t("This one:") + name
		"field": return "[b]%s[/b] " % L.t("Type here:") + name
		"menu": return "[b]%s[/b] " % L.t("Open:") + name
		"tab": return "[b]%s[/b] " % L.t("This tab:") + name
		"section": return "[b]%s[/b] " % L.t("This section:") + name
	return name


# ---------------------------------------------------------------- what's on screen (screen.gd)

func _front() -> Window:
	return Screen.front_window()


func _state() -> Dictionary:
	return screen.read(project, button, ask_box)
