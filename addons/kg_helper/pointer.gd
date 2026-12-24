@tool
extends Control
# The ghost that shows where to click (#44). It flies from his mouse to the thing in an arc, an
# inked ring draws itself around the thing like a pen stroke, and a small label names the action.
# It follows the thing if the layout moves, and stays until he clicks the thing, presses Esc, or
# half a minute passes. Other clicks don't end it, so a misclick doesn't lose the hint. It never
# takes a click itself, except on the hello's words, which close the hello. Colors are Knochengeist's own (identity/README.md), so it can't be mistaken
# for a part of Godot.

## clicked: he clicked the thing (by_key: with Enter or Space). cancelled: he pressed Esc. Neither: the
## thing went away, or time ran out.
signal finished(clicked: bool, cancelled: bool, gave_up: bool, by_key: bool)

const Bubble := preload("bubble.gd")
const Screen := preload("screen.gd")
const CANDLE := Color("e3b44a")
const INK := Color("1c221d")
const RING_S := 0.45            # the ring's pen stroke
const PULSE_S := 0.9            # each of the two pulses after it
const LIST_UNDER_A_BOX := 60.0   # how far under a box a list still counts as its own
const LONGEST_S := 30.0
const LIVE_POLITE := 1           # AccessibilityServer's in Godot 4.7, DisplayServer's in 4.6: the same value
var longest_s := float(OS.get_environment("KG_HELPER_RING_S")) if OS.get_environment("KG_HELPER_RING_S") != "" else LONGEST_S

var ghost: Texture2D
var where := Callable()         # gives the thing's rect on screen now, or null once it's gone
var list_of: Control             # the list beside the ringed thing, found once for each thing
var list_found_for := 0
var greets := false               # the hello: it rings the ghost without taking the keyboard, and a click on its words closes it
var stays := false               # a text field: clicking it doesn't end the hint (he still has to type)
var s := 1.0                    # the editor's scale
var t := 0.0
var start := Vector2.ZERO
var fly_s := 0.8
var bubble: Control
var ring_box: Control            # where the ring is, as a control: what a screen reader (or a test) can find
var target: WeakRef
var press := Callable()
var row := ""
var handed := false
var crowded := false
var key_button: WeakRef           # a ringed property's own button (its slot, its list of choices): Enter presses it
var ring_a := PackedVector2Array()
var ring_b := PackedVector2Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	s = EditorInterface.get_editor_scale()
	bubble = Bubble.new()
	bubble.visible = false
	bubble.words.set("accessibility_live", LIVE_POLITE)
	add_child(bubble)
	if greets:
		for takes_clicks in [bubble, bubble.words]:
			takes_clicks.mouse_filter = Control.MOUSE_FILTER_STOP
			takes_clicks.gui_input.connect(func(event: InputEvent):
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					stop(true))
	ring_box = Control.new()
	ring_box.name = "GhostRing"
	ring_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring_box.visible = false
	add_child(ring_box)


## Points at whatever `place` finds, saying `text` beside it.
func point(place: Callable, text: String, thing: Control = null, in_row := "", own_press := Callable()) -> void:
	_let_go()
	where = place
	target = weakref(thing) if thing else null
	row = in_row
	press = own_press
	handed = false
	t = 0.0
	start = get_local_mouse_position()
	var r = _rect()
	if r == null:
		return
	var rect: Rect2 = r
	fly_s = clampf(start.distance_to(_rest(rect)) / (800.0 * s), 0.6, 1.4)
	if preload("brain.gd").less_motion():
		fly_s = 0.01                  # appears where it points instead of flying there
	ring_a = _ring(1)
	ring_b = _ring(2)
	bubble.say(text, 230.0)
	bubble.show_part(0.0)
	bubble.visible = false
	ring_box.visible = false
	visible = true
	queue_redraw()


func stop(clicked := false, cancelled := false, gave_up := false, by_key := false) -> void:
	if not visible:
		return
	visible = false
	_label_home()
	_let_go()
	finished.emit(clicked, cancelled, gave_up, by_key)


func _ringed() -> Control:
	return target.get_ref() as Control if target else null


func _let_go() -> void:
	var thing := _ringed()
	if thing is BaseButton and (thing as BaseButton).pressed.is_connected(_pressed):
		(thing as BaseButton).pressed.disconnect(_pressed)
	var button := key_button.get_ref() as BaseButton if key_button else null
	if button and button.pressed.is_connected(_pressed):
		button.pressed.disconnect(_pressed)
	key_button = null


# A button pressed while it's ringed: by a click it already ended in _input, so this is a key.
func _pressed() -> void:
	stop(true, false, false, true)


