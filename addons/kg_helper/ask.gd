@tool
extends "bubble.gd"

# The ghost, asked without leaving Godot (#44): the same card as its speech, with a field for any
# question about Godot. It shows the answer in words, then a Show me button when the answer named
# something on screen: words first, then where. Esc closes it.

signal asked(said: String)
signal show_me
signal closed
signal stopped
signal more                      # at a long walk's pause, he wants it to go on
signal another_hint
signal tell_me
signal rated(helped: bool, note: String)
signal copied
signal opened(address: String)
signal offered(what: String)     # he pressed the button of an offer: "pick", "sign_in" or "show_log"

const System := preload("system.gd")
const Markdown := preload("markdown.gd")
const COPY_ALL := 0
const SELECT_ALL := 1
const BOTTOM_MARGIN := 14.0
const CODE_FONT_SIZE := 15

# Godot 4.7 moved the live modes from DisplayServer to AccessibilityServer; the values stayed.
const LIVE_OFF := 0
const LIVE_POLITE := 1
const EDGE := 8.0                   # the least room between a dragged card and the window's edge
const QUIET_WORDS := "[color=#1c221d99]%s[/color]"
const QUIET := "\n" + QUIET_WORDS
const ASKED := "You asked: %s"
const NO_QUESTION := "You asked for help without a question"

const CREAM := Color("fff8e4")
const SELECTED := Color(OXBLOOD, 0.25)
const WAITING := "Waiting for your answer in the permission window."
const CLICKS := "Working out the clicks…"
const KEPT_HERE := "Kept only on this computer"
const SMALL_LETTERS := 14
const ASKING_HINT := "What is a shader? Where do I add a node?"

