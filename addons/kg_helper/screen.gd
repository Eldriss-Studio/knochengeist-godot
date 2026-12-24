@tool
extends RefCounted
# What's on screen in the editor: every button, list row, text field and Inspector property he could be
# pointed at, by a stable id, with how to find each one on screen now. The plugin reads it before a
# question and during a walk-through; the walk-through points at what it found.

var things := {}                 # target id -> Target: each thing on screen a step can name
var choices := {}                # target id -> what to call it: a choice in a menu that is open (hidden.gd finds it)
var row_buttons := 0             # icon buttons in rows told so far
var shared := {}                 # an id two things share -> true, when each is told with its place instead
static var _main_screen_buttons: WeakRef
const MOST_CHOICES := 60
const QUICK_LOAD_RESULT := "QuickOpenResultItem"
const MOST_GREYED := 20
const MOST_ROW_BUTTONS := 40
const LONGEST_ICON_NAME := 40
const LONGEST_READER_NAME := 60
const MOST_LIST_ROWS := 40
const LONGEST_MESSAGE := 400
const OWN_WINDOW := "knochengeist_window"      # on the ghost's own dialogs: what they say is not a message of Godot's


## One thing on screen a step can name, and how to find it and press it now.
class Target:
	var place: Callable          # its rect on screen now, or null
	var label: String            # what to call it
	var win: Window              # the window it's in
	var node: WeakRef            # the control or tree it's in
	var field: WeakRef           # its text field, when it is a box to type in
	var row := ""                # an icon button's row
	var press := Callable()      # presses it without a click, when a click can't (a list row, an icon in a row)
	var where := ""              # the dock, tab, main screen or window it is in, in Godot's words; read only for a shared name
	var first_wins := false      # another thing found later with its name is never told (a script in the script list)
	var twins: Array = []        # Targets found later with the same id, until read() names them
	var others: Array = []       # the other buttons of its name in the same place, in screen order: a step naming it asks which
	var shared_as := ""          # the id it would have had, when another thing shares its name and its place tells them apart


func has(id: String) -> bool:
	return things.has(id)


func label_of(id: String, otherwise := "") -> String:
	if things.has(id):
		return (things[id] as Target).label
	return str(choices.get(id, otherwise))


# The window he's working in: a dialog or a pop-up when one is open (Create New Node, a file dialog, the
# colour picker), else the editor.
static func front_window() -> Window:
	var main := EditorInterface.get_base_control().get_window()
	# The open windows, from Godot itself: drawn inside the editor's window (single-window mode, or no
	# display), or windows of their own. Searching the editor's 18,000 controls for them took 6 ms a look.
	var open: Array = (main.get_embedded_subwindows() + _own_windows(main)).filter(_is_worked_in)
	if open.size() == 1:
		return open[0]
	if open.is_empty():
		return main
	var front := main             # two at once (one opened from the other): the later one in the tree
	for w in main.find_children("*", "Window", true, false):
		if _is_worked_in(w):
			front = w
	return front


## What a message box of Godot's says ("Save changes?", why a signal can't be connected), on one line.
static func _message(front: Window) -> String:
	if not (front is AcceptDialog) or front.has_meta(OWN_WINDOW):
		return ""
	return " ".join((front as AcceptDialog).dialog_text.split("\n", false)).strip_edges().left(LONGEST_MESSAGE)


static func _is_worked_in(window) -> bool:
	if not (window is Window) or not (window as Window).visible:
		return false
	var takes_keyboard: bool = not (window as Window).get_flag(Window.FLAG_NO_FOCUS)
	return window is AcceptDialog or (window is PopupPanel and takes_keyboard)


static func _own_windows(main: Window) -> Array:
	var found := []
	for id in DisplayServer.get_window_list():
		var w = instance_from_id(DisplayServer.window_get_attached_instance_id(id))
		if w is Window and w != main:
			found.append(w)
	return found


## The menus open now, other than the menu bar's and the helper's own: a property's dropdown in the
## Inspector, a right-click menu. Each is a window of its own, or drawn inside the editor's.
static func open_menus() -> Array:
	var main := EditorInterface.get_base_control().get_window()
	var found := []
	for w in main.get_embedded_subwindows() + _own_windows(main):
		if w is PopupMenu and (w as PopupMenu).visible and not _bar_or_helper_menu(w):
			found.append(w)
	return found


static func _bar_or_helper_menu(menu: Node) -> bool:
	var up := menu.get_parent()
	while up:
		if up is MenuBar or (up.get_script() and str(up.get_script().resource_path).contains("/kg_helper/")):
			return true
		up = up.get_parent()
	return false


