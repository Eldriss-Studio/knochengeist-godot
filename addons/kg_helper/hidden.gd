@tool
extends RefCounted
# Where a walk step's thing is when it isn't on screen: in a closed menu, on a tab that isn't open,
# in a folded Inspector section. The walk rings the way in (the menu, the tab, the section) and he
# opens it himself; then the thing shows and the walk rings it. Each kind of hiding place is asked in
# turn; the first that knows the thing answers.

const Screen := preload("screen.gd")
const MENU := "menu"          # a closed menu's title: the way in
const SUBMENU := "submenu"
const ITEM := "item"          # an open menu's item: the step itself
const TAB := "tab"
const SECTION := "section"
const HEADER_HEIGHT := 28.0
const LINE := "line"
const LINE_ID := "item:line "
const FUNC_ID := "item:func "
# Tabs a step may still call by the name older Godots gave them. Godot 4.7 shows the Node dock as two
# tabs, Signals and Groups: a step that names the Node dock means the first.
const SINCE_RENAMED := {"node": "Signals"}

## { "kind": MENU | SUBMENU | ITEM | TAB | SECTION, "place": Callable giving its rect now (or null),
##   "name": what it's called, "menu": the PopupMenu, "item": the item's id and "index" its row for menu
##   steps, "native": the menu is in the Mac's own menu bar, where nothing can be drawn, "section": the
##   folded section }. Finding it changes nothing on screen: show() does, when it's rung.
static func way_in(id: String) -> Dictionary:
	var found := _menu(id)
	if found.is_empty():
		found = _code_line(id)
	if found.is_empty():
		found = _choice(id)
	if found.is_empty():
		found = _tab(id)
	if found.is_empty():
		found = _hiding(id)
	if found.is_empty():
		found = _section(id)
	return found


## Scrolls a thing into view in the scrolled list it's in (the Inspector), if it's out of sight.
static func into_view(thing: Control) -> void:
	var up := thing.get_parent()
	while up and not (up is ScrollContainer):
		up = up.get_parent()
	if up and not (up as Control).get_global_rect().encloses(thing.get_global_rect()):
		(up as ScrollContainer).ensure_control_visible(thing)


## Gets a way in ready to be rung: lights the menu item, or scrolls the section into view.
static func show(way: Dictionary) -> void:
	if way.get("kind") == ITEM:
		(way["menu"] as PopupMenu).set_focused_item(way["index"])      # lit up the way the keys would light it
		(way["menu"] as PopupMenu).scroll_to_item(way["index"])        # a long dropdown: brought into sight
	elif way.get("kind") == SUBMENU:
		(way["in"] as PopupMenu).set_focused_item(way["entry"])
		(way["in"] as PopupMenu).scroll_to_item(way["entry"])
	elif way.get("kind") == TAB and is_instance_valid(way.get("bar")):
		(way["bar"] as TabBar).ensure_tab_visible(way["index"])      # a narrow bar draws only some of its tabs, and a tab it doesn't draw has no place
	elif way.get("kind") == SECTION:
		into_view(way["section"])
	elif way.get("kind") == LINE and is_instance_valid(way.get("code")):
		(way["code"] as CodeEdit).set_line_as_center_visible(way["line"])


# "New Scene", "new scene." and "Open Scene..." / "Open Scene…" as Godot writes its menu items.
static func open_code() -> CodeEdit:
	var editor := EditorInterface.get_script_editor().get_current_editor()
	var code := editor.get_base_editor() as CodeEdit if editor else null
	return code if code and code.is_visible_in_tree() else null


static func names_code_line(id: String) -> bool:
	return id.begins_with(LINE_ID) or id.begins_with(FUNC_ID)


static func code_line_of(id: String, code: CodeEdit) -> int:
	if code == null:
		return -1
	if id.begins_with(LINE_ID):
		return _numbered_line(id.trim_prefix(LINE_ID).strip_edges(), code)
	if id.begins_with(FUNC_ID):
		return _line_where_starts(id.trim_prefix(FUNC_ID).strip_edges(), code)
	return -1


static func _numbered_line(number: String, code: CodeEdit) -> int:
	var line := int(number) - 1 if number.is_valid_int() else -1
	return line if line >= 0 and line < code.get_line_count() else -1