var field: LineEdit
var ask_button: Button
var show_button: Button
var close_button: Button
var stop_button: Button
var more_button: Button
var hint_button: Button
var tell_button: Button
var offer_button: Button
var offering := ""                # what the offer button does, sent with `offered`
var for_course := false            # opened with the lesson line, so Stop opens it the same way
var row: HBoxContainer
var hint_row: HBoxContainer          # Another hint and Tell me, on a line of their own: four buttons are wider than the card
var following := false             # the box under an answer, for a follow-up
var rate_row: HBoxContainer        # Did this help? Yes / No, under a finished answer
var note_row: VBoxContainer        # what was wrong, after No
var note_field: LineEdit
var codes := PackedStringArray()
var answer_menu: PopupMenu
var came_from: Control
var shown := ""                    # the card's own words, without the aside
var above := ""
var coming_above := ""
var coming_codes := PackedStringArray()
var said_aside := ""
var working_out := false
var written := ""                  # a question written for him that the box cuts, shown in full above it until he types
var before_written := ""           # the card's words without it
var put_at = null                   # where he dragged the card to, until Godot closes; null under the ghost
var drag_from = null
var holding := false
var ring_of := ""


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_STOP
	words.mouse_filter = Control.MOUSE_FILTER_STOP
	words.fit_content = false        # its height is set in _fit, so a long answer scrolls
	words.scroll_following = true
	words.selection_enabled = true
	words.deselect_on_focus_loss_enabled = false   # the right-click menu takes focus, and must still copy the selection
	words.context_menu_enabled = false              # its own menu writes to the clipboard directly; this one goes through System
	words.focus_mode = Control.FOCUS_ALL
	var mono := EditorInterface.get_editor_theme().get_font("source", "EditorFonts") if EditorInterface.get_editor_theme() else null
	if mono:
		words.add_theme_font_override("mono_font", mono)
	words.add_theme_font_size_override("mono_font_size", int(CODE_FONT_SIZE * s))
	words.add_theme_color_override("selection_color", SELECTED)
	words.gui_input.connect(_words_input)
	words.meta_clicked.connect(_link_clicked)
	answer_menu = PopupMenu.new()
	answer_menu.add_item(L.t("Copy"), COPY_ALL)
	answer_menu.add_item(L.t("Select all"), SELECT_ALL)
	answer_menu.id_pressed.connect(_menu_chose)
	add_child(answer_menu)
	field = LineEdit.new()
	field.placeholder_text = L.t(ASKING_HINT)
	field.accessibility_name = L.t("Your question")
	var inside := StyleBoxFlat.new()
	inside.bg_color = CREAM
	inside.border_color = INK
	inside.set_border_width_all(int(round(1.5 * s)))
	inside.set_content_margin_all(6 * s)
	for state in ["normal", "focus", "read_only"]:
		field.add_theme_stylebox_override(state, inside)
	field.add_theme_color_override("font_color", INK)
	field.add_theme_color_override("font_placeholder_color", Color(INK, 0.55))
	field.add_theme_color_override("caret_color", INK)
	field.add_theme_color_override("selection_color", SELECTED)
	field.add_theme_color_override("font_selected_color", INK)
	field.add_theme_font_size_override("font_size", int(16 * s))
	if _font(450):
		field.add_theme_font_override("font", _font(450))
	field.text_submitted.connect(func(text: String): asked.emit(text))
	field.text_changed.connect(func(_text: String): _his_own_words())
	add_child(field)
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(8 * s))
	ask_button = _button(L.t("Ask"), true)
	ask_button.pressed.connect(func(): asked.emit(field.text))
	show_button = _button(L.t("Show me"), true)
	show_button.pressed.connect(func(): show_me.emit())
	close_button = _button(L.t("Close"), false)
	close_button.pressed.connect(close)
	stop_button = _button(L.t("Stop"), false)
	stop_button.pressed.connect(_stop)
	more_button = _button(L.t("Keep going"), true)
	more_button.pressed.connect(func(): more.emit())
	hint_button = _button(L.t("Another hint"), false)
	hint_button.pressed.connect(func(): another_hint.emit())
	tell_button = _button(L.t("Tell me"), false)
	tell_button.pressed.connect(func(): tell_me.emit())
	offer_button = _button("", true)
	offer_button.pressed.connect(func(): offered.emit(offering))
	for b in [ask_button, show_button, more_button, offer_button, stop_button, close_button]:
		row.add_child(b)
	hint_row = HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", int(8 * s))
	hint_row.add_child(hint_button)
	hint_row.add_child(tell_button)
	hint_row.visible = false
	add_child(hint_row)
	add_child(row)
	rate_row = HBoxContainer.new()
	rate_row.add_theme_constant_override("separation", int(8 * s))
	rate_row.add_child(_quiet_label(L.t("Did this help?")))
	var helped := _rating_button(L.t("Yes"), L.t("Yes, this helped"))
	helped.pressed.connect(func(): _rated(true, ""))
	var not_helped := _rating_button(L.t("No"), L.t("No, this didn't help"))
	not_helped.pressed.connect(func():
		rate_row.visible = false
		note_row.visible = true
		_fit()
		note_field.grab_focus())
	rate_row.add_child(helped)
	rate_row.add_child(not_helped)
	add_child(rate_row)
	note_row = VBoxContainer.new()
	note_row.add_theme_constant_override("separation", int(4 * s))
	note_row.add_child(_quiet_label(L.t("What was wrong? (optional)")))
	var note_line := HBoxContainer.new()
	note_field = LineEdit.new()
	note_field.accessibility_name = L.t("What was wrong (optional)")
	for state in ["normal", "focus", "read_only"]:
		note_field.add_theme_stylebox_override(state, field.get_theme_stylebox(state))
	for color in ["font_color", "font_placeholder_color", "caret_color"]:
		note_field.add_theme_color_override(color, field.get_theme_color(color))
	note_field.add_theme_font_size_override("font_size", field.get_theme_font_size("font_size"))
	if _font(450):
		note_field.add_theme_font_override("font", _font(450))
	note_line.add_theme_constant_override("separation", int(8 * s))
	note_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note_field.text_submitted.connect(func(text: String): _rated(false, text))
	note_line.add_child(note_field)
	var send := _button(L.t("Send"), false)
	send.pressed.connect(func(): _rated(false, note_field.text))
	note_line.add_child(send)
	note_row.add_child(note_line)
	note_row.add_child(_quiet_label(L.t(KEPT_HERE)))
	add_child(note_row)
	_hide_rating()
	visible = false


