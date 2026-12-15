@tool
extends AcceptDialog

const L := preload("l10n.gd")

const Brain := preload("brain.gd")
const Updates := preload("updates.gd")
const Hints := preload("hints.gd")
const Menu := preload("menu.gd")
const Sources := preload("sources.gd")
const Keys := preload("keys.gd")
const System := preload("system.gd")
const WIDTH := 440.0
const GAP := 6
const TALLEST_SHARE := 0.7         # of the editor's height: past that the settings scroll, so Save stays in view
const QUIET := Color(1, 1, 1, 0.7)
const CANDLE := Color("e3b44a")
const UNCHECKED_SIGN_IN := "%s is installed. Your first question checks that you're signed in."
const CHECK_SIGN_IN := "Check sign-in now"
const CHECK_COSTS := "This uses one %s request."
const CHECKING_SIGN_IN := "Checking your sign-in…"
const SOURCE_READY := "%s is installed. Questions go to %s."
const SOURCE_LACKS := {"no_key": "Add your %s key to finish", "no_address": "Add the address to finish"}
const SAVED_LACKING := {"no_key": "No %s key saved. Questions won't be answered until you add it.", "no_address": "No address saved. Questions won't be answered until you add it."}
const SOURCE_NEEDS_NO_SIGN_IN := ["ready", "signed_out"]     # Claude Code's own sign-in doesn't matter for another source
const STATUS_WORDS := {"ready": "Signed in to %s", "signed_out": "Not signed in to %s", "checking": "Checking %s…"}
const EFFORT_NAMES := {
	"low": "Low (answers soonest)",
	"medium": "Medium",
	"high": "High (thinks longest, answers slowest)",
}
# The one AI list, in groups: each item is a tool and, for Claude Code, where it answers from.
const GROUPS := [
	["Your plan", [["claude", "claude"], ["codex", ""], ["copilot", ""]]],
	["Online, with a key", [["claude", "openrouter"], ["claude", "deepseek"]]],
	["On this computer", [["claude", "ollama"], ["claude", "lmstudio"]]],
	["Somewhere else", [["claude", "custom"]]],
]
const TOOL := 0                    # in a GROUPS pair and a choices entry: the tool's id or script
const SOURCE := 1                  # and where Claude Code answers from ("" for the other tools)
const ANOTHER_MODEL := "Another model…"
const FETCH_TIMEOUT_S := 10.0
const AI_HINT := "Pick who answers: your plan, an online service, or a model on this computer."
const EFFORT_SAYS := "Lower effort answers sooner. Higher effort thinks longer first."
const MODEL_NAMES := {
	"sonnet": "Sonnet (good answers, little limit used)",
	"fable": "Fable (best answers, most limit used)",
	"opus": "Opus (strong answers, much limit used)",
	"haiku": "Haiku (basic answers, least limit used)",
}

var chosen_path := ""              # empty: found automatically
var where: Label
var how: Label
var automatic: Button
var model_list: OptionButton
var tool_list: OptionButton
var picked: GDScript               # the tool chosen in the list, saved or not
var source_answers := ""           # a model on this computer: "" while its app is asked for its models, then "yes" or "no"
var sign_in_check := ""            # a tool that can't check its sign-in for free: "", "running" or "ok"
var brain_ref                      # the brain, for whether the tool in use is ready
var tool_state := ""               # the tool in use's check: ready, signed_out, checking…
var preview: RefCounted            # a check of a picked tool that isn't the one in use
var preview_state := ""
var status_box: VBoxContainer      # whether the picked tool is ready, under the list
var model_hint: Label              # for a tool that picks its own model
var effort_list: OptionButton
var source_box: VBoxContainer      # what another source needs: its address, key and notes
var choices: Array = []            # per item of the AI list: [tool, source], or [] for a group heading
var picked_source := ""            # chosen in the list, saved or not
var model_choices: Array = []      # per item of the Model list for another source: its id, or "" for Another model…
var model_shown: Dictionary = {}   # a model's id -> the name its source gives it, for the ones that have one
var model_note: Label
var route_note: Label
var model_fetch: HTTPRequest
var address_box: LineEdit
var key_label: Label
var key_link: LinkButton
var key_row: HBoxContainer
var key_box: LineEdit              # takes a new key; never shows the saved one
var key_note: Label
var remove_key: Button
var memory_note: Label
var model_box: LineEdit
var effort_hint: Label             # what Effort does, or that the tool decides it
var where_heading: Label
var choosing := false             # nothing picked yet: the list says Pick one…, and the rest waits for his choice
var waiting: Dictionary = {}       # what the rest of the AI part showed, kept while he picks
var less_motion: CheckBox
var hints_first: CheckBox
var check_updates: CheckBox
var pick: EditorFileDialog
var scroll: ScrollContainer
var cancel_button: Button
var content: VBoxContainer
var s := 1.0
signal sign_in(tool: GDScript)
signal install(tool: GDScript)
signal check_sign_in
signal saved_lacking(why: String)     # saved while its source still lacks a key or an address


