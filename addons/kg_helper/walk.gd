@tool
extends RefCounted

const L := preload("l10n.gd")
# The walk-through: the ghost points at one thing on screen, waits for him to click it or type in it,
# then goes on to the next step, from a plan made ahead or by asking as it goes, to the end of what he
# wanted, like a tutor pointing over his shoulder. It can point inside dialogs too (Create New Node):
# each window gets its own ghost. What's on screen comes from screen.gd, through the plugin.

const Pointer := preload("pointer.gd")
const Hidden := preload("hidden.gd")
const Tags := preload("tags.gd")
const Menu := preload("menu.gd")
const ALONE := -1                # a walk the helper runs itself, with no course app
const SETTLE_S := 0.25
const LOOK_AGAIN_S := 0.15
const LOOKS_BEFORE_SKIPPING_AHEAD := 6
const LOOKS_BEFORE_ASKING := 20
const WALK_MAX := 25             # clicks in a walk-through that went off its plan before it pauses to ask whether to go on
const MOST_RINGS_OF_ONE_THING := 2
const WALK_MORE := 10            # and how many more each "Keep going" gives
static var NUMBER := RegEx.create_from_string("(?<![\\w.])-?\\d+(?:\\.\\d+)?(?!\\w)")
const ALREADY_TYPED_S := 2.5     # a field pointed at again, left alone this long, counts as already typed

const FINISHED := "finished"
const GAVE_UP := "gave up"
const CANCELLED := "cancelled"
const LOST := "lost"
const REFUSED := "refused"
const PROBLEM := "problem"
const DONE_AT_PAUSE := "done at the pause"
const REPLACED := "replaced"
const UPGRADE_REQUIRED := "upgrade required"
const ANSWER_BACK := [FINISHED, GAVE_UP, CANCELLED, LOST, REFUSED, PROBLEM]

var h: Node                      # the plugin: the screen, the notes, the brain and the app link
var pointers := {}               # a window's id -> the ghost overlay in it
var walk_ask := 0                # the ask a walk-through started from; 0 when there's none
var walk_clicked: Array = []     # what he has clicked so far in it
var walk_plan: Array = []        # the clicks planned ahead, each { id, say }; empty when it asks as it goes
var walk_i := 0                  # which planned click he's on
var walk_closing := ""
var walk_tries := 0
var walk_target := ""
var walk_typed := ""             # a field he's typing in: its text when last looked at
var typed_for := 0.0
var typed_changed := false       # he changed the text since the ghost pointed at the field
var step_says := ""              # the words of the step the ghost points at, without "Step 2 of 5:"
var prefilled_for := 0.0         # how long a field the ghost points at has held its old text, untouched
var typed_in := {}               # field id -> what he typed there earlier in this walk
var next_in := -1.0              # counting down to asking for the next click
var switching := false
var way_in_opened := Callable()
var leading := false             # the ring is on the way in (a menu, a tab, a section), not the step
var led := false                 # the step was reached through a way in
var asked_after_losing_a_step := false
var plan_was_long := false      # as long as the most that is kept, so it may have been cut
var walk_limit := WALK_MAX       # the clicks this walk may have before it next pauses
var paused := false              # it is paused at its limit, the card asking whether to go on
var menu_wait: PopupMenu         # a menu whose item is the step: picking it does the step
var menu_item := -1
var done_when := Callable()
var done_called := ""
var menu_reopens := false        # the menu is a dropdown the step before opened: closed unpicked, that step is rung again


func _init(plugin: Node) -> void:
	h = plugin


# The ghost overlay for a window (the editor itself, or a dialog), made the first time it's needed.
func _pointer_in(win: Window) -> Control:
	var key := win.get_instance_id()
	if pointers.has(key) and is_instance_valid(pointers[key]):
		return pointers[key]
	var p: Control = Pointer.new()
	p.ghost = h.ghost
	var base := EditorInterface.get_base_control()
	if win == base.get_window():
		base.add_child(p)
	else:
		win.add_child(p, false, Node.INTERNAL_MODE_BACK)      # not part of the dialog's own layout
	p.finished.connect(_pointed)
	pointers[key] = p
	return p