func _quiet_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color(INK, 0.65))
	label.add_theme_font_size_override("font_size", int(SMALL_LETTERS * s))
	if _font(450):
		label.add_theme_font_override("font", _font(450))
	return label


func _rating_button(text: String, said: String) -> Button:
	var b := _button(text, false, true)
	b.accessibility_name = said
	b.tooltip_text = L.t(KEPT_HERE)
	return b


# Buttons are in the readable serif, never blackletter: oxblood for the main one, an outline for the rest.
func _button(text: String, main: bool, small := false) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	var box := StyleBoxFlat.new()
	box.bg_color = OXBLOOD if main else Color(0, 0, 0, 0)
	box.border_color = OXBLOOD if main else INK
	box.set_border_width_all(int(round(1.5 * s)))
	var inside := (Vector2(8, 2) if small else Vector2(14, 4)) * s
	box.content_margin_left = inside.x
	box.content_margin_right = inside.x
	box.content_margin_top = inside.y
	box.content_margin_bottom = inside.y
	var over: StyleBoxFlat = box.duplicate()
	over.bg_color = OXBLOOD.lightened(0.12) if main else Color(INK, 0.08)
	b.add_theme_stylebox_override("normal", box)
	b.add_theme_stylebox_override("hover", over)
	b.add_theme_stylebox_override("pressed", over)
	for color in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(color, BONE if main else INK)
	b.add_theme_font_size_override("font_size", int((SMALL_LETTERS if small else 16) * s))
	if _font(750):
		b.add_theme_font_override("font", _font(750))
	return b


## Opens ready for a question.
func open(course: bool) -> void:
	_remember_focus()
	coming_above = ""
	coming_codes = PackedStringArray()
	for_course = course
	_show("[b]%s[/b]\n%s" % [L.t("Ask Cartridge"), L.t("Anything about Godot.")] + (" " + L.t("Leave it empty if you're stuck on your lesson step.") if course else "") + QUIET % L.t("Enter to ask, Esc to close."), true, false)
	ask_button.text = L.t("Ask")
	ask_button.accessibility_name = ask_button.text
	field.text = ""
	field.grab_focus()


## Opens with a question already written about what he right-clicked; typing replaces it.
func ask_about(question: String, note: String) -> void:
	_remember_focus()
	field.text = question
	_show_whole(question, note.replace("[", "[lb]"))
	field.select_all()
	field.grab_focus()


# The ask card's words with this note, and with the question in full when the box cuts it.
func _show_whole(question: String, note: String) -> void:
	var title := "[b]%s[/b]" % L.t("Ask Cartridge")
	var hint := QUIET % L.t("Enter to ask, Esc to close.")
	if note != "":
		shown = title + "\n" + note + hint
	before_written = shown
	written = question if _is_cut(question) else ""
	if written != "":
		shown = title + ("\n" + note if note != "" else "") + "\n" + written.replace("[", "[lb]") + hint
	if note != "" or written != "":
		_say_again()


func _is_cut(question: String) -> bool:
	var room := wide - field.get_theme_stylebox("normal").get_minimum_size().x
	return field.get_theme_font("font").get_string_size(question, HORIZONTAL_ALIGNMENT_LEFT, -1, field.get_theme_font_size("font_size")).x > room


func _his_own_words() -> void:
	if written == "" or not ask_button.visible:
		return
	written = ""
	shown = before_written
	_say_again()


