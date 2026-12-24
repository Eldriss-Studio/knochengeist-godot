@tool
extends RefCounted

const L := preload("l10n.gd")
# The walk-through: the ghost points at one thing on screen, waits for him to click it or type in it,
# then goes on to the next step, from a plan made ahead or by asking as it goes, to the end of what he
# wanted, like a tutor pointing over his shoulder. It can point inside dialogs too (Create New Node):
# each window gets its own ghost. What's on screen comes from screen.gd, through the plugin.

const Pointer := preload("pointer.gd")
const Hidden := preload("hidden.gd")
const Screen := preload("screen.gd")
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
const PICK_WAIT_S := 10.0        # how long the pick-one question may take before the walk goes on without it
const MOST_PICK_CHOICES := 9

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
var opened_empty := {}           # an empty property a step opened to fill: { "of": WeakRef, "property": its name, "label": the Inspector's name for it }
var said_still_empty := false    # the walk went on once because that property was still empty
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
var picks := {}                  # a step's id -> what the pick-one question chose for it ({ id, thing }), or {} for none of them
var picking := ""                # the step whose pick-one question is out
var pick_choices: Array = []     # its choices, as numbered in the question: { id, thing }
var pick_left := 0.0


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


func point(id: String, text: String, chosen: Screen.Target = null) -> void:
	h._hello_leaves()
	h._hello_not_needed()
	stop_pointing()
	_clear_lead()
	if h.note and is_instance_valid(h.note):
		h.note.queue_free()
	walk_target = id
	var thing_now: Screen.Target = chosen if chosen else h.places.get(id)
	var field_now = thing_now.field.get_ref() if thing_now and thing_now.field else null
	if field_now is LineEdit and _is_leftover((field_now as LineEdit).text, id, text):
		(field_now as LineEdit).clear()       # the dialog kept the last search: what he types now would only add to it
	walk_typed = Hidden.Screen.box_text(field_now) if field_now else ""      # what's already there isn't new typing
	step_says = text.get_slice("[/b] ", 1) if text.contains("[/b] ") else text
	typed_changed = false
	prefilled_for = 0.0
	typed_for = 0.0
	var win: Window = thing_now.win if thing_now else EditorInterface.get_base_control().get_window()
	var p := _pointer_in(win)
	p.stays = thing_now != null and thing_now.field != null
	var thing = thing_now.node.get_ref() if thing_now else null
	_note_an_empty_property(thing)
	if thing is Control:
		Hidden.into_view(thing)
	p.point(thing_now.place, text, thing as Control, thing_now.row if thing_now.row != "" else _row_of(id), thing_now.press)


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
	_drop_pick()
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
		_step_done(done_called if done_called != "" else h.screen.label_of(walk_target, walk_target))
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
	if picking != "":
		pick_left -= delta
		if pick_left <= 0.0:
			var step := picking
			_drop_pick()
			picks[step] = {}
			next_in = 0.0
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
	if walk_ask != 0 and h.places.has(walk_target) and h.places[walk_target].field and next_in < 0.0:
		var field = h.places[walk_target].field.get_ref()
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
				var where: String = h.screen.label_of(walk_target, "the field")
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
	_drop_pick()
	opened_empty = {}
	said_still_empty = false
	walk_clicked = []
	picks = {}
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
	var still_empty_says := ""
	# the clicks were planned ahead: go straight to the next one when it's where the plan said
	if walk_plan.size() > 0:
		if walk_i >= walk_plan.size() and not _more_after_the_plan():
			var still_empty := _left_empty()
			if still_empty == "":
				h.answers.walk_ended(h.answer_record, "finished")
				ended(FINISHED, walk_closing.replace("[", "[lb]") if walk_closing != "" else L.t("That's it."), 7.0)
				return
			# the plan ran out with the property it opened still empty: the closing line would say it's done
			if said_still_empty:
				h.answers.walk_ended(h.answer_record, "stopped")
				ended(LOST, _still_empty_ask_again(still_empty), 8.0)
				return
			said_still_empty = true
			walk_clicked.append("(the %s property is still empty)" % still_empty)
			still_empty_says = L.t("The %s property is still empty. I'll look for the next click.") % still_empty.replace("[", "[lb]")
			walk_plan = []
		if walk_i >= walk_plan.size():
			walk_plan = []                 # its closing line was written for a plan that went on, or before Godot's message
	if walk_plan.size() > 0:
		h._state()
		var step := str(walk_plan[walk_i].get("id", ""))
		var found: String = h._find(step)
		var at := walk_i
		if picking != "":
			return                     # the pick-one question is out: its answer goes on from here
		var same := _same_named(step, found)
		if same.size() > 1 and not picks.has(step):
			plan_was_long = plan_was_long or (walk_plan.size() == 1 and walk_closing == "")     # one click and no closing line: after it, it asks as it goes
			_ask_pick(step, str(walk_plan[walk_i].get("say", "")), same)
			return
		if same.size() > 1 and not (picks[step] as Dictionary).is_empty():
			var chosen: Dictionary = picks[step]
			point(chosen["id"], "[b]%s[/b] " % (L.t("Step %d of %d:") % [at + 1, walk_plan.size()]) + str(walk_plan[at].get("say", "")).replace("[", "[lb]"), chosen["thing"])
			return
		if same.size() > 1:
			found = ""                 # none of them: as when the step isn't on screen
			walk_tries = LOOKS_BEFORE_ASKING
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
	var going_on_says := still_empty_says if still_empty_says != "" else _cant_find(missing)
	var body: Dictionary = h._state()
	if walk_ask == ALONE:
		h.brain_for = "next"
		h.tags = Tags.new()
		h._run_claude(h._prompt("guide"), h._fill(h._prompt("turn"), {
			"wanted": h.walk_said.strip_edges() if h.walk_said.strip_edges() != "" else "help with what they are building",
			"answer": h.walk_answer,
			"clicked": "(nothing yet)" if walk_clicked.is_empty() else "".join(walk_clicked.map(func(c): return "\n- " + str(c))),
			"screen": h._screen(body, "point"),
		}), going_on_says)
		if not h._asking_permission():
			h._note(going_on_says, 60.0, true)
		return
	body["ask"] = walk_ask
	body["clicked"] = walk_clicked
	if h.app.ask_next(body):
		h._note(going_on_says, 60.0, true)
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


