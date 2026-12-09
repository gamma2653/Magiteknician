class_name KeyBindings
extends RefCounted
## Which key does what, and the changing of it.
##
## The keys the game comes with are in the project's input map. What the
## player has chosen in their place is a dictionary of keys by action,
## kept with the options. This puts the one over the other.
##
## Keys are known by where they are on the keyboard and not by what is
## printed on them, so that the runes are under the same fingers on any
## layout.
##
## A spell can be chosen with a button of the mouse as well as with a key.
## What does an action is written as one number, its binding: the key, or
## for a button of the mouse the number of the button made negative, so
## that -3 is the middle button.
##
## The actions are of two kinds: the runes and what is done to a cast, and
## the spells. Within a kind, a key that is in use changes places with the
## one it replaces. Across the two it is refused, and what has it is said:
## a rune cannot be handed a spell's button of the mouse, and a rune that
## went off to a number key unasked would be lost to the hand.

## The actions whose keys can be chosen: the seven runes, what is done to
## a cast, and the spells.
const REBINDABLE: Array[StringName] = [
	&"Rune-Dev", &"Rune-Refrac", &"Rune-Persist", &"Rune-Decay", &"Rune-Flow", &"Rune-Equiv", &"Rune-Var",
	&"Cast-Listen", &"Cast-Abandon",
	&"Spell-1", &"Spell-2", &"Spell-3", &"Spell-4", &"Spell-5", &"Spell-6", &"Spell-7", &"Spell-8", &"Spell-9",
]
## The actions that choose a spell: the first slot of the spell bar, the
## second, and so on. These can have a button of the mouse for a key.
const SPELLS: Array[StringName] = [
	&"Spell-1", &"Spell-2", &"Spell-3", &"Spell-4", &"Spell-5", &"Spell-6", &"Spell-7", &"Spell-8", &"Spell-9",
]
const LABELS: Dictionary[StringName, String] = {
	&"Cast-Listen": "Hear the spell",
	&"Cast-Abandon": "Give up a cast",
}
## Pressing this while a key is being chosen chooses nothing.
const CANCEL := KEY_ESCAPE
## The buttons of the mouse a spell can be chosen with. The left button is
## what everything is clicked with, and the right one gives up a cast.
const MOUSE_BUTTONS := [
	MOUSE_BUTTON_MIDDLE,
	MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT,
	MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2,
]
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "Left button",
	MOUSE_BUTTON_RIGHT: "Right button",
	MOUSE_BUTTON_MIDDLE: "Middle button",
	MOUSE_BUTTON_WHEEL_UP: "Wheel up",
	MOUSE_BUTTON_WHEEL_DOWN: "Wheel down",
	MOUSE_BUTTON_WHEEL_LEFT: "Wheel left",
	MOUSE_BUTTON_WHEEL_RIGHT: "Wheel right",
	MOUSE_BUTTON_XBUTTON1: "Back button",
	MOUSE_BUTTON_XBUTTON2: "Forward button",
}

## What is said of a key or button that cannot be chosen. The first %s is
## what it is called.
const DOES_NOTHING := "%s cannot be used. It does nothing by itself."
const CLICKS := "%s cannot be used. It is what everything is clicked with."
const KEPT := "%s cannot be used. It is kept for \"%s\"."
const ONLY_SPELLS := "%s cannot be used. Only a spell can be chosen with the mouse."
const TAKEN := "%s cannot be used while \"%s\" has it. Give that another first."

static var _came_with: Dictionary[StringName, int] = {}


## The keys the game comes with, by action.
static func came_with() -> Dictionary[StringName, int]:
	if _came_with.is_empty():
		# Read from the project, and not from the input map as it is now,
		# which may have the player's choices in it already.
		for action in REBINDABLE:
			var setting: Variant = ProjectSettings.get_setting("input/%s" % [action])
			if setting is Dictionary:
				for event: Variant in setting.get("events", []):
					if event is InputEventKey:
						_came_with[action] = int(event.physical_keycode)
						break
	return _came_with.duplicate()


## True if `action` chooses a spell.
static func is_spell(action: StringName) -> bool:
	return action in SPELLS


## The binding of the button of the mouse numbered `button`.
static func mouse(button: int) -> int:
	return -button