func _init(brain = null, claude_state := "", docs = null) -> void:
	title = L.t("Knochengeist settings")
	ok_button_text = L.t("Save")
	cancel_button = add_cancel_button(L.t("Cancel"))
	s = EditorInterface.get_editor_scale()
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(WIDTH, 0) * s
	box.add_theme_constant_override("separation", int(GAP * s))
	brain_ref = brain
	tool_state = claude_state
	picked = Brain.adapter()
	box.add_child(_heading(L.t("AI tool")))
	tool_list = OptionButton.new()
	picked_source = Sources.current()
	choosing = not Brain.picked()
	if choosing:
		tool_list.add_item(L.t("Pick one…"))
		choices.append([])
	for group in GROUPS:
		var heading: String = group[0]
		tool_list.add_separator(L.t(heading))
		choices.append([])
		for item in group[1]:
			var tool: GDScript = Brain.TOOLS[item[TOOL]]
			var source: String = item[SOURCE]
			tool_list.add_item(L.t(tool.LABEL) if source in ["", Sources.CLAUDE] else Sources.label(source))
			choices.append([tool, source])
	tool_list.select(_choice_of(picked, picked_source))
	tool_list.item_selected.connect(func(i: int):         # a heading can't be picked
		if choices[i].is_empty():
			return
		if choosing:
			_picked_at_last()
		if choices[i][SOURCE] != "":
			picked_source = choices[i][SOURCE]
		_pick(choices[i][TOOL]))
	tool_list.accessibility_name = L.t("AI tool")
	box.add_child(tool_list)
	box.add_child(_quiet(L.t(AI_HINT)))
	_source_section(box)
	status_box = VBoxContainer.new()
	status_box.add_theme_constant_override("separation", int(GAP * s))
	box.add_child(status_box)
	if brain:
		brain.checked.connect(func(state: String, _path: String):
			tool_state = state
			if is_instance_valid(status_box):
				_show_status())
	# Model and Effort side by side: two short choices, one row
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", int(GAP * 2 * s))
	model_list = OptionButton.new()
	model_hint = _quiet("")
	effort_list = OptionButton.new()
	effort_hint = _quiet("")
	for list in [tool_list, model_list, effort_list]:
		list.fit_to_longest_item = false
		list.clip_text = true
		list.mouse_entered.connect(func(): list.tooltip_text = list.text)
	model_list.accessibility_name = L.t("Model")
	model_list.item_selected.connect(func(_i: int): _show_model_box())
	effort_list.accessibility_name = L.t("Effort")
	for column in [[L.t("Model"), model_list, model_hint], [L.t("Effort"), effort_list, effort_hint]]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", int(GAP * s))
		var heading := _heading(column[0])
		heading.custom_minimum_size.x = 0
		col.add_child(heading)
		col.add_child(column[1])
		if column[1] == model_list:
			model_box = LineEdit.new()
			model_box.accessibility_name = L.t("Model")
			col.add_child(model_box)
			model_note = _quiet("")
			model_note.custom_minimum_size.x = (WIDTH / 2.0 - GAP) * s
			col.add_child(model_note)
		(column[2] as Label).custom_minimum_size.x = (WIDTH / 2.0 - GAP) * s     # half the window: still a width, so it wraps
		col.add_child(column[2])
		pair.add_child(col)
	box.add_child(pair)
	if docs and docs.state != "off":
		_docs_section(box, docs)
	where_heading = _heading("")
	box.add_child(where_heading)
	var row := HBoxContainer.new()             # the path, then its two buttons, on one line
	where = Label.new()
	where.name = "ToolPath"
	where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	where.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	where.mouse_filter = Control.MOUSE_FILTER_PASS       # its tooltip has the whole path
	where.resized.connect(_show_path)
	row.add_child(where)
	var change := Button.new()
	change.text = L.t("Choose file…")
	change.pressed.connect(_browse)
	row.add_child(change)
	automatic = Button.new()
	automatic.text = L.t("Find automatically")
	automatic.pressed.connect(func():
		chosen_path = ""
		_show_found())
	row.add_child(automatic)
	box.add_child(row)
	how = _quiet("")
	box.add_child(how)
	for part in [status_box, pair, where_heading, row, how]:
		waiting[part] = true
	less_motion = CheckBox.new()
	less_motion.text = L.t("Reduce motion")
	less_motion.button_pressed = Brain.less_motion()
	less_motion.tooltip_text = L.t("Cartridge jumps to where it points instead of flying. It stays still while it thinks.")
	check_updates = CheckBox.new()
	check_updates.text = L.t("Check for updates")
	check_updates.button_pressed = Updates.on()
	check_updates.tooltip_text = L.t("Once a day, Knochengeist checks GitHub for a new version. If there is one, it shows in Cartridge's menu. Nothing installs unless you choose it.")
	hints_first = CheckBox.new()
	hints_first.text = L.t("Hints first")
	hints_first.button_pressed = Hints.on()
	hints_first.tooltip_text = L.t("Cartridge gives a hint before the full answer, so you can work it out yourself. \"Tell me\" always gives the full answer.")
	var options := HBoxContainer.new()          # two self-explaining switches, one line; the details are in their tooltips
	options.add_theme_constant_override("separation", int(GAP * 3 * s))
	options.add_child(less_motion)
	options.add_child(check_updates)
	options.add_child(hints_first)
	box.add_child(_heading(L.t("Options")))
	box.add_child(options)
	content = box
	content.minimum_size_changed.connect(func(): call_deferred("_fit"))
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	add_child(scroll)
	for b in [change, automatic, less_motion, check_updates, hints_first, remove_key, get_ok_button(), cancel_button]:
		_named(b)
	confirmed.connect(_save)
	if choosing:
		_wait_for_pick()
	else:
		_pick(picked)


