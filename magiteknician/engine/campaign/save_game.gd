class_name SaveGame
extends RefCounted
## How far the player has got, as it is written to disk.
##
## The file is JSON: it can be read, and mended, in a text editor. Spells
## and opponents are named by id, so a save outlives changes to either.

const VERSION := 1

## The campaign this save belongs to.
var campaign_id: StringName = &""
## How many stages have been won. Stages are won in order, so this is also
## the index of the next one.
var stages_cleared: int = 0
## Ids of the spells the player knows, in the order they learned them.
var spell_ids: Array[StringName] = []
## Ids of the spells the player brings to a duel, in the order of their
## keys. See Loadout.
var loadout: Array[StringName] = []
## The best win against each opponent, keyed by opponent id. Each is a
## dictionary with "quality" (mean cast quality, 0 to 1) and "seconds".
var best: Dictionary = {}


## Notes a win against `opponent_id`. Returns true if it is a new best,
## which is judged on quality first and on time if the quality is equal.
func record_win(opponent_id: StringName, quality: float, seconds: float) -> bool:
	var key := String(opponent_id)
	var previous: Dictionary = best.get(key, {})
	var is_better := previous.is_empty() \
		or quality > float(previous.get("quality", 0.0)) \
		or (is_equal_approx(quality, float(previous.get("quality", 0.0))) \
			and seconds < float(previous.get("seconds", INF)))
	if is_better:
		best[key] = {"quality": quality, "seconds": seconds}
	return is_better


## The best win against `opponent_id`, or an empty dictionary.
func best_against(opponent_id: StringName) -> Dictionary:
	return best.get(String(opponent_id), {})


## The spells the player brings to a duel: those they chose, made fit
## to bring.
func bring() -> Array[StringName]:
	return Loadout.tidy(loadout, spell_ids)


## Learns the spell with this id, and brings it if there is room. Returns
## false, and changes nothing, if it is known already.
func learn(id: StringName) -> bool:
	if spell_ids.has(id):
		return false
	# What is brought is settled before the spell is known, so that a
	# player who has chosen nothing brings the spells in the order they
	# learned them.
	var brought := bring()
	spell_ids.append(id)
	loadout = Loadout.with_learned(brought, id)
	return true


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"campaign_id": String(campaign_id),
		"stages_cleared": stages_cleared,
		"spell_ids": spell_ids.map(func (id): return String(id)),
		"loadout": bring().map(func (id): return String(id)),
		"best": best.duplicate(true),
	}


static func from_dict(data: Dictionary) -> SaveGame:
	var save := SaveGame.new()
	save.campaign_id = StringName(str(data.get("campaign_id", "")))
	save.stages_cleared = maxi(int(_number(data.get("stages_cleared"), 0.0)), 0)
	var ids: Variant = data.get("spell_ids", [])
	if ids is Array:
		for id in ids:
			# A save mended by hand can know a spell twice. It is known once,
			# where it was first listed.
			var spell_id := StringName(str(id))
			if not save.spell_ids.has(spell_id):
				save.spell_ids.append(spell_id)
	# A save from before there were loadouts has none, and brings the
	# first few spells that were learned.
	var brought: Variant = data.get("loadout", [])
	save.loadout = Loadout.tidy(brought if brought is Array else [], save.spell_ids)
	var best_: Variant = data.get("best", {})
	if best_ is Dictionary:
		for key in best_:
			var entry: Variant = best_[key]
			if entry is Dictionary:
				save.best[str(key)] = {
					"quality": clampf(_number(entry.get("quality"), 0.0), 0.0, 1.0),
					"seconds": maxf(_number(entry.get("seconds"), 0.0), 0.0),
				}
	return save


# `value` as a number: one that is a number, or text that is one. Anything
# else, as a save mended by hand can have where a number belongs, is
# `otherwise`. int() and float() of null, a list or a dictionary give no
# number: they stop the read part-way, the save is taken for none, and a
# new game writes over it without asking. A number too large to be one,
# as 1e999 is read, is `otherwise` too: int() of it is no number anyone
# wrote, and a best of it cannot be shown.
static func _number(value: Variant, otherwise: float) -> float:
	var number := otherwise
	if value is float or value is int:
		number = float(value)
	elif value is String and (value as String).is_valid_float():
		number = (value as String).to_float()
	return number if is_finite(number) else otherwise


## Writes the save to `path`, whole or not at all: if it cannot all be
## written, the save that was there is left as it was. See KeptFile.
func write(path: String) -> Error:
	return KeptFile.write(path, JSON.stringify(to_dict(), "\t"))


## Reads the save at `path`. Returns null if there is none, or if what is
## there cannot be read. One that cannot be read is put aside, so that a
## new game, which asks before starting over only when there is a save to
## continue, does not write over it.
static func read(path: String) -> SaveGame:
	KeptFile.recover(path)
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK or json.data is not Dictionary:
		var aside := KeptFile.set_aside(path)
		if aside.is_empty():
			push_warning("The save at %s could not be read and will be ignored." % [path])
		else:
			push_warning("The save at %s could not be read and will be ignored. It has been put aside as %s." % [path, aside])
		return null
	return from_dict(json.data)