## True if `binding` is a button of the mouse, and not a key.
static func is_mouse(binding: int) -> bool:
	return binding < 0


## The number of the button of the mouse that `binding` is.
static func button_of(binding: int) -> int:
	return -binding


## What does `action` now: its key, or for a spell the button of the mouse
## as mouse() writes it, or 0 if nothing does.
static func key_of(action: StringName) -> int:
	if not InputMap.has_action(action):
		return 0
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return int(event.physical_keycode)
	if is_spell(action):
		for event in InputMap.action_get_events(action):
			if event is InputEventMouseButton:
				return mouse(int(event.button_index))
	return 0


## Has `binding` do `action`, in place of whatever did. What is not a key,
## the mouse button that gives up a cast, is left as it is. A spell has one
## key or one button, and never both.
static func bind(action: StringName, binding: int) -> void:
	if not InputMap.has_action(action):
		return
	for event in InputMap.action_get_events(action):
		if event is InputEventKey or (is_spell(action) and event is InputEventMouseButton):
			InputMap.action_erase_event(action, event)
	if is_mouse(binding):
		var button := InputEventMouseButton.new()
		button.button_index = button_of(binding) as MouseButton
		InputMap.action_add_event(action, button)
	elif binding > 0:
		var key := InputEventKey.new()
		key.physical_keycode = binding as Key
		InputMap.action_add_event(action, key)


## Puts `keys` over the keys the game comes with. An action that `keys`
## says nothing of, or nothing that can be used, has the key it came with.
static func apply(keys: Dictionary) -> void:
	var fit := tidy(keys)
	for action in REBINDABLE:
		bind(action, fit[action])


## `keys` made fit to use: every action has a key, no key that cannot be
## chosen is chosen, and no two actions have the same key. Keys that are
## fit to use already are kept as they are, in whatever order they were
## chosen.
static func tidy(keys: Dictionary) -> Dictionary[StringName, int]:
	var came := came_with()
	# What each action was given, where it can have it. Two given the one
	# key: the first has it.
	var chosen: Dictionary[StringName, int] = {}
	var given := {}
	for action in REBINDABLE:
		var written: Variant = keys.get(action, keys.get(String(action)))
		if not (written is int or written is float):
			continue
		var binding := int(written)
		if can_be_chosen(binding, action) and not given.has(binding):
			chosen[action] = binding
			given[binding] = true
	# A choice is refused for a key that an action of the other kind came
	# with and keeps, having been given nothing it can have. A refusal can
	# leave one more action keeping its key, so they are gone over until
	# nothing more is. The choices left are taken all at once and not one by
	# one, so a rune and a spell that took each other's keys keep them: Flow
	# on 1 and the first spell on W.
	var refused := true
	while refused:
		refused = false
		for action: StringName in chosen.keys():
			for other in REBINDABLE:
				if is_spell(other) != is_spell(action) and not chosen.has(other) and int(came.get(other, 0)) == chosen[action]:
					chosen.erase(action)
					refused = true
					break
	var used := {}
	for action in chosen:
		used[chosen[action]] = true
	# The rest have the key they came with if it is free, and otherwise one
	# that an action of the same kind came with and went off from, as when
	# two change places.
	var fit: Dictionary[StringName, int] = {}
	var displaced: Array[StringName] = []
	for action in REBINDABLE:
		var own := int(came.get(action, 0))
		if chosen.has(action):
			fit[action] = chosen[action]
		elif not used.has(own):
			fit[action] = own
			used[own] = true
		else:
			# Its place in the order is kept, and its key found below.
			fit[action] = 0
			displaced.append(action)
	for action in displaced:
		fit[action] = _free_key(action, came, used)
		used[fit[action]] = true
	return fit


# A key that an action came with and that is not in `used`: one that an
# action of the same kind as `action` came with if there is one, and
# otherwise any.
static func _free_key(action: StringName, came: Dictionary, used: Dictionary) -> int:
	var any := 0
	for other in REBINDABLE:
		var key := int(came.get(other, 0))
		if key == 0 or used.has(key):
			continue
		if is_spell(other) == is_spell(action):
			return key
		if any == 0:
			any = key
	return any