# A step rang a property that holds nothing (no sound, no image): the walk is not done while it stays so.
func _note_an_empty_property(thing) -> void:
	if not (thing is EditorProperty):
		return
	var prop := thing as EditorProperty
	var of := prop.get_edited_object()
	var property := str(prop.get_edited_property())
	if of and of.get(property) == null:
		opened_empty = {"of": weakref(of), "property": property, "label": prop.label if prop.label != "" else property}


func _still_empty_ask_again(property: String) -> String:
	return L.t("The %s property is still empty. Ask me again with %s.") % [property.replace("[", "[lb]"), Menu.ask_keys()]


# The name of the property a step opened to fill and that still holds nothing, or "".
func _left_empty() -> String:
	if opened_empty.is_empty():
		return ""
	var of = (opened_empty["of"] as WeakRef).get_ref()
	return str(opened_empty["label"]) if of and of.get(opened_empty["property"]) == null else ""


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
	if plan.size() > 0 and _same_named(str(plan[0].get("id", "")), target).size() > 1:
		walk_plan = plan               # the pick-one question's answer goes on from its first step
		_ask_next()
		return
	var label := ("[b]%s[/b] " % (L.t("Step %d of %d:") % [1, walk_plan.size()])) if walk_plan.size() > 1 else "[b]%s[/b] " % L.t("First:")
	point(target, (label + first.replace("[", "[lb]")) if first != "" else h._say(target))