static func _line_where_starts(function: String, code: CodeEdit) -> int:
	var bare_name := RegEx.create_from_string("\\W").sub(function, "", true)      # only the letters of a name ever reach the pattern below
	var declaration := RegEx.create_from_string("^\\s*(static\\s+)?func\\s+%s\\s*\\(" % bare_name)
	for line in code.get_line_count():
		if declaration.search(code.get_line(line)):
			return line
	return -1


static func _code_line(id: String) -> Dictionary:
	var code := open_code()
	var line := code_line_of(id, code)
	if line == -1:
		return {}
	var caret_there := func() -> bool: return is_instance_valid(code) and code.get_caret_line() == line
	return {"kind": LINE, "code": code, "line": line, "place": _line_place(code, line), "done": caret_there, "called": "line %d of the script" % (line + 1)}


static func _line_place(code: CodeEdit, line: int) -> Callable:
	var ref := weakref(code)
	return func():
		var code_box = ref.get_ref()
		if not code_box or not code_box.is_visible_in_tree() or line >= code_box.get_line_count():
			return null
		var line_start: Rect2i = code_box.get_rect_at_line_column(line, 0)
		if line_start.position.y < 0:
			return null
		return Rect2(code_box.get_global_rect().position + Vector2(0, line_start.position.y), Vector2(code_box.size.x, code_box.get_line_height()))


static func _same(a: String, b: String) -> bool:
	return _without_dots(a) == _without_dots(b)


# "Load..." and "Load" are one name: a menu marks a choice that opens a window with dots a step rarely writes.
static func _without_dots(name: String) -> String:
	return Screen.in_a_step(name).to_lower().strip_edges().rstrip(".… ")


# "menu:Scene > New Scene": the menu bar's Scene menu, and its New Scene item.
static func _menu(id: String) -> Dictionary:
	if not id.begins_with("menu:") or not id.contains(">"):
		return {}
	var path := id.trim_prefix("menu:")
	var menu_name := path.get_slice(">", 0).strip_edges()
	var rest := path.substr(path.find(">") + 1).strip_edges()
	for found in EditorInterface.get_base_control().find_children("*", "MenuBar", true, false):
		var bar := found as MenuBar
		for i in bar.get_menu_count():
			if not _same(bar.get_menu_title(i), menu_name):
				continue
			var top := bar.get_menu_popup(i)
			var stops := _menu_path(top, rest)
			if stops.is_empty():
				continue
			var last := stops[-1]["menu"] as PopupMenu
			var index: int = stops[-1]["index"]
			var way := {"menu": last, "item": last.get_item_id(index), "index": index, "name": bar.get_menu_title(i), "native": bar.is_native_menu(),
				"path": " > ".join(stops.map(func(stop): return (stop["menu"] as PopupMenu).get_item_text(stop["index"])))}
			if not top.visible:
				return way.merged({"kind": MENU, "place": _title_place(bar, i)})
			if last.visible:
				var opens := last.get_item_submenu_node(index)
				if opens:
					# an entry that opens a menu is never "pressed": the step is done when its menu shows
					var shown := weakref(opens)
					way = way.merged({"done": func(): return shown.get_ref() != null and (shown.get_ref() as PopupMenu).visible, "called": "the \"%s\" menu" % last.get_item_text(index)})
				return way.merged({"kind": ITEM, "name": last.get_item_text(index), "place": _menu_place(last)})
			for at in range(stops.size() - 2, -1, -1):
				var open := stops[at]["menu"] as PopupMenu
				if open.visible:
					var next := weakref(stops[at + 1]["menu"])
					return way.merged({"kind": SUBMENU, "in": open, "entry": stops[at]["index"], "name": open.get_item_text(stops[at]["index"]), "place": _menu_place(open),
						"opened": func(): return next.get_ref() != null and (next.get_ref() as PopupMenu).visible}, true)
	return {}