## `keys` with `binding` doing `action`. If the key did something else of
## the same kind, that has the key `action` had: the two change places, and
## nothing is left without a key. If it did something of the other kind,
## or cannot be chosen, `keys` are as they were.
static func with_key(keys: Dictionary, action: StringName, binding: int) -> Dictionary[StringName, int]:
	var came := came_with()
	var changed: Dictionary[StringName, int] = {}
	for known in REBINDABLE:
		changed[known] = int(keys.get(known, came.get(known, 0)))
	if action not in REBINDABLE or not refusal(action, binding, changed).is_empty():
		return changed
	var had := changed[action]
	for other in REBINDABLE:
		if other != action and changed[other] == binding:
			changed[other] = had
	changed[action] = binding
	return changed


## Why `binding` cannot be chosen for `action`, with `keys` as they are, or
## "" if it can. A key that another action of the same kind has can be:
## the two change places.
static func refusal(action: StringName, binding: int, keys: Dictionary) -> String:
	var why := _why_not(binding, action)
	if not why.is_empty():
		return why
	var came := came_with()
	for other in REBINDABLE:
		if other == action or is_spell(other) == is_spell(action):
			continue
		if int(keys.get(other, came.get(other, 0))) == binding:
			return TAKEN % [name_of(binding), label_of(other)]
	return ""


## True if `binding` can be chosen for `action`, or with no action for any
## that can have it, whatever has it now. A key that only changes what
## another key does cannot, nor can a key or button kept for something that
## cannot be changed. Only a spell can be chosen with the mouse, and not
## with its left button.
static func can_be_chosen(binding: int, action: StringName = &"") -> bool:
	return _why_not(binding, action).is_empty()


# Why `binding` cannot be had by `action`, whatever has it now, or "".
static func _why_not(binding: int, action: StringName) -> String:
	var called := name_of(binding)
	if binding == 0:
		return DOES_NOTHING % [called]
	if is_mouse(binding):
		if button_of(binding) == MOUSE_BUTTON_LEFT:
			return CLICKS % [called]
		var keeper := _kept_by(binding)
		if not keeper.is_empty():
			return KEPT % [called, label_of(keeper)]
		if button_of(binding) not in MOUSE_BUTTONS:
			return DOES_NOTHING % [called]
		if not action.is_empty() and not is_spell(action):
			return ONLY_SPELLS % [called]
		return ""
	if binding in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK]:
		return DOES_NOTHING % [called]
	var keeper := _kept_by(binding)
	if not keeper.is_empty():
		return KEPT % [called, label_of(keeper)]
	return ""


# The action that has `binding` and cannot be given another, or "" if none
# has. For a key, that is any action whose keys cannot be chosen. For a
# button of the mouse, any but the spells: the right button that gives up
# a cast stays with it whatever key it is given.
static func _kept_by(binding: int) -> StringName:
	for action in InputMap.get_actions():
		if String(action).begins_with("ui_"):
			continue
		if is_mouse(binding):
			if is_spell(action):
				continue
			for event in InputMap.action_get_events(action):
				if event is InputEventMouseButton and int(event.button_index) == button_of(binding):
					return action
		elif action not in REBINDABLE:
			for event in InputMap.action_get_events(action):
				if event is InputEventKey and int(event.physical_keycode) == binding:
					return action
	return &""


## True if `keys` are the keys the game comes with.
static func are_as_they_came(keys: Dictionary) -> bool:
	return tidy(keys) == came_with()


## What the key or button is called, e.g. "W", "Space" or "Middle button".
static func name_of(binding: int) -> String:
	if binding == 0:
		return "none"
	if is_mouse(binding):
		return MOUSE_NAMES.get(button_of(binding), "Button %d" % [button_of(binding)])
	return OS.get_keycode_string(binding as Key)


## What a slot of the spell bar says of what chooses it, e.g. "1" or
## "Middle": what does `action` now, as shortly as it can be said.
static func hint_of(action: StringName) -> String:
	return name_of(key_of(action)).trim_suffix(" button")


## What `action` is called, e.g. "╧ü Flow", "Hear the spell" or "Spell 1".
static func label_of(action: StringName) -> String:
	if Rune.ActionIDToRune.has(action):
		var rune: Rune.Type = Rune.ActionIDToRune[action]
		return "%s  %s" % [Rune.RuneToID[rune], Rune.RuneToName[rune]]
	return LABELS.get(action, String(action).replace("-", " "))