## Nothing is picked yet: only the AI list shows, at Pick one…, and Save waits for his choice.
func _wait_for_pick() -> void:
	tool_list.select(0)
	for part in waiting:
		waiting[part] = part.visible
		part.visible = false
	source_box.visible = false
	get_ok_button().disabled = true


func _picked_at_last() -> void:
	choosing = false
	for part in waiting:
		part.visible = waiting[part]
	get_ok_button().disabled = false


# Who answers: the AI, its plan and sign-in, and how much of its limit is used.
# Everything below the list follows the picked tool at once: its readiness, model and location.
func _pick(tool: GDScript) -> void:
	picked = tool
	_stop_preview()
	if picked != Brain.adapter() or not Brain.picked():             # checked at once: whether it's there and signed in shouldn't wait for Save
		preview = Brain.new()
		preview.checking_tool = picked
		preview_state = "checking"
		preview.checked.connect(func(state: String, _path: String):
			preview_state = state
			if is_instance_valid(status_box):
				_show_status())
		preview.check()
	chosen_path = Brain.saved_setting(picked.PATH_SETTING)
	where_heading.text = L.t("%s location") % picked.NAME
	_show_source()
	_show_status()
	_show_model()
	_show_found()
	call_deferred("_fit")


func _show_status() -> void:
	for old in status_box.get_children():
		old.queue_free()
	var tool_name: String = picked.NAME
	if brain_ref == null:
		return
	var in_use := picked == Brain.adapter() and Brain.picked()      # nothing saved yet: what's picked is only a preview
	var source = brain_ref if in_use else preview
	var state := tool_state if in_use else preview_state
	var lines: PackedStringArray = source.plan_lines()
	var text: String = L.t(STATUS_WORDS.get(state, ""))
	if state == "ready" and not picked.CHECKS_SIGN_IN:
		text = L.t(UNCHECKED_SIGN_IN)
	text = text % tool_name if text != "" else Menu.state(false, state, tool_name)
	if _other_source() and state in SOURCE_NEEDS_NO_SIGN_IN:
		var gap := _source_gap()
		var app_asked := gap == "" and Sources.is_local(picked_source) and Sources.models_url(picked_source) != ""
		state = "ready" if gap == "" else gap
		text = L.t(SOURCE_READY) % [tool_name, Sources.name(picked_source)] if gap == "" else _lacking(SOURCE_LACKS, gap)
		if app_asked and source_answers == "":
			state = "checking"
			text = L.t(STATUS_WORDS["checking"]) % Sources.name(picked_source)
		elif app_asked and source_answers == "no":
			state = "not_running"
			text = L.t(Sources.NOT_ANSWERING) % Sources.name(picked_source)
		lines = PackedStringArray()
	var can_check_sign_in: bool = in_use and state == "ready" and not picked.CHECKS_SIGN_IN and not _other_source()
	if can_check_sign_in and sign_in_check == "ok":
		text = L.t(STATUS_WORDS["ready"]) % tool_name
	elif can_check_sign_in and sign_in_check == "running":
		state = "checking"
		text = L.t(CHECKING_SIGN_IN)
	var row := HBoxContainer.new()
	if state != "checking":
		var icon := TextureRect.new()          # made only when shown: a node never added to the tree is never freed
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.texture = EditorInterface.get_editor_theme().get_icon("StatusSuccess" if state == "ready" else "StatusWarning", "EditorIcons")
		row.add_child(icon)
	var status := Label.new()
	status.text = text
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(status)
	if state == "missing":
		var install_button := Button.new()
		install_button.text = L.t("Install…")
		_named(install_button)
		install_button.pressed.connect(func(): install.emit(picked))
		row.add_child(install_button)
	if state == "signed_out":
		var button := Button.new()
		button.text = L.t("Sign in…")
		_named(button)
		button.pressed.connect(func(): sign_in.emit(picked))
		row.add_child(button)
	if state == "not_running":
		var again := Button.new()
		again.text = L.t("Try again")
		_named(again)
		again.pressed.connect(func(): _ask_for_models(Sources.models_url(picked_source)))
		row.add_child(again)
	if can_check_sign_in and sign_in_check == "":
		var check := Button.new()
		check.text = L.t(CHECK_SIGN_IN)
		_named(check)
		check.pressed.connect(_check_sign_in)
		row.add_child(check)
	if state == "ready" and not lines.is_empty():
		status_box.add_child(_label(lines[0]))      # the plan it runs on
	status_box.add_child(row)
	if can_check_sign_in and sign_in_check == "":
		status_box.add_child(_quiet(L.t(CHECK_COSTS) % tool_name))
	if state != "ready":
		return
	var usage: String = "" if _other_source() else source.usage_line()
	if usage != "":
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.value = float(source.limit.get("used", 0.0))
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 6) * s
		var fill := StyleBoxFlat.new()
		fill.bg_color = CANDLE
		fill.set_corner_radius_all(int(3 * s))
		bar.add_theme_stylebox_override("fill", fill)
		status_box.add_child(bar)
	for line in lines.slice(1):
		status_box.add_child(_quiet(line))
	call_deferred("_fit")