# The menus to go through from a menu bar's menu to the item named, each with the row to pick in it:
# [{ "menu": PopupMenu, "index": row }]. The whole name is tried as an item first, so an item whose own
# text holds a ">" is still found.
static func _menu_path(menu: PopupMenu, named: String) -> Array:
	for j in menu.item_count:
		if not menu.is_item_separator(j) and _same(menu.get_item_text(j), named):
			return [{"menu": menu, "index": j}]
	if not named.contains(">"):
		return []
	var entry := named.get_slice(">", 0).strip_edges()
	var after := named.substr(named.find(">") + 1).strip_edges()
	for j in menu.item_count:
		var sub := menu.get_item_submenu_node(j)
		if sub == null or menu.is_item_disabled(j) or not _same(menu.get_item_text(j), entry):
			continue
		var deeper := _menu_path(sub, after)
		if not deeper.is_empty():
			return [{"menu": menu, "index": j}] + deeper
	return []


# A choice in a menu that's open now, outside the menu bar: a shape in the Mesh property's dropdown, an
# entry in a right-click menu. A step can't know what kind of thing a dropdown's choice is, so its name
# decides ("item:CapsuleMesh", "button:CapsuleMesh"), and a step may say "New CapsuleMesh" where the
# dropdown says "CapsuleMesh" under a "New" heading. An entry that only opens another menu is no choice.
static func _choice(id: String) -> Dictionary:
	var kind := id.get_slice(":", 0)
	if kind in ["prop", "row", "field", "tab", "section"]:
		return {}
	var named := id.substr(id.rfind(">") + 1) if kind == "menu" else id.substr(id.find(":") + 1)
	for wanted in [named, _without_new(named)]:
		for found in Screen.open_menus():
			var popup := found as PopupMenu
			for j in popup.item_count:
				if popup.is_item_separator(j) or popup.is_item_disabled(j) or popup.get_item_submenu_node(j) != null or not _same(popup.get_item_text(j), wanted):
					continue
				return {"kind": ITEM, "choice": true, "menu": popup, "item": popup.get_item_id(j), "index": j, "name": popup.get_item_text(j), "place": _menu_place(popup)}
	return {}


static func _without_new(name: String) -> String:
	var tidy := name.strip_edges()
	return tidy.substr(4) if tidy.to_lower().begins_with("new ") else tidy


# Where an open menu is, as the editor's window sees it: a menu that is a window of its own says where
# it is on the whole screen.
static func _menu_place(popup: PopupMenu) -> Callable:
	var ref := weakref(popup)
	return func():
		var p := ref.get_ref() as PopupMenu
		if p == null or not p.visible:
			return null
		var at := Vector2(p.position)
		if not p.is_embedded():
			at -= Vector2(EditorInterface.get_base_control().get_window().position)
		return Rect2(at, p.size)


