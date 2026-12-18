extends Node
## What the player has chosen in the options, kept from one run of the
## game to the next.
##
## It is kept apart from the player's progress. Starting the campaign
## afresh replaces the progress, and should not put the options back.
##
## The file is JSON, as the save is: it can be read, and mended, in a text
## editor. A choice is written by name, so the file outlives a change to
## the order of the choices. It is written whole or not at all, and one
## that cannot be read is put aside rather than written over. See KeptFile.

## Sent when any of the options has changed.
signal changed

enum Cursor {
	## The ring and the drop, drawn by the game.
	DRAWN,
	## The brush the game began with.
	BRUSH,
}

const VERSION := 1
const DEFAULT_PATH := "user://settings.json"
const DEFAULT_CURSOR := Cursor.DRAWN
## As loud as the sounds were made.
const DEFAULT_VOLUME := 1.0
## The bus that everything the game sounds goes through.
const BUS := &"Master"

## The kinds of sound the game makes. Each has a volume of its own, under
## the volume of everything.
enum Sound {
	## The chimes of the runes as they are struck.
	RUNES,
	## Spells landing.
	SPELLS,
	## The tones of the menus' buttons.
	MENUS,
}

## What each kind of sound is written down as.
const SOUND_NAMES: Dictionary[Sound, String] = {
	Sound.RUNES: "runes",
	Sound.SPELLS: "spells",
	Sound.MENUS: "menus",
}
## The bus each kind of sound goes through on its way into BUS.
const SOUND_BUSES: Dictionary[Sound, StringName] = {
	Sound.RUNES: &"Runes",
	Sound.SPELLS: &"Spells",
	Sound.MENUS: &"Menus",
}
const DEFAULT_PRECISE_TIMING := true
## The game comes in a window.
const DEFAULT_FULL_SCREEN := false
## Casts are judged as the game was tuned.
const DEFAULT_DIFFICULTY := CastTuning.Difficulty.NORMAL
## No more of an address than this is kept.
const LONGEST_ADDRESS := 300
## The router is not asked to open the port unless the player says so.
const DEFAULT_OPEN_PORT := false
const CURSOR_NAMES: Dictionary[Cursor, String] = {
	Cursor.DRAWN: "drawn",
	Cursor.BRUSH: "brush",
}

## Where the options are kept. Tests point this somewhere of their own.
var path: String = DEFAULT_PATH
var cursor: Cursor = DEFAULT_CURSOR
## How loud the game is, from 0, which is silent, to 1.
var volume: float = DEFAULT_VOLUME
## How loud each kind of sound is, from 0 to 1, within `volume`. By the
## kind, which is one of Sound.
var sound_volumes: Dictionary[int, float] = as_loud_as_made()
## Whether the keys are read more often than once a frame while there is
## a rune to strike. StrokePace says why, and what it costs.
var precise_timing: bool = DEFAULT_PRECISE_TIMING
## Whether the game is on the whole screen rather than in a window.
var full_screen: bool = DEFAULT_FULL_SCREEN
## Ids of the spells the player brings to a duel against another player.
## See Loadout.
var versus_spells: Array[StringName] = Loadout.STANDARD.duplicate()
## The port a duel against another player is hosted on and joined at.
var versus_port: int = NetLink.DEFAULT_PORT
## Where the host of a duel against another player was last looked for, as
## it was written. Empty until an address has been written.
var versus_address: String = ""
## Whether hosting a duel against another player asks the router to open
## the port for it. See RouterPort.
var versus_open_port: bool = DEFAULT_OPEN_PORT
## Which colours the runes are. See RunePalette.
var palette: RunePalette.Choice = RunePalette.Choice.PAINTED
## How forgiving the timing of the player's casts is, in the practice range
## and in duels against NPCs. A duel against another player is judged at
## Normal on both sides whatever this is. See CastTuning.Difficulty.
var difficulty: CastTuning.Difficulty = DEFAULT_DIFFICULTY
## Which key does what, as where the key is on the keyboard by action,
## and for a spell that is chosen with the mouse, the button made
## negative. See KeyBindings.
var keys: Dictionary[StringName, int] = KeyBindings.came_with()

# True while there is a choice that has not been written.
var _is_unkept: bool = false


func _ready() -> void:
	make_buses()
	read()


## Makes the bus of each kind of sound that is not there yet, each going
## into BUS. A bus that is there is left as it is.
func make_buses() -> void:
	for kind in SOUND_BUSES:
		var bus_name := SOUND_BUSES[kind]
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		AudioServer.add_bus()
		var bus := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, bus_name)
		AudioServer.set_bus_send(bus, BUS)


## Every kind of sound as loud as it was made.
static func as_loud_as_made() -> Dictionary[int, float]:
	var loud: Dictionary[int, float] = {}
	for kind in Sound.values():
		loud[kind] = DEFAULT_VOLUME
	return loud