func _show_model() -> void:
	model_list.clear()
	model_note.visible = false
	if model_fetch:
		model_fetch.cancel_request()
	if _other_source():
		_show_source_models()
	else:
		var models: Array = picked.MODELS
		model_box.visible = false
		model_list.visible = not models.is_empty()
		model_hint.visible = models.is_empty()
		model_hint.text = L.t(picked.MODEL_HINT) if models.is_empty() else ""
		for id in models:
			model_list.add_item(L.t(MODEL_NAMES.get(id, id.capitalize())))     # each says what it's for, in the list itself
		if not models.is_empty():
			model_list.select(maxi(0, models.find(picked.model_from(Brain.saved_setting(picked.MODEL_SETTING)))))
	effort_list.clear()
	effort_list.visible = not picked.EFFORTS.is_empty()
	effort_hint.text = L.t(picked.EFFORT_HINT if picked.EFFORTS.is_empty() else EFFORT_SAYS)
	effort_hint.visible = effort_hint.text != ""
	for level in picked.EFFORTS:
		effort_list.add_item(L.t(EFFORT_NAMES.get(level, level.capitalize())))
	if not picked.EFFORTS.is_empty():
		effort_list.select(maxi(0, picked.EFFORTS.find(Brain.saved_setting(picked.EFFORT_SETTING))))
	call_deferred("_fit")