## Reads the screen now, leaving out the helper's own button and card.
func read(project: String, own_button: Control, ask_box: Control) -> Dictionary:
	things = {}
	choices = {}
	shared = {}
	row_buttons = 0
	var targets: Array = []
	var greyed: Array = []
	var base := EditorInterface.get_base_control()
	var front := front_window()
	var root: Node = base if front == base.get_window() else front
	var screen := Rect2(Vector2.ZERO, front.size)
	var here := func(c: Control) -> bool: return c.is_visible_in_tree() and c.get_window() == front and screen.intersects(c.get_global_rect())
	var shown: Array = []
	_shown(root, shown)          # one walk, not one per kind: the editor holds some 18,000 controls, most of them hidden
	for b in shown.filter(func(c): return c is BaseButton):
		if b == own_button:
			continue              # not the helper's own button
		var found: BaseButton = b
		if not here.call(found) or (ask_box and ask_box.is_ancestor_of(found)):
			continue
		var name := button_name(found)
		if name == "":
			continue
		if found.disabled:
			# one that can't be pressed is never pointed at: the AI tool is told its name, so it can plan what makes it pressable
			if not greyed.has(name):
				greyed.append(name.replace("\n", " "))
			continue
		_add(targets, "button:" + name, "the \"%s\" button" % name, _control_place(found), front, found)
	var plain_lists: Array = shown.filter(func(c): return c is ItemList and here.call(c))
	# before the trees: a script in the script list and its file in the FileSystem dock share a name, and the open script is the one a step means
	for script_list in plain_lists.filter(_in_script_editor):
		_add_list_rows(targets, script_list, front, true)
	for t in shown.filter(func(c): return c is Tree):
		var tree: Tree = t
		if not here.call(tree):
			continue
		var in_scene_dock := false
		var up := tree.get_parent()
		while up and not in_scene_dock and not (up is Window):
			in_scene_dock = up.get_class() == "SceneTreeDock"
			up = up.get_parent()
		var inside := tree.get_global_rect()
		var item := tree.get_root()
		var listed := 0
		while item and listed < 80:
			var row := row_name(item)
			if row != "" and item.is_visible_in_tree():
				var at: Vector2 = inside.position + tree.get_item_area_rect(item).position     # already where it is now, scrolling included
				if in_scene_dock:
					_add(targets, "row:" + row, "the %s node in the Scene dock" % row, _row_place(tree, row), front, tree)
					_add_row_buttons(targets, tree, item, row, front)
					listed += 1
				elif at.y >= inside.position.y and at.y < inside.end.y:
					_add(targets, "item:" + row, "\"%s\" in the list" % row, _row_place(tree, row), front, tree)
					_add_row_buttons(targets, tree, item, row, front)
					listed += 1
			item = item.get_next_in_tree()
	for other_list in plain_lists.filter(func(list): return not _in_script_editor(list)):
		_add_list_rows(targets, other_list, front)
	# Quick Load's results are rows of their own kind, not a list's: each is named by the file it shows
	for r in shown.filter(func(c): return c.get_class() == QUICK_LOAD_RESULT and here.call(c) and _scrolled_into_sight(c)):
		var result: Control = r
		var file := _result_name(result)
		if file != "":
			_add(targets, "item:" + file, "\"%s\" in the list" % file, _control_place(result), front, result)
	var boxes := shown.filter(is_box)
	# a slider often shares its name with the number box beside it: the box he types in is listed first and wins
	for f in boxes.filter(func(b): return not (b is Slider)) + boxes.filter(func(b): return b is Slider):
		var field: Control = f
		var hint := box_name(field)
		if field is Slider and things.has("field:" + hint) and (things["field:" + hint] as Target).field:
			continue
		if hint == "" and front is AcceptDialog and field is LineEdit and not (field.get_parent() is SpinBox):
			hint = "Search"           # a dialog's unnamed box is its search box
		if here.call(field) and can_be_changed(field) and hint != "" and not (ask_box and ask_box.is_ancestor_of(field)):
			var added := _add(targets, "field:" + hint, _box_kind(field) % hint, _control_place(field), front, field)
			if added:
				added.field = weakref(field)
	for p in shown.filter(func(c): return c is EditorProperty):
		var prop: EditorProperty = p
		if here.call(prop):
			var label := prop.label if prop.label != "" else str(prop.get_edited_property())
			_add(targets, "prop:" + str(prop.get_edited_property()), "the %s property in the Inspector" % label, _control_place(prop), front, prop)
	_name_shared(targets)
	# A dropdown or right-click menu that is open: its choices by name, so a next click can name one.
	# They get no place of their own: the walk finds a choice through hidden.gd, which lights it in its menu.
	var told_choices := 0
	for menu in open_menus():
		var popup := menu as PopupMenu
		for i in popup.item_count:
			var choice := in_a_step(popup.get_item_text(i).strip_edges())
			var id := "item:" + choice
			if choice == "" or told_choices >= MOST_CHOICES or things.has(id) or choices.has(id) or popup.is_item_separator(i) or popup.is_item_disabled(i) or popup.get_item_submenu_node(i) != null:
				continue
			told_choices += 1
			choices[id] = "\"%s\" in the open menu" % choice
			targets.append({"id": id, "label": choices[id]})
	var scene := EditorInterface.get_edited_scene_root()
	var selected := EditorInterface.get_selection().get_selected_nodes()
	return {
		"project": project,
		"scene": scene.scene_file_path if scene else "",
		"selected": str(selected[0].name) if selected.size() > 0 else "",
		"window": front.title if front != base.get_window() else "",
		"targets": targets,
		"message": _message(front),
		"greyed": greyed.filter(func(name): return not things.has("button:" + name) and not shared.has("button:" + name)).slice(0, MOST_GREYED),      # not a name that can also be pressed elsewhere
	}