# Gives the ringed thing the keyboard, so a screen reader names it and Enter or Space does the step.
func _hand_keyboard() -> void:
	handed = true
	var thing := _ringed()
	if thing == null or not thing.is_visible_in_tree():
		return
	if greets:
		_hear_press(thing as BaseButton)
		return
	if get_viewport().gui_get_focus_owner() is TextEdit:
		return                    # he's writing code: a Space or Enter there mustn't press what's ringed
	if thing.get_window() != get_window():
		thing.get_window().grab_focus()
	if thing is Tree:
		var item := (thing as Tree).get_root()
		while item and Screen.row_name(item) != row:
			item = item.get_next_in_tree()
		thing.grab_focus()
		if item:
			item.select(0)
			(thing as Tree).scroll_to_item(item)
		return
	if _pressed_from_anywhere(thing):
		return
	var takes := thing
	if not thing.focus_mode in [Control.FOCUS_ALL, Control.FOCUS_CLICK]:      # an Inspector property (no keyboard of its own, or only for a screen reader): its own editor takes the keys
		for c in thing.find_children("*", "Control", true, false):
			if (c as Control).focus_mode == Control.FOCUS_ALL and (c as Control).is_visible_in_tree():
				takes = c
				break
		if takes is BaseButton:                         # Enter presses it (the slot opens its list), and that is the step
			key_button = weakref(takes)
			_hear_press(takes as BaseButton)
	if takes.focus_mode in [Control.FOCUS_ALL, Control.FOCUS_CLICK]:      # any other control takes no keyboard focus, and Godot warns when asked
		takes.grab_focus()
	if thing is BaseButton:
		_hear_press(thing as BaseButton)


# Once: the keyboard can be handed to the same ringed button again (rung twice in a row), and Godot errors
# on a second connection.
func _hear_press(button: BaseButton) -> void:
	if not button.pressed.is_connected(_pressed):
		button.pressed.connect(_pressed)


func _rect():
	if not where.is_valid():
		return null
	var r = where.call()
	if r == null:
		return null
	return Rect2((r as Rect2).position - get_global_rect().position, (r as Rect2).size)


# Where the ghost settles: just below and to the right of the thing, leaning in; above or to the
# left instead when that would put it outside the window (a button at the bottom of a dialog).
func _rest(rect: Rect2) -> Vector2:
	var off := Vector2(20, 24) * s
	var room := 28.0 * s
	var at := rect.end + off
	if at.y + room > size.y:
		at.y = rect.position.y - off.y
	if at.x + room > size.x:
		at.x = rect.position.x - off.x
	return at.clamp(Vector2(room, room), size - Vector2(room, room))


# Where the label goes: beside the ghost when that is free, else on the first side of the thing where it
# stays inside the window and off the thing, the ghost and the list the thing belongs to.
func _card_at(rect: Rect2, rest: Vector2) -> Vector2:
	var gap := 26.0 * s
	var edge := 8.0 * s
	var room := Rect2(Vector2(edge, edge), size - Vector2(edge, edge) * 2.0)
	var keep_clear: Array[Rect2] = [rect.grow(10 * s), Rect2(rest - Vector2(gap, gap), Vector2(gap, gap) * 2.0)]
	var list := _list_of_the_thing()
	if list.has_area():
		keep_clear.append(list)
	crowded = false
	var across := clampf(rect.position.x, edge, maxf(edge, size.x - bubble.size.x - edge))
	var spots: Array[Vector2] = [
		rest + Vector2(gap, -6 * s),
		Vector2(rest.x - gap - bubble.size.x, rest.y - 6 * s),
		Vector2(across, rect.position.y - 10 * s - edge - bubble.size.y),
		Vector2(rect.position.x - 10 * s - edge - bubble.size.x, rect.position.y),
		Vector2(rect.end.x + 10 * s + edge, rect.position.y),
		Vector2(across, rect.end.y + 10 * s + edge),
	]
	if list.has_area():
		spots.append(Vector2(list.end.x + edge, rect.position.y))
		spots.append(Vector2(list.position.x - edge - bubble.size.x, rect.position.y))
		spots.append(Vector2(across, list.position.y - edge - bubble.size.y))
		spots.append(Vector2(across, list.end.y + edge))
	for spot in spots:
		var box := Rect2(spot, bubble.size)
		if room.encloses(box) and not keep_clear.any(func(kept: Rect2): return kept.intersects(box)):
			return spot
	if list.has_area() and list.size.y > bubble.size.y * 2.0:
		var last_rows := Vector2(across, minf(list.end.y, size.y - edge) - bubble.size.y)      # no side is free: over the list's last rows, not the ones he reads first
		if not Rect2(last_rows, bubble.size).intersects(rect.grow(10 * s)):
			return last_rows
	crowded = true
	return _card_at_when_crowded(rect, rest)


