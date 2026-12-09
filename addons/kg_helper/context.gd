@tool
extends EditorContextMenuPlugin

const L := preload("l10n.gd")
# "Ask the ghost about this" in one of Godot's right-click menus. Each slot names what was picked in
# its own way; asking is the helper's.

signal picked(kind: String, what: Dictionary)

var slot := 0
var icon: Texture2D
var script_path := ""


## The Inspector's right-click spot, or -1 in a Godot older than 4.7, which has none.
static func inspector_slot() -> int:
	if ClassDB.class_has_integer_constant("EditorContextMenuPlugin", "CONTEXT_SLOT_INSPECTOR_PROPERTY"):
		return ClassDB.class_get_integer_constant("EditorContextMenuPlugin", "CONTEXT_SLOT_INSPECTOR_PROPERTY")
	return -1


func _init(for_slot: int, ghost: Texture2D) -> void:
	slot = for_slot
	icon = ghost


func _popup_menu(paths: PackedStringArray) -> void:
	var open_script := EditorInterface.get_script_editor().get_current_script() if slot == CONTEXT_SLOT_SCRIPT_EDITOR_CODE else null
	script_path = open_script.resource_path if open_script else ""
	var entry := L.t("Ask the ghost about this")
	add_context_menu_item(entry, _chosen, icon)
	_to_the_top.call_deferred(entry)


# Godot puts a plugin's entry last, which in the Scene dock is right under Delete. Once the menu is built,
# the entry goes to the first row, and the line Godot drew above it goes under it.
func _to_the_top(entry: String) -> void:
	for found in EditorInterface.get_base_control().find_children("*", "PopupMenu", true, false):
		var menu := found as PopupMenu
		if not menu.visible or not menu.has_method("set_item_index"):
			continue
		var at := -1
		for row in menu.item_count:
			if menu.get_item_text(row) == entry:
				at = row
		if at <= 0:
			continue
		var alone: bool = at == menu.item_count - 1 and menu.is_item_separator(at - 1)
		menu.call("set_item_index", at, 0)        # by name: a Godot without it must still load this script
		if alone:
			menu.call("set_item_index", at, 1)


func _chosen(from) -> void:
	if slot == inspector_slot():
		var object = EditorInterface.get_inspector().get_edited_object()
		var property := str(from[0]) if from is Array and not from.is_empty() else str(from)
		picked.emit("property", {"property": property, "class": object.get_class() if object else ""})
		return
	match slot:
		CONTEXT_SLOT_SCENE_TREE:
			var nodes: Array = from if from is Array else [from]
			if not nodes.is_empty() and nodes[0] is Node:
				var node: Node = nodes[0]
				var root := EditorInterface.get_edited_scene_root()
				picked.emit("node", {"name": str(node.name), "type": node.get_class(), "path": str(root.get_path_to(node)) if root else str(node.name)})
		CONTEXT_SLOT_FILESYSTEM:
			var files: Array = Array(from) if from is PackedStringArray or from is Array else [str(from)]
			if not files.is_empty():
				picked.emit("file", {"path": str(files[0])})
		CONTEXT_SLOT_SCRIPT_EDITOR_CODE:
			if from is CodeEdit:
				var code := from as CodeEdit
				var lines := code.get_selected_text() if code.has_selection() else code.get_line(code.get_caret_line())
				picked.emit("code", {"path": script_path, "code": lines})