## A name as it goes into a step, "[STEP:<id>|<say>]": "]" or a new line would end the step and "|" would cut the id.
static func in_a_step(name: String) -> String:
	return name.replace("]", ")").replace("|", "/").replace("\n", " ")


## What a button is called: its tooltip's first line (its shortcut's name when that line is a key hint like "Alt+RMB:"), else its text, else the name Godot gives it for a screen reader.
static func button_name(b: BaseButton) -> String:
	var name := _name_over_a_key_hint(b)
	if name == "":
		name = b.tooltip_text.get_slice("\n", 0).strip_edges()
	if name == "" and b is Button:
		name = (b as Button).text.strip_edges()
	if name == "" and not _in_property(b):
		name = _name_for_readers(b)
	return in_a_step(name)


# A tooltip that opens with a key hint ("Command+Drag: Use snap.") says how to use the button, not what
# it is, and several buttons can share it. Godot shows the shortcut's name over it ("Move Mode (W)").
static func _name_over_a_key_hint(b: BaseButton) -> String:
	var keys_named := b.tooltip_text.get_slice("\n", 0).get_slice(":", 0)
	var is_key_hint := b.tooltip_text.get_slice("\n", 0).contains(":") and not keys_named.contains(" ") and (keys_named.contains("+") or keys_named in ["Drag", "LMB", "RMB", "MMB"])
	var keys := b.shortcut
	return keys.resource_name.strip_edges() if is_key_hint and keys and b.shortcut_in_tooltip and keys.has_valid_event() else ""


static func _name_for_readers(control: Control) -> String:
	var for_readers = control.get("accessibility_name")      # Godot 4.5 and later
	var name := str(for_readers).get_slice("\n", 0).strip_edges() if for_readers != null else ""
	return name if name.length() <= LONGEST_READER_NAME else ""


const LONGEST_LABEL := 40


## A box he types in or drags: a text box that is not a password, a slider, or Godot's own number box. A plain
## number box (SpinBox) counts through the text box inside it.
static func is_box(control) -> bool:
	return (control is LineEdit and not (control as LineEdit).secret) or control is Slider or control is EditorSpinSlider


## What a box is called: a text box by its hint; a number box or a slider by its tooltip; else the name Godot
## gives it for screen readers; else, for a box he types in, the label right before it in its row. Inside a
## property only a text box's hint counts.
static func box_name(box: Control) -> String:
	var name := (box as LineEdit).placeholder_text.strip_edges() if box is LineEdit else ""
	if name == "" and not _in_property(box):
		var named: Control = box.get_parent() if box.get_parent() is SpinBox else box
		if named is Range:
			name = named.tooltip_text.get_slice("\n", 0).strip_edges()
			if name.length() > LONGEST_READER_NAME or _is_only_a_value(name):
				name = ""
		if name == "" and named is EditorSpinSlider:
			name = (named as EditorSpinSlider).label.strip_edges()
		if name == "":
			name = _name_for_readers(named)
		if name == "" and box is LineEdit:
			name = _label_before(named)       # a label names the box he types in, not the slider beside it
	return in_a_step(name)