func is_pointing() -> bool:
	return pointers.values().any(func(p): return is_instance_valid(p) and p.visible)


func point(id: String, text: String) -> void:
	h._hello_leaves()
	h._hello_not_needed()
	stop_pointing()
	_clear_lead()
	if h.note and is_instance_valid(h.note):
		h.note.queue_free()
	walk_target = id
	var field_now = (h.fields[id] as WeakRef).get_ref() if h.fields.has(id) else null
	if field_now is LineEdit and _is_leftover((field_now as LineEdit).text, id, text):
		(field_now as LineEdit).clear()       # the dialog kept the last search: what he types now would only add to it
	walk_typed = Hidden.Screen.box_text(field_now) if field_now else ""      # what's already there isn't new typing
	step_says = text.get_slice("[/b] ", 1) if text.contains("[/b] ") else text
	typed_changed = false
	prefilled_for = 0.0
	typed_for = 0.0
	var win: Window = h.wins.get(id, EditorInterface.get_base_control().get_window())
	var p := _pointer_in(win)
	p.stays = h.fields.has(id)
	var thing = (h.nodes[id] as WeakRef).get_ref() if h.nodes.has(id) else null
	if thing is Control:
		Hidden.into_view(thing)
	p.point(h.places[id], text, thing as Control, str(h.screen.icon_rows.get(id, _row_of(id))), h.screen.presses.get(id, Callable()))


# Rings the way to a step's thing that isn't on screen, or the menu item or tab that is the step.
func _lead(way: Dictionary, step: String) -> void:
	stop_pointing()
	_clear_lead()
	walk_target = ""
	if way.has("menu"):
		_wait_for_menu(way["menu"], way["item"])
		menu_reopens = way.get("choice", false)
	if way.get("native", false):
		led = true
		var menu := way["menu"] as PopupMenu
		h._note(L.t("Choose %s > %s in the menu bar at the top of the screen.") % [way["name"], way.get("path", menu.get_item_text(way["index"]))], 60.0)
		return
	var kind: String = way["kind"]
	var does_itself := way.has("done")
	var is_step: bool = kind == Hidden.ITEM or does_itself or (kind == Hidden.TAB and step.begins_with("tab:")) or way.get("is_the_step", false)
	if does_itself:
		done_when = way["done"]
		done_called = way["called"]
	elif kind == Hidden.TAB and is_step:
		done_called = "the \"%s\" tab" % way["name"]       # a tab has no label from the screen
	elif kind == Hidden.SECTION and is_step:
		done_called = "the \"%s\" section" % way["name"]
	leading = not is_step
	led = led or leading
	way_in_opened = way.get("opened", Callable())
	Hidden.show(way)
	var p := _pointer_in(EditorInterface.get_base_control().get_window())
	p.stays = kind == Hidden.ITEM or does_itself      # only picking the item does the step, not any click on the menu
	var label := _step_label() if is_step else _way_in_label(way)
	if kind == Hidden.TAB and is_instance_valid(way.get("bar")):
		# a tab is no control of its own: its bar takes the keyboard, and Enter there opens the ringed tab
		var bar := way["bar"] as TabBar
		var index: int = way["index"]
		p.point(way["place"], label, bar, "", func(): bar.current_tab = index; return true)
	elif kind == Hidden.SECTION and is_step:
		var section := way["section"] as Control
		p.point(way["place"], label, section, "", func(): section.call("fold" if Hidden.is_open(section) else "unfold"); return true)
	else:
		p.point(way["place"], label, way.get("code") as Control)


func _step_label() -> String:
	return "[b]%s[/b] " % (L.t("Step %d of %d:") % [walk_i + 1, walk_plan.size()]) + str(walk_plan[walk_i].get("say", "")).replace("[", "[lb]")