# Everything on screen a step could mean, when it is more than one thing: buttons of its name in one place,
# or things that share its name and are told apart by their places (a step planned before it saw them).
func _same_named(step: String, found: String) -> Array:
	if found != "" and (h.places[found] as Screen.Target).shared_as != found:      # its own id, placed or not shared
		var thing: Screen.Target = h.places[found]
		return [{"id": found, "thing": thing}] + thing.others.map(func(other): return {"id": found, "thing": other})
	var want := (h.places[found] as Screen.Target).shared_as if found != "" else step
	want = want.to_lower().trim_suffix(".").strip_edges()
	var placed: Array = []
	for id in h.places:
		var thing: Screen.Target = h.places[id]
		if thing.shared_as != "" and thing.shared_as.to_lower().trim_suffix(".").strip_edges() == want:
			placed.append({"id": id, "thing": thing})
	return placed


# The pick-one question said none of them for this step: a reply naming it again can't be followed.
func _picked_none(step: String) -> bool:
	return picks.has(step) and (picks[step] as Dictionary).is_empty()


# Asks the AI which of the things a step could mean it does mean, once per step in a walk. Alone, through
# his AI tool; with the course page up, through the page, which asks the same question.
func _ask_pick(step: String, say: String, same: Array) -> void:
	var shown := same.filter(func(c): return c["thing"].place.call() != null)
	shown.sort_custom(func(a, b):
		var ra: Rect2 = a["thing"].place.call()
		var rb: Rect2 = b["thing"].place.call()
		return ra.position.y < rb.position.y - 8.0 or (absf(ra.position.y - rb.position.y) <= 8.0 and ra.position.x < rb.position.x))
	pick_choices = shown.slice(0, MOST_PICK_CHOICES)
	if pick_choices.size() < 2:
		picks[step] = pick_choices[0] if pick_choices.size() == 1 else {}
		next_in = 0.0
		return
	picking = step
	pick_left = PICK_WAIT_S
	var choices := pick_choices.map(func(c): return {"id": c["id"], "label": c["thing"].label, "where": _where_words(c["thing"])})
	if walk_ask == ALONE:
		h.brain_for = "pick"
		h._run_claude(h._prompt("pick"), h._fill(h._prompt("which"), {"say": say, "choices": pick_lines(choices)}))
	elif not h.app.ask_pick({"project": h.project, "say": say, "choices": choices}):
		picked(0)


## The choices as the pick-one question lists them; the course page lists them the same way.
static func pick_lines(choices: Array) -> String:
	var lines := PackedStringArray()
	for i in choices.size():
		lines.append("%d. %s, %s" % [i + 1, choices[i]["label"], choices[i]["where"]])
	lines.append("0. none of these")
	return "\n".join(lines)


# Where a thing is on his screen, in words, and the words next to it when it has some.
static func _where_words(thing: Screen.Target) -> String:
	var size := Vector2(thing.win.size) if is_instance_valid(thing.win) else Vector2(EditorInterface.get_base_control().get_window().size)
	var at: Rect2 = thing.place.call()
	var middle := at.get_center()
	var up := "at the top" if middle.y < size.y / 3.0 else ("at the bottom" if middle.y > size.y * 2.0 / 3.0 else "in the middle")
	var side := "on the left" if middle.x < size.x / 3.0 else ("on the right" if middle.x > size.x * 2.0 / 3.0 else "in the middle")
	var words := up if up == side else "%s, %s" % [up, side]
	var node = thing.node.get_ref()
	if node is Control and node.get_parent():
		for sibling in (node as Control).get_parent().get_children():
			if sibling is Label and (sibling as Label).is_visible_in_tree() and (sibling as Label).text.strip_edges() != "":
				return "%s, next to \"%s\"" % [words, (sibling as Label).text.strip_edges().left(40)]
	return words