## The conversation the next answer belongs to: the earlier turns (question, answer, note) and his new question.
func prepare_above(earlier: Array, question: String) -> void:
	coming_above = ""
	coming_codes = PackedStringArray()
	for turn in earlier:
		var rendered := Markdown.render(str(turn.get("answer", "")), L.t("Copy"), coming_codes.size())
		coming_codes.append_array(rendered["codes"])
		coming_above += _asked_line(str(turn.get("question", ""))) + rendered["text"]
		if str(turn.get("note", "")) != "":
			coming_above += "\n" + str(turn["note"]).replace("[", "[lb]")
		coming_above += "\n\n"
	coming_above += _asked_line(question)


func _asked_line(question: String) -> String:
	var asked := question.strip_edges().replace("\n", " ")
	return QUIET_WORDS % (L.t(ASKED) % asked.replace("[", "[lb]") if asked != "" else L.t(NO_QUESTION)) + "\n"


func thinking() -> void:
	_show("", false, false)
	close_button.visible = false
	stop_button.visible = true
	_quiet_until_done()
	muse()
	_keep_keyboard()


func waiting() -> void:
	_show(L.t(WAITING), false, false)


func saying(so_far: String) -> void:
	_coming_in(_rendered(so_far))


## The first hint is in while the rest of the reply still comes.
func hinting(hint: String) -> void:
	_coming_in(_hint_words(hint, 1))


func _hint_words(hint: String, number: int) -> String:
	return QUIET_WORDS % (L.t("Hint %d") % number) + "\n" + _rendered(hint)


func _coming_in(text: String) -> void:
	var clicks_coming := working_out
	_show(text + (QUIET % L.t(CLICKS) if clicks_coming else ""), false, false, false, true)
	working_out = clicks_coming
	close_button.visible = false
	stop_button.visible = true
	_quiet_until_done()


## A click tag has arrived in the answer: says under the words that the clicks are being worked out.
func preparing() -> void:
	if working_out:
		return
	working_out = true
	if not musing and stop_button.visible:
		shown += QUIET % L.t(CLICKS)
		_say_again()


func _stop() -> void:
	stopped.emit()
	var question := field.text
	open(for_course)
	field.text = question
	field.caret_column = question.length()
	_show_whole(question, "")


func answered(answer: String, can_show: bool, rated := false) -> void:
	_answer_shown(_rendered(answer), can_show, rated)


## A hint in place of the answer: he asks for the next one, or for the answer itself.
func hinted(hint: String, number: int, can_show: bool, another: bool, rated := false) -> void:
	_answer_shown(_hint_words(hint, number), can_show, rated)
	hint_button.visible = another
	hint_row.visible = true
	_fit()


func _answer_shown(text: String, can_show: bool, rated: bool) -> void:
	_show(text, false, can_show, true, true)
	rate_row.visible = not rated
	following = true
	field.placeholder_text = L.t("Ask a follow-up…")
	field.accessibility_name = L.t("Follow-up question")
	field.text = ""
	field.visible = true
	_fit()


## A long walk-through pauses here: he says whether it goes on, or he has what he needs.
func keep_going(clicks: int) -> void:
	_remember_focus()
	_show(L.t("That's %d clicks so far. Want me to keep going?") % clicks, false, false)
	more_button.visible = true
	close_button.text = L.t("I'm done")
	close_button.accessibility_name = close_button.text
	_fit()
	more_button.grab_focus()


## Says what to do next, with one button that does it: pick an AI tool, sign in, or show the log.
func offer(text: String, label: String, what: String) -> void:
	_remember_focus()
	_show(text, false, false)
	offering = what
	offer_button.text = label
	offer_button.accessibility_name = label
	offer_button.visible = true
	_fit()
	offer_button.grab_focus()


## A line under the answer, kept with it: quiet, or in full ink for a warning.
func note(text: String, warning := false) -> void:
	shown += ("\n%s" if warning else QUIET) % text.replace("[", "[lb]")
	_say_again()