func _way_in_label(way: Dictionary) -> String:
	var named := str(way["name"]).replace("[", "[lb]")
	var first := "[b]%s[/b] " % L.t("First:")
	match way["kind"]:
		Hidden.MENU, Hidden.SUBMENU: return first + L.t("Open the %s menu.") % named
		Hidden.TAB: return first + L.t("Open the %s tab.") % named
	return first + (L.t("Open the %s section.") % named if named != "" else L.t("Open this section."))


func _wait_for_menu(menu: PopupMenu, item: int) -> void:
	menu_wait = menu
	menu_item = item
	menu_wait.id_pressed.connect(_menu_picked)


func _menu_picked(id: int) -> void:
	if id != menu_item:
		return                                # another item: not the step
	if walk_ask == 0:
		_clear_lead()                         # the walk ended while the menu waited
		return
	stop_pointing()
	_clear_lead()
	_step_done(str(walk_plan[walk_i].get("id", "")) if walk_i < walk_plan.size() else "")


# A box that still holds what he typed there earlier in this walk, when this step asks for something
# else (the first node's name, now that the second is wanted). When the step names what the box holds,
# it was typed already and is left alone.
func _is_leftover(held: String, id: String, says: String) -> bool:
	return held != "" and typed_in.get(id, "") == held and not says.to_lower().contains(held.to_lower())


# He did the step: it's added to what he clicked, and the walk looks for the next one.
func _step_done(called: String) -> void:
	walk_clicked.append(called)
	walk_i += 1
	_count_hidden()
	walk_tries = 0
	next_in = SETTLE_S


func _clear_lead() -> void:
	leading = false
	way_in_opened = Callable()
	done_when = Callable()
	done_called = ""
	_stop_menu_wait()


func _stop_menu_wait() -> void:
	if is_instance_valid(menu_wait) and menu_wait.id_pressed.is_connected(_menu_picked):
		menu_wait.id_pressed.disconnect(_menu_picked)
	menu_wait = null
	menu_item = -1
	menu_reopens = false


func _count_hidden() -> void:
	if led:
		led = false
		h.answers.used(h.answer_record, "hidden")


# The row a list target names ("item:MeshInstance3D", "row:Player"), or "" for anything else.
static func _row_of(id: String) -> String:
	return _name_of(id) if id.begins_with("item:") or id.begins_with("row:") else ""


# Takes every ghost down without ending the walk-through.
func stop_pointing() -> void:
	switching = true
	for p in pointers.values():
		if is_instance_valid(p):
			p.stop()
	switching = false


## The one way a walk ends: why, and the ghost's last words about it.
func ended(reason: String, words := "", seconds := 0.0) -> void:
	walk_ask = 0
	h._walk_ended(reason, words, seconds)


func _pointed(clicked: bool, cancelled: bool, gave_up: bool, by_key: bool) -> void:
	if switching:
		return
	if walk_ask == 0:
		_clear_lead()
		return
	if cancelled:
		_clear_lead()
		ended(CANCELLED)
		return
	if gave_up:
		_clear_lead()
		h.answers.walk_ended(h.answer_record, "stopped")
		ended(GAVE_UP, L.t("I'll stop here. Ask me again anytime."), 8.0)
		return
	if clicked and leading:
		leading = false                       # he opened the way in: look again for the step itself
		walk_tries = 0
		next_in = SETTLE_S
		return
	if clicked and menu_wait:
		return                                # the menu item's own signal does the step
	if clicked:
		_step_done(done_called if done_called != "" else str(h.labels.get(walk_target, walk_target)))
		if by_key:
			h.answers.used(h.answer_record, "keys")
		return
	if menu_wait:
		# The menu closed with nothing picked. A dropdown opens from the step before: back to it.
		var back: bool = menu_reopens and walk_i > 0 and walk_i < walk_plan.size() and h._find(str(walk_plan[walk_i - 1].get("id", ""))) != ""
		_clear_lead()
		if back:
			walk_i -= 1
	walk_tries = 0
	next_in = SETTLE_S