# Another source's models: the ones it offers without asking and the saved one, then Another model…; then
# what its list answers.
func _show_source_models() -> void:
	model_hint.visible = false
	model_list.visible = true
	model_choices = [""]
	model_shown = {}
	var saved := Sources.model(picked_source)
	_add_models(Sources.known_models(picked_source) + [saved], saved)
	model_box.text = saved
	model_box.placeholder_text = Sources.default_model(picked_source)
	_show_model_box()
	_ask_for_models(Sources.models_url(picked_source))


func _ask_for_models(url: String) -> void:
	if url == "":
		return
	if not is_inside_tree():               # Settings fills itself before it is shown, and a request can only start in the tree
		ready.connect(_ask_for_models.bind(url), CONNECT_ONE_SHOT)
		return
	if model_fetch == null:
		model_fetch = HTTPRequest.new()
		model_fetch.timeout = FETCH_TIMEOUT_S
		add_child(model_fetch)
		model_fetch.request_completed.connect(_models_came)
	model_note.text = L.t(Sources.LOOKING)
	model_note.visible = true
	source_answers = ""
	_show_status()
	if model_fetch.request(url) != OK:
		_models_came(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _models_came(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not _other_source():
		return
	model_note.visible = false
	var answered := result == HTTPRequest.RESULT_SUCCESS and code == HTTPClient.RESPONSE_OK
	source_answers = "yes" if answered else "no"
	_show_status()
	if not answered:
		return
	var kept_model: String = model_choices[model_list.selected] if model_list.selected >= 0 else ""
	model_shown = Sources.read_model_names(picked_source, body.get_string_from_utf8())
	_add_models(Sources.read_models(picked_source, body.get_string_from_utf8()), kept_model)
	call_deferred("_fit")


# Adds these models once each, before Another model… ("" in model_choices), and keeps this one picked.
func _add_models(model_names: Array, kept: String) -> void:
	for model_name in model_names:
		if not model_name in model_choices:
			model_choices.insert(model_choices.size() - 1, model_name)
	model_list.clear()
	for model_choice in model_choices:
		model_list.add_item(model_shown.get(model_choice, model_choice) if model_choice != "" else L.t(ANOTHER_MODEL))
	model_list.select(model_choices.find(kept))


func _show_model_box() -> void:
	model_box.visible = _other_source() and model_list.selected >= 0 and model_choices[model_list.selected] == ""


func _typed_model() -> String:
	if model_list.selected >= 0 and model_choices[model_list.selected] != "":
		return model_choices[model_list.selected]
	return model_box.text.strip_edges()


# The AI list's item for this tool and source; the first tool when nothing matches (never a heading).
func _choice_of(tool: GDScript, source: String) -> int:
	for i in choices.size():
		if not choices[i].is_empty() and choices[i][TOOL] == tool and (tool != Brain.Claude or choices[i][SOURCE] == source):
			return i
	for i in choices.size():
		if not choices[i].is_empty():
			return i
	return 0


func _source_section(box: VBoxContainer) -> void:
	source_box = VBoxContainer.new()
	source_box.add_theme_constant_override("separation", int(GAP * s))
	route_note = _quiet("")
	source_box.add_child(route_note)
	address_box = LineEdit.new()
	address_box.placeholder_text = L.t("Its address, like http://localhost:4000")
	address_box.accessibility_name = L.t("Address")
	address_box.text = Brain.saved_setting(Sources.ADDRESS_SETTING)
	source_box.add_child(address_box)
	key_label = _label("")
	source_box.add_child(key_label)
	key_row = HBoxContainer.new()
	key_box = LineEdit.new()
	key_box.secret = true
	key_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_row.add_child(key_box)
	remove_key = Button.new()
	remove_key.text = L.t("Remove key")
	remove_key.pressed.connect(func():
		Keys.remove(Sources.key_name(picked_source))
		_show_source()
		_show_status()
		if brain_ref:
			brain_ref.check())          # the key is gone at once, Save or not: the ghost must stop looking ready
	key_box.text_changed.connect(func(_typed: String): _show_status())
	address_box.text_changed.connect(func(_typed: String): _show_status())
	key_row.add_child(remove_key)
	source_box.add_child(key_row)
	key_link = LinkButton.new()
	key_link.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	key_link.pressed.connect(func(): System.open(Sources.key_page(picked_source)))
	source_box.add_child(key_link)
	key_note = _quiet("")
	source_box.add_child(key_note)
	memory_note = _quiet(L.t(Sources.LOCAL_MEMORY))
	source_box.add_child(memory_note)
	box.add_child(source_box)


func _other_source() -> bool:
	return picked == Brain.Claude and not Sources.is_claude(picked_source)


## What the source picked here still lacks, counting what he has typed but not saved yet.
func _source_gap() -> String:
	if not _other_source():
		return ""
	if Sources.typed_address(picked_source) and address_box.text.strip_edges() == "":
		return "no_address"
	if not Sources.needs_key(picked_source) or key_box.text.strip_edges() != "":
		return ""
	return "no_key" if Keys.read(Sources.key_name(picked_source)) == "" else ""


func _lacking(words: Dictionary, gap: String) -> String:
	var line: String = L.t(words[gap])
	return line % Sources.name(picked_source) if line.contains("%s") else line


func _show_source() -> void:
	var other := _other_source()
	source_box.visible = other
	address_box.visible = other and Sources.typed_address(picked_source)
	key_row.visible = other and Sources.takes_key(picked_source)
	key_note.visible = key_row.visible
	key_label.visible = key_row.visible
	key_link.visible = key_row.visible and Sources.key_page(picked_source) != ""
	if other:
		var no_address := Sources.typed_address(picked_source) and Sources.address(picked_source) == ""
		route_note.text = L.t(Brain.Claude.THROUGH_CLAUDE_CODE_ALONE) if no_address else L.t(Brain.Claude.THROUGH_CLAUDE_CODE) % Sources.name(picked_source)
	memory_note.visible = other and Sources.is_local(picked_source)
	if key_row.visible:
		var named := Sources.name(picked_source)
		key_box.placeholder_text = L.t("Paste your %s key") % named if Sources.needs_key(picked_source) else L.t("Its key, if it needs one")
		key_box.accessibility_name = L.t("%s key") % named
		key_label.text = key_box.accessibility_name if Sources.needs_key(picked_source) else L.t("Key")
		key_link.text = Sources.get_key(picked_source)
		key_link.accessibility_name = key_link.text
		var saved := Keys.read(Sources.key_name(picked_source)) != ""
		key_note.text = L.t("A key is saved in this computer's keychain. Paste a new one to replace it.") if saved else L.t("Your key is kept in this computer's keychain, never in Godot's settings.")
		remove_key.visible = saved
	call_deferred("_fit")


func _named(button: Button) -> void:
	button.accessibility_name = button.text


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH, 0) * s        # a wrapped label needs a width, or it grows one word per line
	return label


# Every section starts the same way: a little room above its bold heading (no dividers).
func _heading(text: String) -> Label:
	var label := _label(text)
	label.add_theme_constant_override("line_spacing", 0)
	label.custom_minimum_size.y = 28 * s
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM      # the room goes above it
	label.add_theme_font_override("font", EditorInterface.get_editor_theme().get_font("bold", "EditorFonts"))
	return label


func _quiet(text: String) -> Label:
	var label := _label(text)
	label.modulate = QUIET
	return label


func _show_path() -> void:
	var whole := Brain._short(where.tooltip_text)
	if whole == "":
		where.text = L.t("Not found")
		return
	var slash := "\\" if whole.contains("\\") and not whole.contains("/") else "/"
	var folders := whole.split(slash)
	var shown := whole
	var kept_from := 1
	while not _fits(shown) and kept_from < folders.size() - 1:
		kept_from += 1
		shown = slash.join(PackedStringArray([folders[0], "…"]) + folders.slice(kept_from))
	if where.text != shown:
		where.text = shown


func _fits(text: String) -> bool:
	return where.size.x <= 0 or where.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, where.get_theme_font_size("font_size")).x <= where.size.x