## What a box holds now: a text box's text, or a slider's or number box's value.
static func box_text(box: Control) -> String:
	if box is LineEdit:
		return (box as LineEdit).text
	var value := (box as Range).value if box is Range else 0.0
	return str(int(value)) if value == floorf(value) else str(value)


static func _box_kind(box: Control) -> String:
	if box is Slider:
		return "the \"%s\" slider"
	return "the \"%s\" number box" if box is EditorSpinSlider or box.get_parent() is SpinBox else "the \"%s\" text field"


## Whether he can type in or drag a box now. Anything that is not a box cannot be changed.
static func can_be_changed(box: Control) -> bool:
	if box is LineEdit:
		return (box as LineEdit).editable
	if box is Slider:
		return (box as Slider).editable
	return box is EditorSpinSlider and not (box as EditorSpinSlider).read_only


## "0.0 dB", "100 %": a tooltip that only repeats the value changes as he drags, so it is no name.
static func _is_only_a_value(name: String) -> bool:
	var value := RegEx.create_from_string("^[-+]?[0-9][0-9.,]*\\s*\\S{0,3}$")
	return value.search(name) != null


static func _label_before(box_in_row: Control) -> String:
	var row := box_in_row.get_parent()
	if row == null:
		return ""
	for index in range(box_in_row.get_index() - 1, -1, -1):
		var before := row.get_child(index) as Control
		if before == null or not before.is_visible_in_tree() or before is Range:
			continue                  # a slider sits between the colour picker's "R" and its number box
		var label := before as Label
		var said := label.text.strip_edges().trim_suffix(":").strip_edges() if label else ""
		return said if said.length() <= LONGEST_LABEL else ""
	return ""


static func _in_property(control: Control) -> bool:
	var ancestor := control.get_parent()
	while ancestor and not (ancestor is Window):
		if ancestor is EditorProperty:
			return true
		ancestor = ancestor.get_parent()
	return false


# Every shown control under `node`, in tree order. A hidden control's children are hidden too, so its
# branch is skipped; so is any other window (a dialog is read on its own when it's in front).
static func _shown(node: Node, into: Array) -> void:
	for child in node.get_children(true):
		if child is Window or (child is CanvasItem and not (child as CanvasItem).visible):
			continue
		if child is Control:
			into.append(child)
		_shown(child, into)


# The Target it added, or null when the id can't be told or is taken. A second thing with a taken id is
# kept as the first one's twin when it is somewhere else, or when it is a button (the pick-one question tells
# buttons of one name in one place apart); read() then names them. Otherwise the first one on screen wins.
func _add(targets: Array, id: String, label: String, place: Callable, win: Window, node: Object, first_wins := false) -> Target:
	if id.ends_with(":") and id.count(":") == 1:
		return null               # a thing with no name: the app refuses a whole report over one such id
	var thing := Target.new()
	thing.place = place
	thing.win = win
	thing.node = weakref(node)
	thing.label = label
	thing.first_wins = first_wins
	if things.has(id):
		var first: Target = things[id]
		if first.first_wins or first_wins:
			return null
		if first.twins.is_empty():
			first.where = place_of(first.node.get_ref())
		thing.where = place_of(node)
		if thing.where == first.where and not id.begins_with("button:"):
			return null
		first.twins.append(thing)
		return thing
	things[id] = thing
	targets.append({"id": id, "label": label})
	return thing


# Gives each thing that shares its id with another the place it is in: "button:Sprite2D (Inspector)" and
# "button:Sprite2D (2D)". Buttons of one name in one place keep the id once, with the others behind it.
func _name_shared(targets: Array) -> void:
	for id in things.keys():
		var first: Target = things[id]
		if first.twins.is_empty():
			continue
		var groups := {}          # place -> its Targets, in screen order
		for thing in [first] + first.twins:
			if not groups.has(thing.where):
				groups[thing.where] = []
			groups[thing.where].append(thing)
		first.twins = []
		var at := targets.find_custom(func(t): return t["id"] == id)
		if groups.size() == 1:
			first.others = first.others + (groups.values()[0] as Array).slice(1)
			first.label = "%s (one of %d)" % [first.label, first.others.size() + 1]
			targets[at]["label"] = first.label
			continue
		things.erase(id)
		targets.remove_at(at)
		shared[id] = true
		for where in groups:
			var group: Array = groups[where]
			var one: Target = group[0]
			var placed: String = id if where == "" else "%s (%s)" % [id, in_a_step(where).replace(":", "")]
			if things.has(placed):
				continue
			one.shared_as = id
			if id.begins_with("button:"):
				one.others = group.slice(1)
			if where != "":
				one.label = "%s, in %s" % [one.label, where]
			if not one.others.is_empty():
				one.label = "%s (one of %d)" % [one.label, one.others.size() + 1]
			things[placed] = one
			targets.insert(at, {"id": placed, "label": one.label})
			at += 1