func _holds_the_number_asked_for(box: Control) -> bool:
	if box is LineEdit and not box.get_parent() is SpinBox:
		return false
	var held := Hidden.Screen.box_text(box)
	var own_name := Hidden.Screen.box_name(box)
	var numbers := NUMBER.search_all(step_says.replacen(own_name, "") if own_name != "" else step_says)
	# two numbers can be "from 5 to 8": only a step that names one number says what the box should hold
	return held.is_valid_float() and numbers.size() == 1 and is_equal_approx(float(numbers[0].get_string()), float(held))


## Each frame: watches a field he was pointed at, and asks for the next click when it is time.
func tick(delta: float) -> void:
	if paused:
		return                               # nothing moves until he says whether it goes on
	if leading and way_in_opened.is_valid() and way_in_opened.call():
		stop_pointing()
		_clear_lead()
		walk_tries = 0
		next_in = SETTLE_S
		return
	if done_when.is_valid() and done_when.call():
		var called := done_called
		stop_pointing()
		_clear_lead()
		_step_done(called)
		return
	# a text field he was pointed at: once he has typed and paused, go on
	if walk_ask != 0 and h.fields.has(walk_target) and next_in < 0.0:
		var field = (h.fields[walk_target] as WeakRef).get_ref()
		if field and Hidden.Screen.box_text(field) != walk_typed:
			walk_typed = Hidden.Screen.box_text(field)
			typed_changed = true
			typed_for = 0.0
		elif field and not typed_changed and ((walk_typed != "" and typed_in.get(walk_target, "") == walk_typed) or _holds_the_number_asked_for(field)):
			# a box that already holds what the step wants: if he leaves it, there is nothing to type
			prefilled_for += delta
			if prefilled_for > ALREADY_TYPED_S:
				prefilled_for = -INF
				stop_pointing()
				walk_i += 1
				walk_tries = 0
				next_in = 0.0
		elif field and typed_changed and walk_typed != "":
			typed_for += delta
			if typed_for > 1.2:
				var where := str(h.labels.get(walk_target, "the field"))
				walk_clicked.append("typed \"%s\" in %s" % [walk_typed, where] if field is LineEdit else "set %s to %s" % [where, walk_typed])
				typed_in[walk_target] = walk_typed
				typed_changed = false             # counted once; waiting for the next click mustn't count it again
				stop_pointing()
				walk_i += 1
				walk_tries = 0
				next_in = 0.0
	if next_in >= 0.0:
		next_in -= delta
		if next_in < 0.0:
			_ask_next()


static func _first_limit() -> int:
	var told := OS.get_environment("KG_HELPER_WALK_MAX")     # the tests reach the pause in a few clicks
	return int(told) if told.is_valid_int() else WALK_MAX


# Whether a plan step already done pointed at this same thing.
func _used_before(id: String) -> bool:
	for i in walk_i:
		if str(walk_plan[i].get("id", "")) == id:
			return true
	return false


## A new walk: no clicks yet, and the full count before it first pauses.
func fresh() -> void:
	walk_clicked = []
	paused = false
	walk_limit = _first_limit()


## He pressed Keep going at the pause: some more clicks, then it asks again.
func keep_going() -> void:
	if not paused:
		return
	paused = false
	walk_limit = walk_clicked.size() + WALK_MORE
	next_in = 0.0


## He closed the card at the pause: he has what he needs.
func done_at_pause() -> void:
	if not paused:
		return
	paused = false
	_clear_lead()
	h.answers.walk_ended(h.answer_record, "stopped")
	ended(DONE_AT_PAUSE)


## Whether the end of the plan is not the end of the walk: a plan as long as the most that is kept may have
## been cut, and a message box of Godot's is its answer to the last click.
func _more_after_the_plan() -> bool:
	return plan_was_long or str(h._state().get("message", "")) != ""