# Asks the tool in use one short question, the only way it can say whether he is signed in.
func _check_sign_in() -> void:
	sign_in_check = "running"
	_show_status()
	check_sign_in.emit()


## What the check found: "" when he is signed in. Anything else puts the button back.
func sign_in_checked(problem: String) -> void:
	sign_in_check = "ok" if problem == "" else ""
	_show_status()


# Says which copy of the picked tool is used and how it was picked, so nothing is an empty box to guess about.
func _show_found() -> void:
	automatic.visible = chosen_path != ""
	if chosen_path != "":
		where.tooltip_text = chosen_path
		_show_path()
		how.text = L.t("You chose this file.") if FileAccess.file_exists(chosen_path) else L.t("There's no file at this location. Choose another file, or use Find automatically.")
		return
	var at := Brain.find_for(picked)
	where.tooltip_text = at
	_show_path()
	how.text = L.t("Found automatically.") if at != "" else L.t(picked.INSTALL_HINT)
	call_deferred("_fit")

func _browse() -> void:
	if pick == null:
		pick = EditorFileDialog.new()
		pick.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
		pick.access = EditorFileDialog.ACCESS_FILESYSTEM
		pick.title = L.t("Choose the %s file") % picked.NAME
		pick.file_selected.connect(func(path: String):
			chosen_path = path
			_show_found())
		add_child(pick)
	pick.popup_file_dialog()