## Where a control is, in Godot's own words and his editor's language: the tab it is on (a dock, a page of a
## dialog), else the main screen it belongs to (2D, 3D, Script), else its window's title. "" when nothing names it.
static func place_of(node) -> String:
	if not (node is Node) or not (node as Node).is_inside_tree():
		return ""
	var child: Node = node
	var up := child.get_parent()
	while up and not (up is Window):
		if up is TabContainer and child is Control:
			var i := (up as TabContainer).get_tab_idx_from_control(child)
			if i >= 0 and (up as TabContainer).get_tab_title(i) != "":
				return up.atr((up as TabContainer).get_tab_title(i))      # the title is kept in English; atr gives the one on screen
		if up.get_class() == "EditorMainScreen":
			return _main_screen_name()
		child = up
		up = up.get_parent()
	var win := (node as Node).get_window()
	return win.atr(win.title) if win and win != EditorInterface.get_base_control().get_window() else ""


static func _main_screen_name() -> String:
	var buttons = _main_screen_buttons.get_ref() if _main_screen_buttons else null
	if buttons == null:
		var found := EditorInterface.get_base_control().find_children("EditorMainScreenButtons", "", true, false)
		if found.is_empty():
			return ""
		buttons = found[0]
		_main_screen_buttons = weakref(buttons)
	for b in (buttons as Node).get_children():
		if b is Button and (b as Button).button_pressed:
			return b.atr((b as Button).text)
	return ""


func _control_place(c: Control) -> Callable:
	var ref := weakref(c)
	return func():
		var it = ref.get_ref()
		return it.get_global_rect() if it and it.is_visible_in_tree() else null


static func row_name(item: TreeItem) -> String:
	return in_a_step(item.get_text(_name_column(item)))


# A row whose first column is a tick box with the same words as the row beside it ("On" in Project Settings >
# Plugins) is named by its next column with words: those words name no row. A tick box whose words differ
# from row to row (the Monitors list, the glyph ranges of a font) is the row's name.
static func _name_column(item: TreeItem) -> int:
	if item.get_cell_mode(0) != TreeItem.CELL_MODE_CHECK or item.get_text(0) == "":
		return 0
	var beside := item.get_next() if item.get_next() else item.get_prev()
	if beside == null or beside.get_cell_mode(0) != TreeItem.CELL_MODE_CHECK or beside.get_text(0) != item.get_text(0):
		return 0
	for column in range(1, item.get_tree().columns):
		if item.get_text(column).strip_edges() != "":
			return column
	return 0


static func row_button_name(item: TreeItem, column: int, button: int) -> String:
	return in_a_step(item.get_button_tooltip_text(column, button).get_slice("\n", 0).get_slice(":", 0).strip_edges())


func _add_row_buttons(targets: Array, tree: Tree, item: TreeItem, row: String, win: Window) -> void:
	for column in tree.columns:
		for button in item.get_button_count(column):
			var name := row_button_name(item, column, button)
			if name == "" or name.length() > LONGEST_ICON_NAME or item.is_button_disabled(column, button) or row_buttons >= MOST_ROW_BUTTONS:
				continue
			var id := "button:%s on %s" % [name, row]
			var added := _add(targets, id, "the \"%s\" icon on the %s row" % [name, row], _row_button_place(tree, row, name), win, tree, true)
			if added:
				row_buttons += 1
				added.row = row
				added.press = _row_button_press(tree, row, name)


static func row_button_at(tree: Tree, row: String, name: String) -> Array:
	var item := tree.get_root()
	while item:
		if item.is_visible_in_tree() and row_name(item) == row:      # not a row of the same name under a folded parent
			for column in tree.columns:
				for button in item.get_button_count(column):
					if row_button_name(item, column, button) == name:
						return [item, column, button]
		item = item.get_next_in_tree()
	return []