## Chooses the cursor, and keeps the choice.
func choose_cursor(which: Cursor) -> void:
	if cursor == which:
		return
	cursor = which
	changed.emit()
	write()


## Chooses the spells to bring to a duel against another player, and
## keeps the choice.
func choose_versus_spells(chosen: Array) -> void:
	var fit := Loadout.tidy(chosen, Loadout.every_spell())
	if fit == versus_spells:
		return
	versus_spells = fit
	changed.emit()
	write()


## Chooses which colours the runes are, and keeps the choice.
func choose_palette(which: RunePalette.Choice) -> void:
	if palette == which:
		return
	palette = which
	changed.emit()
	write()


## Chooses how forgiving the timing of the player's casts is, and keeps the
## choice. A difficulty the game does not have changes nothing.
func choose_difficulty(which: CastTuning.Difficulty) -> void:
	if difficulty == which or not CastTuning.DIFFICULTY_NAMES.has(which):
		return
	difficulty = which
	changed.emit()
	write()


## Has `binding`, a key or for a spell a button of the mouse, do `action`,
## and keeps the choice. If it did something else of the same kind, that
## has the key `action` had. One that cannot be had changes nothing:
## KeyBindings.refusal() says why.
func choose_key(action: StringName, binding: int) -> void:
	var chosen := KeyBindings.with_key(keys, action, binding)
	if chosen == keys:
		return
	keys = chosen
	KeyBindings.apply(keys)
	changed.emit()
	write()


## Goes back to the keys the game came with, and keeps that.
func reset_keys() -> void:
	if KeyBindings.are_as_they_came(keys):
		return
	keys = KeyBindings.came_with()
	KeyBindings.apply(keys)
	changed.emit()
	write()


## Chooses the port to host on and join at, and keeps the choice. A port
## there is none of is the nearest there is.
func choose_versus_port(port: int) -> void:
	port = tidy_port(port)
	if port == versus_port:
		return
	versus_port = port
	changed.emit()
	write()


## `port` made one that can be hosted on. The first thousand or so belong
## to the machine.
static func tidy_port(port: int) -> int:
	return clampi(port, 1024, 65535)


## Keeps `written` as where the host of a duel was last looked for.
func choose_versus_address(written: String) -> void:
	written = tidy_address(written)
	if written == versus_address:
		return
	versus_address = written
	changed.emit()
	write()


## Chooses whether hosting asks the router to open the port, and keeps the
## choice.
func choose_versus_open_port(ask: bool) -> void:
	if versus_open_port == ask:
		return
	versus_open_port = ask
	changed.emit()
	write()


## `written` as an address is kept: without the space around it, and no
## longer than LONGEST_ADDRESS.
static func tidy_address(written: String) -> String:
	return written.strip_edges().left(LONGEST_ADDRESS)


## Chooses whether the keys are read closely, and keeps the choice.
func choose_precise_timing(closely: bool) -> void:
	if precise_timing == closely:
		return
	precise_timing = closely
	changed.emit()
	write()


## Chooses whether the game is on the whole screen, and keeps the choice.
## It is seen at once.
func choose_full_screen(whole: bool) -> void:
	if full_screen == whole:
		return
	full_screen = whole
	apply_window()
	changed.emit()
	write()


## Sets how loud the game is, from 0 to 1. It is heard at once. It is
## kept at once too unless `keep_it` is false, which is for a slider that
## is still being dragged: say keep() when it is let go.
func choose_volume(how_loud: float, keep_it: bool = true) -> void:
	how_loud = clampf(how_loud, 0.0, 1.0)
	if not is_equal_approx(volume, how_loud):
		volume = how_loud
		_is_unkept = true
		apply_volume()
		changed.emit()
	if keep_it:
		keep()


## Sets how loud the kind of sound `kind` is, one of Sound, from 0 to 1,
## within the volume of everything. It is heard and kept as choose_volume()
## says. A kind the game does not have changes nothing.
func choose_sound_volume(kind: int, how_loud: float, keep_it: bool = true) -> void:
	if not sound_volumes.has(kind):
		return
	how_loud = clampf(how_loud, 0.0, 1.0)
	if not is_equal_approx(sound_volumes[kind], how_loud):
		sound_volumes[kind] = how_loud
		_is_unkept = true
		apply_volume()
		changed.emit()
	if keep_it:
		keep()


## Writes what has been chosen and not yet written, if anything has.
func keep() -> void:
	if _is_unkept:
		write()


## How much of the sound's strength is let through at `how_loud`. Half
## way along the slider is a quarter of the strength, which is about half
## as loud to the ear.
static func strength_at(how_loud: float) -> float:
	return clampf(how_loud, 0.0, 1.0) ** 2.0


## Makes the game as loud as `volume` says, and each kind of sound in it
## as loud as `sound_volumes` says.
func apply_volume() -> void:
	_let_through(BUS, strength_at(volume))
	for kind in SOUND_BUSES:
		_let_through(SOUND_BUSES[kind], strength_at(sound_volumes.get(kind, DEFAULT_VOLUME)))