func _save() -> void:
	var settings := EditorInterface.get_editor_settings()
	settings.set_setting(picked.PATH_SETTING, chosen_path)
	if not picked.MODELS.is_empty() and not _other_source():
		settings.set_setting(picked.MODEL_SETTING, picked.MODELS[model_list.selected])
	if picked == Brain.Claude:
		settings.set_setting(Sources.SETTING, picked_source)
	if _other_source():
		var typed := _typed_model()
		settings.set_setting(Sources.MODEL_SETTING % picked_source, "" if typed == Sources.default_model(picked_source) else typed)
		if Sources.typed_address(picked_source):
			settings.set_setting(Sources.ADDRESS_SETTING, address_box.text.strip_edges())
		var key := key_box.text.strip_edges()
		key_box.text = ""
		if key != "":
			var why := Keys.save(Sources.key_name(picked_source), key)
			if why != "":
				EditorInterface.get_editor_toaster().push_toast(why, EditorToaster.SEVERITY_WARNING)
		var gap := _source_gap()           # after the save: a key that couldn't be kept is still missing
		if gap != "":
			saved_lacking.emit(_lacking(SAVED_LACKING, gap))
	if not picked.EFFORTS.is_empty():
		settings.set_setting(picked.EFFORT_SETTING, picked.EFFORTS[effort_list.selected])
	settings.set_setting(Brain.TOOL_SETTING, picked.ID)
	settings.set_setting(Brain.LESS_MOTION_SETTING, less_motion.button_pressed)
	settings.set_setting(Updates.SETTING, check_updates.button_pressed)
	settings.set_setting(Hints.SETTING, hints_first.button_pressed)


# The class reference index: what it's doing now, a bar while it builds, and Try again if it failed.
var docs_node: Node
var docs_icon: TextureRect
var docs_line: Label
var docs_bar: ProgressBar
var docs_retry: Button


