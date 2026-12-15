@tool
extends RefCounted
# How much of one answer he has opened: its first hint, its second, or all of it. The card, the kept
# record and a follow-up read it here, so they agree on what he has seen.

const SETTING := "knochengeist/hints_first"
const WORDS := "hints"             # the prompt that asks for the hints
const FULL := 0
const NONE_CAME := "Hints: the reply had no hints, so the full answer was shown."

var hints := PackedStringArray()
var answer := ""
var level := FULL                  # 1 or 2 for the hint he is on, FULL for the answer


func _init(its_hints: PackedStringArray, its_answer: String, at := -1) -> void:
	hints = its_hints
	answer = its_answer
	level = clampi(at, FULL, hints.size()) if at >= 0 else (FULL if hints.is_empty() else 1)


static func offer_setting() -> void:
	var settings := EditorInterface.get_editor_settings()
	if not settings.has_setting(SETTING):
		settings.set_setting(SETTING, true)
	settings.set_initial_value(SETTING, true, false)
	settings.add_property_info({"name": SETTING, "type": TYPE_BOOL})


static func on() -> bool:
	var settings := EditorInterface.get_editor_settings()
	return not settings.has_setting(SETTING) or settings.get_setting(SETTING) == true


func full() -> bool:
	return level == FULL


func hint() -> String:
	return hints[level - 1]


func has_another() -> bool:
	return not full() and level < hints.size()


func another() -> void:
	if has_another():
		level += 1


func tell() -> void:
	level = FULL


## What he has read so far: the answer, or the hints up to the one he is on.
func seen() -> String:
	return answer if full() else "\n".join(hints.slice(0, level))