## What the ghost would have said in a note, as a quiet line the next one replaces.
func aside(text: String) -> void:
	if musing or text == said_aside:
		return
	said_aside = text
	_say_again()


func _aside_line() -> String:
	return QUIET % said_aside.replace("[", "[lb]") if said_aside != "" else ""


func _say_again() -> void:
	say(above + shown + _aside_line(), 300.0)
	show_part(1.0)
	_fit()


func _rendered(markdown: String) -> String:
	var rendered := Markdown.render(markdown, L.t("Copy"), coming_codes.size())
	codes = coming_codes + rendered["codes"]
	return rendered["text"]


# The copy keys go through System before the words' own handler, which would write to the clipboard itself.
func _words_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_copy") and words.get_selected_text() != "":
		_copy(_without_copy_links(words.get_selected_text()))
		words.accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		answer_menu.popup(Rect2i(Vector2i(words.get_screen_position() + event.position), Vector2i.ZERO))
		words.accept_event()


func _menu_chose(id: int) -> void:
	if id == SELECT_ALL:
		words.select_all()
	elif id == COPY_ALL:
		_copy(_without_copy_links(words.get_selected_text() if words.get_selected_text() != "" else words.get_parsed_text()))


# The selection holds each code block's Copy link as a line of its own; the copied text shouldn't.
func _without_copy_links(text: String) -> String:
	var lines := Array(text.split("\n"))
	return "\n".join(lines.filter(func(line): return line != L.t("Copy")))


func _link_clicked(meta) -> void:
	var said := str(meta)
	if said.begins_with("copy:"):
		var i := int(said.trim_prefix("copy:"))
		if i < codes.size():
			_copy(codes[i])
	elif said.begins_with("https://") or said.begins_with("http://"):
		System.open(said)
		opened.emit(said)


func _copy(text: String) -> void:
	System.copy(text)
	copied.emit()


func _rated(helped: bool, note: String) -> void:
	_hide_rating()
	shown += QUIET % L.t("Thanks.")
	_say_again()
	rated.emit(helped, note.strip_edges())
	_keep_keyboard()


func _hide_rating() -> void:
	rate_row.visible = false
	note_row.visible = false
	note_field.text = ""


## The question stays in the field, so Ask again sends it as it was.
## `fix_label` adds the one button that fixes what stopped it (sign in, install); `fix` is what `offered` then says.
func failed(why: String, fix_label := "", fix := "") -> void:
	_show(why, false, false)
	ask_button.text = L.t("Ask again")
	ask_button.accessibility_name = ask_button.text
	_keep_keyboard()
	ask_button.visible = field.text.strip_edges() != ""
	if fix_label != "":
		offering = fix
		offer_button.text = fix_label
		offer_button.accessibility_name = fix_label
		offer_button.visible = true
		_fit()


func close() -> void:
	if visible:
		visible = false
		drag_from = null
		closed.emit()
		holding = false
		if is_instance_valid(came_from) and came_from.is_visible_in_tree():
			came_from.grab_focus()
		came_from = null


func _quiet_until_done() -> void:
	words.set("accessibility_live", LIVE_OFF)
	words.accessibility_name = L.t("Answer still coming")


func _remember_focus() -> void:
	var had := get_viewport().gui_get_focus_owner()
	if not holding:
		came_from = had if had and not is_ancestor_of(had) else null
	holding = true


# Tab and Shift+Tab go round what the card shows, in the order it shows it, and never leave it. The
# card lays itself out by hand, and in a follow-up its field sits below the rating, so the order
# isn't the children's.
func _link_focus() -> void:
	var ring: Array = []
	if field.visible and not following:
		ring.append(field)
	ring.append(words)
	for b in (hint_row.get_children() if hint_row.visible else []) + row.get_children():
		if (b as Control).visible:
			ring.append(b)
	for part in [rate_row, note_row]:
		if part.visible:
			for c in part.find_children("*", "Control", true, false):
				if (c as Control).focus_mode != Control.FOCUS_NONE:
					ring.append(c)
	if field.visible and following:
		ring.append(field)
	var key := ",".join(ring.map(func(c): return str(c.get_instance_id())))
	if key == ring_of:
		return
	ring_of = key
	for i in ring.size():
		var c: Control = ring[i]
		c.focus_next = c.get_path_to(ring[(i + 1) % ring.size()])
		c.focus_previous = c.get_path_to(ring[i - 1])