func _docs_section(box: VBoxContainer, docs: Node) -> void:
	docs_node = docs
	box.add_child(_heading(L.t("Godot docs")))
	var row := HBoxContainer.new()
	docs_icon = TextureRect.new()
	docs_icon.name = "DocsIcon"
	docs_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(docs_icon)
	docs_line = Label.new()
	docs_line.name = "DocsLine"
	docs_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # a long manual note wraps, not widens the window
	docs_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	docs_line.custom_minimum_size.x = (WIDTH - 40) * s
	row.add_child(docs_line)
	docs_retry = Button.new()
	docs_retry.name = "DocsRetry"
	docs_retry.text = L.t("Try again")
	_named(docs_retry)
	docs_retry.pressed.connect(func(): docs_node.start())
	row.add_child(docs_retry)
	box.add_child(row)
	docs_bar = ProgressBar.new()
	docs_bar.name = "DocsBar"
	docs_bar.max_value = 1.0
	docs_bar.show_percentage = false
	docs_bar.custom_minimum_size = Vector2(0, 6) * s
	var fill := StyleBoxFlat.new()
	fill.bg_color = CANDLE
	fill.set_corner_radius_all(int(3 * s))
	docs_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(docs_bar)
	docs_line.tooltip_text = L.t("Cartridge uses these Godot docs to check its answers. They're saved on this computer.")
	docs_line.mouse_filter = Control.MOUSE_FILTER_PASS
	docs.changed.connect(func(_state): _show_docs())
	if docs.manual:
		docs.manual.changed.connect(func(_state): _show_docs())
	_show_docs()


func _ready() -> void:
	call_deferred("_fit")                       # once shown, at the size of what it shows
	_room_for(model_list, MODEL_NAMES.values())
	_room_for(effort_list, EFFORT_NAMES.values())
	var tab_round: Array[Control] = [check_updates, cancel_button, get_ok_button(), tool_list]      # Godot puts Save before Cancel on some systems
	for i in tab_round.size() - 1:
		tab_round[i].focus_next = tab_round[i].get_path_to(tab_round[i + 1])
		tab_round[i + 1].focus_previous = tab_round[i + 1].get_path_to(tab_round[i])


func _room_for(list: OptionButton, entries: Array) -> void:
	var widest := 0.0
	for entry in entries:
		widest = maxf(widest, list.get_theme_font("font").get_string_size(L.t(entry), HORIZONTAL_ALIGNMENT_LEFT, -1, list.get_theme_font_size("font_size")).x)
	var filled := OptionButton.new()        # an empty list is narrower than one with an entry picked
	filled.fit_to_longest_item = false
	filled.clip_text = true
	filled.add_item(" ")
	list.get_parent().add_child(filled)
	(list.get_parent() as Control).custom_minimum_size.x = ceilf(filled.get_minimum_size().x + widest)      # the column, so it holds when the list is hidden
	filled.free()


# The window fits what it shows now: it shrinks when a picked tool has fewer choices, not only grows.
func _fit() -> void:
	if not is_inside_tree():
		return
	var editor := EditorInterface.get_base_control()
	scroll.custom_minimum_size.x = content.get_combined_minimum_size().x + scroll.get_v_scroll_bar().get_combined_minimum_size().x     # room for the bar even when nothing scrolls, so the width never changes
	scroll.custom_minimum_size.y = minf(content.get_combined_minimum_size().y, editor.size.y * TALLEST_SHARE)
	size.y = 0
	reset_size()
	var editor_window := Rect2i(Vector2i.ZERO if is_embedded() else editor.get_window().position, editor.get_window().size)
	if not editor_window.encloses(Rect2i(position, size)):
		move_to_center()


func _show_docs() -> void:
	if not is_instance_valid(docs_node) or docs_line == null:
		return
	var state: String = docs_node.state
	docs_line.text = docs_node.status_line()
	var icons := {"ready": "StatusSuccess", "failed": "StatusError"}
	docs_icon.texture = EditorInterface.get_editor_theme().get_icon(icons[state], "EditorIcons") if icons.has(state) else null
	docs_icon.visible = icons.has(state)
	docs_retry.visible = state == "failed"
	docs_bar.visible = state == "building"
	docs_bar.indeterminate = state == "building" and docs_node.reading == 0.0
	docs_bar.value = docs_node.reading
	set_process(state == "building")
	call_deferred("_fit")


## A check of a tool picked before, still running, ends with it.
func _stop_preview() -> void:
	if preview:
		preview.stop_check()
	preview = null


func _exit_tree() -> void:
	_stop_preview()


func _notification(what: int) -> void:
	# back from installing or signing in to a picked tool in a terminal: look again
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and preview and preview_state not in ["checking", "ready"]:
		preview_state = "checking"
		_show_status()
		preview.check()


func _process(delta: float) -> void:
	_show_docs()
	if preview:
		preview.poll(delta)              # a picked tool being checked before Save