# A dialog with no room for the label: the first place beside the dialog, in the editor's window, where the
# whole label fits. A dialog covers nothing outside its own box, so the label is whole there. Nothing when
# this is the editor's own window, or when the editor has no room beside the dialog either.
func _beside_the_dialog() -> Variant:
	var dialog := get_window()
	var host := EditorInterface.get_base_control()
	if dialog == host.get_window():
		return null
	var edge := 8.0 * s
	var title := float(dialog.get_theme_constant("title_height")) if dialog.is_embedded() and not dialog.borderless else 0.0
	var at := Vector2(dialog.position) - (Vector2.ZERO if dialog.is_embedded() else Vector2(host.get_window().position))
	var box := Rect2(at - Vector2(0, title), Vector2(dialog.size) + Vector2(0, title)).grow(edge)
	var room := host.get_global_rect().grow(-edge)
	var across := clampf(box.get_center().x - bubble.size.x / 2.0, room.position.x, maxf(room.position.x, room.end.x - bubble.size.x))
	var down := clampf(box.position.y, room.position.y, maxf(room.position.y, room.end.y - bubble.size.y))
	for spot: Vector2 in [Vector2(across, box.position.y - bubble.size.y), Vector2(across, box.end.y), Vector2(box.position.x - bubble.size.x, down), Vector2(box.end.x, down)]:
		if room.encloses(Rect2(spot, bubble.size)):
			return spot
	return null


func _label_to_editor(at: Vector2) -> void:
	var host := EditorInterface.get_base_control()
	if bubble.get_parent() != host:
		remove_child(bubble)
		host.add_child(bubble)
	bubble.global_position = at


func _label_home() -> void:
	if bubble.get_parent() == self:
		return
	bubble.get_parent().remove_child(bubble)
	add_child(bubble)
	bubble.visible = false


# The dialog closes and takes this overlay with it: a label drawn in the editor's window must not outlive it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(bubble) and bubble.get_parent() != self:
		bubble.queue_free()


# No side is free: beside the ghost, off the thing and the ghost, and over a neighbour if it must be.
func _card_at_when_crowded(rect: Rect2, rest: Vector2) -> Vector2:
	var gap := 26.0 * s
	var edge := 8.0 * s
	var at := rest + Vector2(gap, -6 * s)
	if at.x + bubble.size.x + edge > size.x:
		at.x = rest.x - gap - bubble.size.x
	at = at.clamp(Vector2(edge, edge), (size - bubble.size - Vector2(edge, edge)).max(Vector2(edge, edge)))
	var keep_clear := rect.grow(10 * s).merge(Rect2(rest - Vector2(gap, gap), Vector2(gap, gap) * 2.0))
	if Rect2(at, bubble.size).intersects(keep_clear):
		var above := keep_clear.position.y - bubble.size.y - edge
		at.y = above if above >= edge else minf(keep_clear.end.y + edge, size.y - bubble.size.y - edge)
	return at


# The list he reads next to the ringed thing: the one a ringed row is in, or the one right under a ringed
# box (the matches under a search box). No area when the thing has none.
func _list_of_the_thing() -> Rect2:
	var thing := _ringed()
	if thing == null:
		return Rect2()
	if thing.get_instance_id() != list_found_for or not is_instance_valid(list_of):
		list_found_for = thing.get_instance_id()
		list_of = _find_list_of(thing)
	var list := list_of
	if list == null:
		return Rect2()
	return Rect2(list.get_global_rect().position - get_global_rect().position, list.get_global_rect().size)


func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	var r = _rect()
	if r == null:
		stop()
		return
	if t > longest_s:
		stop(false, false, true)
		return
	var landed := t - fly_s
	ring_box.visible = landed > 0.0
	if landed > 0.0 and not handed:
		_hand_keyboard()
	if landed > 0.0:
		ring_box.position = (r as Rect2).position
		ring_box.size = (r as Rect2).size
		var rest := _rest(r)
		var in_window := _card_at(r, rest)
		var beside: Variant = _beside_the_dialog() if crowded else null
		if beside == null:
			_label_home()
			bubble.position = in_window
		else:
			_label_to_editor(beside)
		bubble.visible = true
		bubble.show_part(1.0)
	queue_redraw()