# Lets `strength` of the sound through the bus called `bus_name`, and
# nothing at all when that is none. A bus that is not there is passed by.
func _let_through(bus_name: StringName, strength: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, strength <= 0.0)
	if strength > 0.0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(strength))


## Puts the game on the whole screen, or in a window, as `full_screen`
## says. A window the player has made larger or smaller is left as it is.
## When the game runs with no window at all, as the tests do, there is
## nothing to change.
func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	var is_whole := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if full_screen and not is_whole:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not full_screen and is_whole:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


## Puts every option back to what it is before the player has chosen
## anything. Nothing is written.
func reset() -> void:
	take({})


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"cursor": CURSOR_NAMES[cursor],
		"volume": volume,
		"sound_volumes": _sound_volumes_by_name(),
		"precise_timing": precise_timing,
		"full_screen": full_screen,
		"versus_spells": versus_spells.map(func (id): return String(id)),
		"versus_port": versus_port,
		"versus_address": versus_address,
		"versus_open_port": versus_open_port,
		"palette": RunePalette.NAMES[palette],
		"difficulty": CastTuning.DIFFICULTY_NAMES[difficulty],
		"keys": _keys_by_name(),
	}


# How loud each kind of sound is, as it is written down: by the name of
# the kind.
func _sound_volumes_by_name() -> Dictionary:
	var written := {}
	for kind in SOUND_NAMES:
		written[SOUND_NAMES[kind]] = sound_volumes.get(kind, DEFAULT_VOLUME)
	return written


# The keys as they are written down: by the name of the action, and as
# the number of the key.
func _keys_by_name() -> Dictionary:
	var written := {}
	for action in keys:
		written[String(action)] = keys[action]
	return written


## Takes the options from `data`. What it does not say, or says in a way
## that cannot be understood, is left as it is before the player has chosen.
func take(data: Dictionary) -> void:
	var found: Variant = CURSOR_NAMES.find_key(str(data.get("cursor", "")))
	cursor = DEFAULT_CURSOR if found == null else found
	var how_loud: Variant = data.get("volume")
	volume = clampf(how_loud, 0.0, 1.0) if how_loud is float or how_loud is int else DEFAULT_VOLUME
	sound_volumes = as_loud_as_made()
	var each: Variant = data.get("sound_volumes")
	if each is Dictionary:
		for kind in SOUND_NAMES:
			var how_loud_is_it: Variant = each.get(SOUND_NAMES[kind])
			if how_loud_is_it is float or how_loud_is_it is int:
				sound_volumes[kind] = clampf(how_loud_is_it, 0.0, 1.0)
	var closely: Variant = data.get("precise_timing")
	precise_timing = closely if closely is bool else DEFAULT_PRECISE_TIMING
	var whole: Variant = data.get("full_screen")
	full_screen = whole if whole is bool else DEFAULT_FULL_SCREEN
	var brought: Variant = data.get("versus_spells")
	versus_spells = Loadout.tidy(brought if brought is Array else Loadout.STANDARD, Loadout.every_spell())
	var port: Variant = data.get("versus_port")
	versus_port = tidy_port(int(port)) if port is float or port is int else NetLink.DEFAULT_PORT
	var written: Variant = data.get("versus_address")
	versus_address = tidy_address(written) if written is String else ""
	var ask: Variant = data.get("versus_open_port")
	versus_open_port = ask if ask is bool else DEFAULT_OPEN_PORT
	var colours: Variant = RunePalette.NAMES.find_key(str(data.get("palette", "")))
	palette = RunePalette.Choice.PAINTED if colours == null else colours
	difficulty = CastTuning.difficulty_named(data.get("difficulty"))
	var chosen: Variant = data.get("keys")
	keys = KeyBindings.tidy(chosen if chosen is Dictionary else {})
	KeyBindings.apply(keys)
	_is_unkept = false
	apply_volume()
	apply_window()
	changed.emit()


## Writes the options to `path`, whole or not at all. If they cannot be
## written they are still to be kept, and keep() tries again.
func write() -> Error:
	var error := KeptFile.write(path, JSON.stringify(to_dict(), "\t"))
	if error != OK:
		_is_unkept = true
		push_warning("The options could not be saved to %s: %s" % [path, error_string(error)])
		return error
	_is_unkept = false
	return OK


## Takes the options from the file at `path`. Returns false if there is
## none, or if what is there cannot be read, and then the options are what
## they are before the player has chosen anything. A file that cannot be
## read is put aside, so that the next choice does not write over it.
func read() -> bool:
	KeptFile.recover(path)
	if not FileAccess.file_exists(path):
		reset()
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or json.data is not Dictionary:
		var aside := KeptFile.set_aside(path)
		if aside.is_empty():
			push_warning("The options at %s could not be read and will be ignored." % [path])
		else:
			push_warning("The options at %s could not be read and will be ignored. They have been put aside as %s." % [path, aside])
		reset()
		return false
	take(json.data)
	return true