func _ask_next() -> void:
	if walk_ask == 0 or (walk_ask != ALONE and not h.app_up):
		return
	var missing := ""
	# the clicks were planned ahead: go straight to the next one when it's where the plan said
	if walk_plan.size() > 0:
		if walk_i >= walk_plan.size() and not _more_after_the_plan():
			h.answers.walk_ended(h.answer_record, "finished")
			ended(FINISHED, walk_closing.replace("[", "[lb]") if walk_closing != "" else L.t("That's it."), 7.0)
			return
		if walk_i >= walk_plan.size():
			walk_plan = []                 # its closing line was written for a plan that went on, or before Godot's message
	if walk_plan.size() > 0:
		h._state()
		var step := str(walk_plan[walk_i].get("id", ""))
		var found: String = h._find(step)
		var at := walk_i
		if found == "" and (walk_tries >= LOOKS_BEFORE_SKIPPING_AHEAD or led or walk_clicked.is_empty()):
			var way := Hidden.way_in(step)
			if not way.is_empty():
				_lead(way, step)
				return
		# Not at once: right after a click the old screen is still up, and a later step may be on it.
		if found == "" and walk_tries >= LOOKS_BEFORE_SKIPPING_AHEAD:
			for j in range(walk_i + 1, walk_plan.size()):
				if h._changes_what_is_made(str(walk_plan[j - 1].get("id", ""))):
					break              # skipping a box to type in or an item to pick would make the wrong thing
				if _used_before(str(walk_plan[j].get("id", ""))):
					break              # the same box or button as a done step: the screen hasn't moved on, so it's not that step yet
				found = h._find(str(walk_plan[j].get("id", "")))
				if found != "":
					at = j
					break
		if found != "":
			walk_i = at
			point(found, "[b]%s[/b] " % (L.t("Step %d of %d:") % [at + 1, walk_plan.size()]) + str(walk_plan[at].get("say", "")).replace("[", "[lb]"))
			return
		walk_tries += 1
		if walk_tries < LOOKS_BEFORE_ASKING:
			next_in = LOOK_AGAIN_S
			return
		missing = _name_of(step)
		walk_plan = []                 # the plan and the screen disagree: ask as it goes from here
	# a dialog in front takes every click, the card's too: the pause waits until it is closed
	if walk_clicked.size() >= walk_limit and h._front() == EditorInterface.get_base_control().get_window():
		paused = true                  # a long one: he says whether it goes on
		stop_pointing()
		h._offer_more(walk_clicked.size())
		return
	asked_after_losing_a_step = missing != ""
	var body: Dictionary = h._state()
	if walk_ask == ALONE:
		h.brain_for = "next"
		h.tags = Tags.new()
		h._run_claude(h._prompt("guide"), h._fill(h._prompt("turn"), {
			"wanted": h.walk_said.strip_edges() if h.walk_said.strip_edges() != "" else "help with what they are building",
			"answer": h.walk_answer,
			"clicked": "(nothing yet)" if walk_clicked.is_empty() else "".join(walk_clicked.map(func(c): return "\n- " + str(c))),
			"screen": h._screen(body, "point"),
		}), _cant_find(missing))
		if not h._asking_permission():
			h._note(_cant_find(missing), 60.0, true)
		return
	body["ask"] = walk_ask
	body["clicked"] = walk_clicked
	if h.app.ask_next(body):
		h._note(_cant_find(missing), 60.0, true)
	else:
		ended(LOST)


func next_came(result: int, code: int, reply) -> void:
	if walk_ask == 0:
		return
	if code == HTTPClient.RESPONSE_UPGRADE_REQUIRED:
		ended(UPGRADE_REQUIRED)
		h.app.refuse()
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not (reply is Dictionary):
		ended(LOST, L.t("I lost track of where we were. Ask me again with %s.") % Menu.ask_keys(), 6.0)
		return
	next_reply(reply)


# What he'd call a step's thing: the id without its kind ("Scene > New Scene" for a menu item).
static func _name_of(id: String) -> String:
	return id.substr(id.find(":") + 1).trim_suffix(".")


# The note while the next click is worked out: "" (the ghost's own working line), or why it's asking.
func _cant_find(missing: String) -> String:
	return L.t("I can't find %s on your screen. I'll look for another way.") % missing.replace("[", "[lb]") if missing != "" else ""