# An Inspector section: Godot gives it no keyboard focus, and the first thing inside it that takes focus
# is another step's. The ring's own press opens it, wherever the keyboard is.
func _pressed_from_anywhere(thing: Control) -> bool:
	return press.is_valid() and not thing.focus_mode in [Control.FOCUS_ALL, Control.FOCUS_CLICK]


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		stop(false, true)
	elif handed and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_select")) and not stays and not (_ringed() is BaseButton):
		# a row or a property: Enter does the step and goes no further, so a dialog's list
		# doesn't make the thing before the walk's own Create step
		var has := get_viewport().gui_get_focus_owner()
		var thing := _ringed()
		if key_button and has == key_button.get_ref():
			return                    # the property's own button: the key presses it, and its press does the step
		var typing := has is LineEdit or has is TextEdit
		if thing and ((has and (has == thing or thing.is_ancestor_of(has))) or (_pressed_from_anywhere(thing) and not typing)):
			get_viewport().set_input_as_handled()
			if press.is_valid() and not press.call():
				stop()
				return
			stop(true, false, false, true)
	elif event is InputEventMouseButton and event.pressed and where.is_valid():
		var r = where.call()
		# position, not global_position: a dialog drawn inside the editor's window (single-window mode)
		# gets the click moved into its own corner, and only position is moved
		if r != null and (r as Rect2).has_point(event.position) and not stays:
			stop(true)


func _draw() -> void:
	var r = _rect()
	if r == null:
		return
	var rect: Rect2 = r
	var rest := _rest(rect)
	var u := clampf(t / fly_s, 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	# the flight: an arc from his mouse, lifted in the middle, the ghost a little bigger mid-flight
	var mid := (start + rest) * 0.5 - Vector2(0, minf(start.distance_to(rest) * 0.2, 80.0 * s))
	var at := start.lerp(mid, u).lerp(mid.lerp(rest, u), u)
	var landed := t - fly_s
	if landed > 0.0:
		var ring := rect.grow(6 * s)
		_stroke(ring, ring_a, clampf(landed / RING_S, 0.0, 1.0), 1.0)
		_stroke(ring, ring_b, clampf((landed - RING_S * 0.6) / RING_S, 0.0, 1.0), 0.7)
		for i in 2:
			var p := (landed - RING_S * 1.6 - i * PULSE_S) / PULSE_S
			if p > 0.0 and p < 1.0:
				var e := 1.0 - pow(1.0 - p, 3.0)
				draw_rect(ring.grow(18 * s * e), Color(CANDLE, 0.6 * (1.0 - e)), false, 2.0 * s)
	if ghost:
		var big := 44.0 * s * (1.0 + 0.3 * sin(u * PI))
		var lean := lerpf(-0.75, -0.3, u) + (sin(landed * 2.2) * 0.04 if landed > 0.0 else 0.0)
		var bob := Vector2(0, sin(landed * 2.2) * 2.0 * s) if landed > 0.0 else Vector2.ZERO
		draw_set_transform(at + bob, lean, Vector2.ONE)
		draw_texture_rect(ghost, Rect2(-Vector2(big, big) * 0.5, Vector2(big, big)), false, Color(1, 1, 1, clampf(t / 0.15, 0.0, 1.0)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# A hand-drawn pass around a rect: points on its outline, each pushed a little off, as unit
# offsets so the ring can follow the rect when it moves. `seed` makes each pass its own.
func _ring(seed: int) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919
	var pts := PackedVector2Array()
	var n := 44
	var from := rng.randf() * 0.1
	for i in n + 4:                        # a little past the start, like a pen overshooting
		var a := (from + float(i) / n) * TAU
		pts.append(Vector2(cos(a), sin(a)) * (1.0 + rng.randf_range(-0.05, 0.05)))
	return pts


func _stroke(ring: Rect2, unit: PackedVector2Array, shown: float, alpha: float) -> void:
	var count := int(unit.size() * shown)
	if count < 2:
		return
	var c := ring.get_center()
	var half := ring.size * 0.5
	var pts := PackedVector2Array()
	for i in count:
		# a squared-off circle: hugs a small button without swallowing its neighbours
		var d := unit[i]
		var k := pow(pow(absf(d.x), 4.0) + pow(absf(d.y), 4.0), -0.25) * d.length()
		pts.append(c + Vector2(d.x / d.length() * half.x, d.y / d.length() * half.y) * k)
	draw_polyline(pts, Color(INK, 0.55 * alpha), 6.0 * s, true)
	draw_polyline(pts, Color(CANDLE, alpha), 3.0 * s, true)


func _find_list_of(thing: Control) -> Control:
	if thing is Tree or thing is ItemList:
		return thing
	if not thing is LineEdit:
		return null
	var box := thing.get_global_rect()
	for found in thing.get_window().find_children("*", "Control", true, false):
		var c := found as Control
		var at := c.get_global_rect()
		if (c is Tree or c is ItemList) and c.is_visible_in_tree() and at.position.y >= box.end.y - 2.0 and at.position.y - box.end.y < LIST_UNDER_A_BOX * s and at.position.x < box.end.x and at.end.x > box.position.x:
			return c
	return null