# The menu bar draws its titles itself and has no rect for them: each is its text plus its box's
# margins wide, with the bar's gap between them.
static func _title_place(bar: MenuBar, index: int) -> Callable:
	var ref := weakref(bar)
	return func():
		var b := ref.get_ref() as MenuBar
		if b == null or not b.is_visible_in_tree():
			return null
		var font := b.get_theme_font("font")
		var size := b.get_theme_font_size("font_size")
		var box := b.get_theme_stylebox("normal")
		var gap := b.get_theme_constant("h_separation")
		var x := 0.0
		var wide := 0.0
		for i in index + 1:
			wide = font.get_string_size(b.get_menu_title(i), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
			if i < index:
				x += wide + gap
		return Rect2(b.get_global_rect().position + Vector2(x, 0), Vector2(wide, b.size.y))


# "tab:Output": a tab on screen with that name.
static func _tab(id: String) -> Dictionary:
	if not id.begins_with("tab:"):
		return {}
	var wanted := id.trim_prefix("tab:")
	var bars := EditorInterface.get_base_control().find_children("*", "TabBar", true, false)
	for named in [wanted, str(SINCE_RENAMED.get(wanted.to_lower().strip_edges(), ""))]:     # as the step names it first
		if named == "":
			continue
		for found in bars:
			var bar := found as TabBar
			if bar.is_visible_in_tree():
				for i in bar.tab_count:
					if _same(bar.get_tab_title(i), named):
						return {"kind": TAB, "name": bar.get_tab_title(i), "bar": bar, "index": i, "place": _tab_place(bar, i)}
	return {}


static func _tab_place(bar: TabBar, index: int) -> Callable:
	var ref := weakref(bar)
	return func():
		var b := ref.get_ref() as TabBar
		if b == null or not b.is_visible_in_tree() or index >= b.tab_count:
			return null
		var r := b.get_tab_rect(index)
		return Rect2(b.get_global_rect().position + r.position, r.size)


# Any other step: the thing somewhere in the editor, shown or not, and what keeps it out of sight.
static func _hiding(id: String) -> Dictionary:
	var thing := _thing(id)
	if thing == null:
		return {}
	var closed_page: Control = null
	var folded_section: Control = null
	var up := thing as Node
	while up and up != EditorInterface.get_base_control():
		if _is_closed_page(up):
			closed_page = up          # the outermost one wins: it's the one he can open now
		if up != thing and _is_folded_section(up):
			folded_section = up
		up = up.get_parent()
	if closed_page:
		var tabs := closed_page.get_parent() as TabContainer
		var index := tabs.get_tab_idx_from_control(closed_page)
		return {"kind": TAB, "name": tabs.get_tab_title(index), "bar": tabs.get_tab_bar(), "index": index, "place": _tab_place(tabs.get_tab_bar(), index)}
	if folded_section:
		var ref := weakref(folded_section)
		return {"kind": SECTION, "name": folded_section.tooltip_text, "section": folded_section, "place": func():
			var s := ref.get_ref() as Control
			return s.get_global_rect() if s and s.is_visible_in_tree() else null}
	return {}


# A tab's page that isn't the open one, on a tab bar he can see.
static func _is_closed_page(node: Node) -> bool:
	var parent := node.get_parent()
	return parent is TabContainer and node is Control and not (node as Control).visible and (parent as Control).is_visible_in_tree()


static func _section(id: String) -> Dictionary:
	if not id.begins_with("section:"):
		return {}
	var section := _thing(id)
	if section == null or not section.is_visible_in_tree():
		return {}
	var ref := weakref(section)
	return {"kind": SECTION, "name": section.tooltip_text, "section": section, "is_the_step": true, "place": func():
		var s := ref.get_ref() as Control
		return header_of(s) if s and s.is_visible_in_tree() else null}


## The strip at the top of an Inspector section that he clicks to open or fold it.
static func header_of(section: Control) -> Rect2:
	var whole := section.get_global_rect()
	return Rect2(whole.position, Vector2(whole.size.x, minf(whole.size.y, HEADER_HEIGHT * EditorInterface.get_editor_scale())))


static func is_open(section: Control) -> bool:
	return (section.call("get_vbox") as Control).visible


# An Inspector section he can see, folded shut (its section name is in its tooltip).
static func _is_folded_section(node: Node) -> bool:
	return node.get_class() == "EditorInspectorSection" and not is_open(node) and (node as Control).is_visible_in_tree()


# The control a step's id names, among every control in the editor's own window (not its dialogs
# or menus, each a window of its own): named as screen.gd names what's on screen.
static func _thing(id: String) -> Control:
	var kind := id.get_slice(":", 0)
	var name := id.substr(kind.length() + 1)
	var all: Array = []
	var slider: Control = null
	var out_of_sight: Control = null
	_every(EditorInterface.get_base_control(), all)
	for c in all:
		match kind:
			"button":
				if c is BaseButton and not (c as BaseButton).disabled and _same(Screen.button_name(c), name):
					return c
			"field":
				if Screen.is_box(c) and Screen.can_be_changed(c) and _same(Screen.box_name(c), name):
					if not (c is Slider):
						return c
					slider = slider if slider else c      # the box he types in wins over a slider of the same name
			"prop":
				if c is EditorProperty and str((c as EditorProperty).get_edited_property()) == name:
					return c
			"section":
				if c.get_class() == "EditorInspectorSection" and _same(c.tooltip_text, name):
					if (c as Control).is_visible_in_tree():
						return c
					out_of_sight = out_of_sight if out_of_sight else c      # the one he can see wins over one of the same name in a folded section
	return slider if slider else out_of_sight


static func _every(node: Node, into: Array) -> void:
	for child in node.get_children(true):
		if child is Window:
			continue
		if child is Control:
			into.append(child)
		_every(child, into)