# What had the keyboard went away (the field once it asked, a rating button once pressed): the
# keyboard stays in the card instead of going nowhere.
func _keep_keyboard() -> void:
	_fit()
	if holding and get_viewport().gui_get_focus_owner() == null:
		words.grab_focus()


func _show(text: String, asking: bool, can_show: bool, keeps_aside := false, with_above := false) -> void:
	if not keeps_aside:
		said_aside = ""       # an aside belongs to the words it came under
	working_out = false
	written = ""
	_hide_rating()
	following = false
	field.placeholder_text = L.t(ASKING_HINT)
	field.accessibility_name = L.t("Your question")
	field.visible = asking
	ask_button.visible = asking
	show_button.visible = can_show
	stop_button.visible = false
	more_button.visible = false
	hint_row.visible = false
	offer_button.visible = false
	offering = ""
	close_button.text = L.t("Close")
	close_button.accessibility_name = close_button.text
	close_button.visible = true
	visible = true
	words.set("accessibility_live", LIVE_POLITE)
	words.accessibility_name = L.t("Answer") if not asking else L.t("Ask Cartridge")
	shown = text
	above = coming_above if with_above else ""
	say(above + shown + _aside_line(), 300.0)
	show_part(1.0)


func _fit() -> void:
	var pad := Vector2(14, 10) * s
	var gap := 8 * s
	row.reset_size()
	var field_h := field.get_combined_minimum_size().y if field.visible else 0.0
	var rating: Control = rate_row if rate_row.visible else (note_row if note_row.visible else null)
	if rating:
		rating.reset_size()
		if rating == note_row:
			rating.size.x = wide
	if hint_row.visible:
		hint_row.reset_size()
	var hints_h := hint_row.size.y + gap if hint_row.visible else 0.0
	under = (field_h + gap if field.visible else 0.0) + hints_h + row.size.y + gap + (rating.size.y + gap if rating else 0.0)
	tallest = get_parent_area_size().y - position.y - BOTTOM_MARGIN * s
	super()
	var y := pad.y + words.size.y + gap
	if field.visible and not following:
		field.position = Vector2(pad.x, y)
		field.size = Vector2(wide, field_h)
		y += field_h + gap
	if hint_row.visible:
		hint_row.position = Vector2(pad.x, y)
		y += hints_h
	row.position = Vector2(pad.x, y)
	y += row.size.y + gap
	if rating:
		rating.position = Vector2(pad.x, y)
		y += rating.size.y + gap
	if field.visible and following:
		field.position = Vector2(pad.x, y)
		field.size = Vector2(wide, field_h)
	_link_focus()


# He takes the card by its edge (its words keep the mouse, to select and copy) and moves it off what it
# covers. A double-click on the edge puts it back under the ghost.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and event.double_click:
			put_at = null
			drag_from = null
		elif event.pressed:
			drag_from = event.global_position - global_position
		else:
			drag_from = null
		accept_event()
	elif event is InputEventMouseMotion and drag_from != null and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		put_at = event.global_position - drag_from - get_parent_control().global_position
		position = place(position)
		accept_event()


## Where the card goes: where he put it, kept inside the window, or the place given.
func place(under_the_ghost: Vector2) -> Vector2:
	if put_at == null:
		return under_the_ghost
	var edge := EDGE * s
	return (put_at as Vector2).clamp(Vector2(edge, edge), (get_parent_area_size() - size - Vector2(edge, edge)).max(Vector2(edge, edge)))


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		accept_event()