# A plan whose first step isn't on screen yet: the walk looks for it (and the way to it) at once.
func begin(plan: Array, closing: String) -> void:
	walk_plan = plan
	plan_was_long = plan.size() >= Tags.MAX_STEPS
	walk_closing = closing
	walk_i = 0
	walk_tries = 0
	_clear_lead()
	led = false
	next_in = 0.0


# Points at a plan's first click and goes through the rest without asking: from an answer in Godot,
# from Show me in Godot on the course page, or from asking what's next once a walk went off plan.
# One click and no closing line isn't a plan (an "I'm stuck on my step" answer): it asks as it goes.
# Whether a plan's first click is the thing on screen with that id.
func starts_at(plan: Array, target: String) -> bool:
	return plan.size() > 0 and h._find(str(plan[0].get("id", ""))) == target


func follow(target: String, plan: Array, closing: String) -> void:
	if not starts_at(plan, target):
		plan = []                      # a plan that starts elsewhere would label this click with another's words
		closing = ""
	walk_plan = plan if plan.size() > 1 or closing != "" else []
	plan_was_long = walk_plan.size() >= Tags.MAX_STEPS
	walk_closing = closing
	walk_i = 0
	walk_tries = 0
	var first := str(plan[0].get("say", "")) if plan.size() > 0 else ""
	var label := ("[b]%s[/b] " % (L.t("Step %d of %d:") % [1, walk_plan.size()])) if walk_plan.size() > 1 else "[b]%s[/b] " % L.t("First:")
	point(target, (label + first.replace("[", "[lb]")) if first != "" else h._say(target))


func _is_selected_row(target: String) -> bool:
	return target == "row:" + Hidden.Screen.in_a_step(str(h._state().get("selected", "")))


## A thing the walk rang twice is not rung a third time: the walk would go round in a circle.
func _clicked_enough(target: String) -> bool:
	return walk_clicked.count(str(h.labels.get(target, ""))) >= MOST_RINGS_OF_ONE_THING


func next_reply(reply: Dictionary) -> void:
	var say := str(reply.get("say", "")).replace("[", "[lb]")
	h._state()                                  # where things are now
	var plan: Array = reply["steps"] if reply.get("steps") is Array else []
	var closing: String = reply["closing"] if reply.get("closing") is String else ""
	var long := plan.size() >= Tags.MAX_STEPS
	if plan.size() > 1 and reply.get("target") is String and starts_at(plan, reply["target"]) and _clicked_enough(reply["target"]) and _is_selected_row(reply["target"]):
		plan = plan.slice(1)                   # the rest starts by picking the node that is picked already: go on from the click after it
		reply = reply.merged({"target": h._find(str(plan[0].get("id", "")))}, true)
	var on_screen: bool = reply.get("target") is String and h.places.has(reply["target"]) and not _clicked_enough(reply["target"])
	if on_screen and starts_at(plan, reply["target"]) and (plan.size() > 1 or closing != ""):
		follow(reply["target"], plan, closing)     # every click left came with it: no more questions
		plan_was_long = plan_was_long or long
		return
	if on_screen:
		point(reply["target"], "[b]%s[/b] " % L.t("Next:") + say)
	elif plan.size() > 0 and not Hidden.way_in(str(plan[0].get("id", ""))).is_empty():
		begin(plan, closing)                   # its first click is in a menu, a tab or a folded section
		plan_was_long = plan_was_long or long
	elif reply.get("target") is String and not Hidden.way_in(reply["target"]).is_empty():
		begin([{"id": reply["target"], "say": say}], closing)      # one click, on a choice in an open menu
	else:
		var asked_for_a_click: bool = reply.get("done") != true and (plan.size() > 0 or (reply.get("target") is String and reply["target"] != ""))
		h.answers.walk_ended(h.answer_record, "stopped" if asked_for_a_click or asked_after_losing_a_step else "finished")
		if asked_for_a_click:
			ended(LOST, L.t("I lost track of where we were. Ask me again with %s.") % Menu.ask_keys(), 6.0)
		else:
			ended(FINISHED, say if say != "" else L.t("That's it."), 7.0)