func _row_button_press(tree: Tree, row: String, name: String) -> Callable:
	var ref := weakref(tree)
	return func() -> bool:
		var t = ref.get_ref()
		var at := row_button_at(t, row, name) if t and t.is_visible_in_tree() else []
		if at.is_empty() or (at[0] as TreeItem).is_button_disabled(at[1], at[2]):
			return false
		(t as Tree).button_clicked.emit(at[0], at[1], (at[0] as TreeItem).get_button_id(at[1], at[2]), MOUSE_BUTTON_LEFT)
		return true


func _row_button_place(tree: Tree, row: String, name: String) -> Callable:
	var ref := weakref(tree)
	return func():
		var t = ref.get_ref()
		if not t or not t.is_visible_in_tree():
			return null
		var at := row_button_at(t, row, name)
		if at.is_empty():
			return null
		var a: Rect2 = t.get_item_area_rect(at[0], at[1], at[2])
		return Rect2(t.get_global_rect().position + a.position, a.size)


const UNSAVED_MARK := "(*)"


# A row in a scrolling list is there even when the list has scrolled past it, or has no room to show it.
static func _scrolled_into_sight(row: Control) -> bool:
	var up := row.get_parent()
	while up and not (up is ScrollContainer) and not (up is Window):
		up = up.get_parent()
	return not (up is ScrollContainer) or (up as ScrollContainer).get_global_rect().has_point(row.get_global_rect().get_center())


# A Quick Load result shows the file's name, then its folder: the name is what a step calls it.
static func _result_name(result: Control) -> String:
	for label in result.find_children("*", "Label", true, false):
		if (label as Label).is_visible_in_tree() and (label as Label).text.strip_edges() != "":
			return in_a_step((label as Label).text.strip_edges())
	return ""


## What a row of a plain list is called: its text, without the mark Godot puts on a script with unsaved changes.
static func list_row_name(list: ItemList, index: int) -> String:
	return in_a_step(list.get_item_text(index).strip_edges().trim_suffix(UNSAVED_MARK).strip_edges())


static func list_row_at(list: ItemList, text: String) -> int:
	for index in list.item_count:
		if list_row_name(list, index) == text:
			return index
	return -1


static func _in_script_editor(list: ItemList) -> bool:
	var ancestor := list.get_parent()
	while ancestor and not (ancestor is Window):
		if ancestor is ScriptEditor:
			return true
		ancestor = ancestor.get_parent()
	return false


static func _row_shows(list: ItemList, index: int) -> bool:
	var row := list.get_item_rect(index)
	return row.position.y >= 0 and row.end.y <= list.size.y + 1


func _add_list_rows(targets: Array, list: ItemList, win: Window, first_wins := false) -> void:
	var told := 0
	for index in list.item_count:
		var text := list_row_name(list, index)
		var id := "item:" + text
		if told >= MOST_LIST_ROWS or text == "" or things.has(id) or list.is_item_disabled(index) or not list.is_item_selectable(index) or not _row_shows(list, index):
			continue
		var row := _add(targets, id, "\"%s\" in the list" % text, _list_row_place(list, text), win, list)
		row.press = _list_row_press(list, text)
		row.first_wins = first_wins
		told += 1


func _list_row_place(list: ItemList, text: String) -> Callable:
	var ref := weakref(list)
	return func():
		var shown_list = ref.get_ref()
		if not shown_list or not shown_list.is_visible_in_tree():
			return null
		var index := list_row_at(shown_list, text)
		if index == -1 or not _row_shows(shown_list, index):
			return null
		var row_rect: Rect2 = shown_list.get_item_rect(index)
		return Rect2(shown_list.get_global_rect().position + row_rect.position, row_rect.size)


func _list_row_press(list: ItemList, text: String) -> Callable:
	var ref := weakref(list)
	return func() -> bool:
		var shown_list = ref.get_ref()
		var index := list_row_at(shown_list, text) if shown_list and shown_list.is_visible_in_tree() else -1
		if index == -1:
			return false
		(shown_list as ItemList).select(index)
		(shown_list as ItemList).item_selected.emit(index)      # select() alone tells nobody: the list's owner hears a pick through this
		return true


func _row_place(tree: Tree, row: String) -> Callable:
	var ref := weakref(tree)
	return func():
		var t = ref.get_ref()
		if not t or not t.is_visible_in_tree():
			return null
		var item: TreeItem = t.get_root()
		while item:
			if row_name(item) == row:
				var a: Rect2 = t.get_item_area_rect(item)
				var at: Vector2 = t.get_global_rect().position + a.position
				return Rect2(at, Vector2(t.size.x, a.size.y))
			item = item.get_next_in_tree()
		return null
