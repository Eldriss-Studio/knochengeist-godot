@tool
extends Control
## A box with a name tag around one node of the open scene, over the 2D or 3D view, while an answer names it.

const Screen := preload("screen.gd")
const Bubble := preload("bubble.gd")
const BARE := 48.0          # the box of a node with no shape of its own: a bare Node3D, a Marker2D
const ROOM := 4.0           # between the node and the line

var named := ""
var found: Node                      # the node it marks, looked up once: walking a big scene every frame would slow the editor
var while_shown := func() -> bool: return true      # the box belongs to an answer on the card, and goes when that answer does
var tag: Label
var s := 1.0


func _init() -> void:
	name = "KgMark"
	s = EditorInterface.get_editor_scale()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	tag = Label.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_color_override("font_color", Bubble.BONE)
	tag.add_theme_font_size_override("font_size", int(14 * s))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Bubble.OXBLOOD
	plate.content_margin_left = 6 * s
	plate.content_margin_right = 6 * s
	plate.content_margin_top = 1 * s
	plate.content_margin_bottom = 1 * s
	tag.add_theme_stylebox_override("normal", plate)
	add_child(tag)
	set_process(false)


## Marks the node of the open scene that the Scene dock calls `node_name`, for as long as it is there to see.
func show_on(node_name: String) -> void:
	named = node_name
	found = _node() if named != "" else null
	if found == null:
		named = ""
	set_process(named != "")
	_follow()


func clear() -> void:
	show_on("")


func _process(_delta: float) -> void:
	_follow()


# The node moves, the camera moves, he switches to the Script screen: the box goes where the node is now.
# The node is deleted or renamed, another scene is opened, the answer leaves the card: the box is over.
func _follow() -> void:
	if named != "" and not (_still_there() and while_shown.call()):
		named = ""
		found = null
		set_process(false)
	var around: Variant = _where(found) if named != "" else null
	visible = around != null
	if around == null:
		return
	global_position = (around as Rect2).position
	size = (around as Rect2).size
	tag.text = named
	tag.reset_size()
	tag.position = Vector2(0, -tag.size.y) if global_position.y - tag.size.y >= _view_of(found).position.y else Vector2.ZERO
	queue_redraw()


func _still_there() -> bool:
	var root := EditorInterface.get_edited_scene_root()
	return is_instance_valid(found) and found.is_inside_tree() and root != null and (found == root or root.is_ancestor_of(found)) and Screen.in_a_step(str(found.name)) == named


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow(1.5 * s), Bubble.BONE, false, 1.0 * s)      # a light edge, so the red line reads over a dark scene too
	draw_rect(Rect2(Vector2.ZERO, size), Bubble.OXBLOOD, false, 2.0 * s)


# The first node in the Scene dock's order with that name: the row the pointer would ring.
func _node() -> Node:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return null
	var waiting: Array[Node] = [root]
	while not waiting.is_empty():
		var node: Node = waiting.pop_back()
		if Screen.in_a_step(str(node.name)) == named:
			return node
		if node.owner == root or node == root:
			var below := node.get_children()
			below.reverse()
			waiting.append_array(below)
	return null


# Where the node is drawn, in the editor window, or null when he can't see it there.
func _where(node: Node) -> Variant:
	var view := _view_of(node)
	var corners := _in_3d(node as Node3D) if node is Node3D else _in_2d(node as CanvasItem) if node is CanvasItem else PackedVector2Array()
	if corners.is_empty() or view.size == Vector2.ZERO:
		return null
	var around := Rect2(corners[0], Vector2.ZERO)
	for corner in corners:
		around = around.expand(corner)
	if around.size.length() < 2.0:
		around = around.grow(BARE * s * 0.5)
	around = around.grow(ROOM * s)
	return around.intersection(view) if around.intersects(view) else null


# The part of the editor window that shows the node's kind of view, or an empty rectangle when it isn't showing.
func _view_of(node: Node) -> Rect2:
	var holder := _holder(node)
	return holder.get_global_rect() if holder and holder.is_visible_in_tree() else Rect2()


func _holder(node: Node) -> Control:
	if node is Node3D:
		return EditorInterface.get_editor_viewport_3d(0).get_parent() as Control
	if node is CanvasItem:
		return EditorInterface.get_editor_viewport_2d().get_parent() as Control
	return null


# The node and what is drawn under it: a body's mesh, sprite or shape is a child, and that is what he sees.
func _with_all_below(node: Node) -> Array[Node]:
	var all: Array[Node] = [node]
	all.append_array(node.find_children("*", "", true, false))
	return all


func _in_3d(node: Node3D) -> PackedVector2Array:
	var view := EditorInterface.get_editor_viewport_3d(0)
	var holder := _holder(node)
	var camera := view.get_camera_3d()
	if holder == null or camera == null:
		return PackedVector2Array()
	var spots: Array[Vector3] = []
	for part in _with_all_below(node):
		var shape := part as VisualInstance3D
		if shape and shape.visible and shape.get_aabb().size != Vector3.ZERO:
			for i in 8:
				spots.append(shape.global_transform * shape.get_aabb().get_endpoint(i))
	if spots.is_empty():
		spots.append(node.global_position)
	var corners := PackedVector2Array()
	for spot in spots:
		if not camera.is_position_behind(spot):       # a wall he stands close to still has corners in front of him
			corners.append(holder.global_position + camera.unproject_position(spot) * holder.size / Vector2(view.size))
	return corners


func _in_2d(node: CanvasItem) -> PackedVector2Array:
	var view := EditorInterface.get_editor_viewport_2d()
	var holder := _holder(node)
	if holder == null:
		return PackedVector2Array()
	var corners := PackedVector2Array()
	for part in _with_all_below(node):
		var drawn := part as CanvasItem
		var own := Rect2()
		if drawn is Control:
			own = Rect2(Vector2.ZERO, (drawn as Control).size)
		elif drawn and drawn.has_method("get_rect"):
			own = drawn.call("get_rect")
		if drawn == null or not drawn.visible or (own.size == Vector2.ZERO and drawn != node):
			continue
		var onto := view.global_canvas_transform * drawn.get_global_transform()
		for corner in [own.position, Vector2(own.end.x, own.position.y), own.end, Vector2(own.position.x, own.end.y)]:
			corners.append(holder.global_position + onto * corner * holder.size / Vector2(view.size))
	return corners