# Stops a pick-one question still out, wherever it went, so its late answer can't count for another question.
func _drop_pick() -> void:
	if picking == "":
		return
	picking = ""
	if h.brain_for == "pick":
		h.brain_for = ""
		h.brain.stop()
		if is_instance_valid(h.consent_window):
			h.consent_window.queue_free()      # allowed later, it would still run the question
	elif h.app:
		h.app.pick_req.cancel_request()


## The pick-one question's answer: a choice's number, or 0 for none of them (and for no answer).
func picked(number: int) -> void:
	if picking == "":
		return
	picks[picking] = pick_choices[number - 1] if number >= 1 and number <= pick_choices.size() else {}
	picking = ""
	next_in = 0.0


func pick_came(result: int, code: int, reply) -> void:
	var ok: bool = result == HTTPRequest.RESULT_SUCCESS and code == 200 and reply is Dictionary and (reply.get("pick") is float or reply.get("pick") is int)
	picked(int(reply["pick"]) if ok else 0)


func _is_selected_row(target: String) -> bool:
	return target == "row:" + Hidden.Screen.in_a_step(str(h._state().get("selected", "")))


## A thing the walk rang twice is not rung a third time: the walk would go round in a circle.
func _clicked_enough(target: String) -> bool:
	return walk_clicked.count(h.screen.label_of(target)) >= MOST_RINGS_OF_ONE_THING


func next_reply(reply: Dictionary) -> void:
	var say := str(reply.get("say", "")).replace("[", "[lb]")
	h._state()                                  # where things are now
	var plan: Array = reply["steps"] if reply.get("steps") is Array else []
	var closing: String = reply["closing"] if reply.get("closing") is String else ""
	var long := plan.size() >= Tags.MAX_STEPS
	if plan.size() > 1 and reply.get("target") is String and starts_at(plan, reply["target"]) and _clicked_enough(reply["target"]) and _is_selected_row(reply["target"]):
		plan = plan.slice(1)                   # the rest starts by picking the node that is picked already: go on from the click after it
		reply = reply.merged({"target": h._find(str(plan[0].get("id", "")))}, true)
	var on_screen: bool = reply.get("target") is String and h.places.has(reply["target"]) and not _clicked_enough(reply["target"]) and not _picked_none(reply["target"])
	if on_screen and starts_at(plan, reply["target"]) and (plan.size() > 1 or closing != ""):
		follow(reply["target"], plan, closing)     # every click left came with it: no more questions
		plan_was_long = plan_was_long or long
		return
	if on_screen and _same_named(reply["target"], reply["target"]).size() > 1:
		begin([{"id": reply["target"], "say": say}], closing)      # buttons of one name in one place: the pick-one question says which
		plan_was_long = true           # after its click, it asks as it goes, as after any "Next:"
	elif on_screen:
		point(reply["target"], "[b]%s[/b] " % L.t("Next:") + say)
	elif plan.size() > 0 and (not Hidden.way_in(str(plan[0].get("id", ""))).is_empty() or (_same_named(str(plan[0].get("id", "")), "").size() > 1 and not _picked_none(str(plan[0].get("id", ""))))):
		begin(plan, closing)                   # its first click is in a menu, a tab or a folded section
		plan_was_long = plan_was_long or long
	elif reply.get("target") is String and not Hidden.way_in(reply["target"]).is_empty():
		begin([{"id": reply["target"], "say": say}], closing)      # one click, on a choice in an open menu
	else:
		var asked_for_a_click: bool = reply.get("done") != true and (plan.size() > 0 or (reply.get("target") is String and reply["target"] != ""))
		h.answers.walk_ended(h.answer_record, "stopped" if asked_for_a_click or asked_after_losing_a_step or _left_empty() != "" else "finished")
		if asked_for_a_click:
			ended(LOST, L.t("I lost track of where we were. Ask me again with %s.") % Menu.ask_keys(), 6.0)
		elif _left_empty() != "":
			ended(LOST, _still_empty_ask_again(_left_empty()), 8.0)       # "done", it says, with the property it opened still empty
		else:
			ended(FINISHED, say if say != "" else L.t("That's it."), 7.0)
