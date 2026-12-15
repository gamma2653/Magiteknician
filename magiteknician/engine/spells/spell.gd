@tool
class_name Spell
extends Resource
## A spell: the runes to strike, the rhythm to strike them in, and where
## they sit on the spell circle.
##
## A spell is data and nothing else. The same resource is what the player
## casts from, what an NPC casts from, and what gets named across the
## network, so it holds no nodes and no state.

enum School {
	ABJURATION,
	CONJURATION,
	EVOCATION,
	ENCHANTMENT,
	TRANSMUTATION,
	ILLUSION,
	NECROMANCY,
	DIVINATION,
}
enum Rank { NOVICE, APPRENTICE, ADEPT, EXPERT, MASTER }

const SCHOOL_NAMES: Dictionary[School, String] = {
	School.ABJURATION: "Abjuration",
	School.CONJURATION: "Conjuration",
	School.EVOCATION: "Evocation",
	School.ENCHANTMENT: "Enchantment",
	School.TRANSMUTATION: "Transmutation",
	School.ILLUSION: "Illusion",
	School.NECROMANCY: "Necromancy",
	School.DIVINATION: "Divination",
}
const RANK_NAMES: Dictionary[Rank, String] = {
	Rank.NOVICE: "Novice",
	Rank.APPRENTICE: "Apprentice",
	Rank.ADEPT: "Adept",
	Rank.EXPERT: "Expert",
	Rank.MASTER: "Master",
}

## Runes further than this from the centre of the circle are off the part
## of the screen set aside for casting.
const CIRCLE_RADIUS := 205.0
## How many hexadecimal digits a fingerprint() has.
const FINGERPRINT_LENGTH := 16

## Stable name used in save files and, later, network messages.
@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var school: School = School.EVOCATION
@export var rank: Rank = Rank.NOVICE
## The runes of the spell, in the order they are struck.
@export var strokes: Array[RuneStroke] = []
## Chi the caster pays to begin the spell. It is paid up front and is not
## returned if the cast fizzles or is abandoned.
@export_range(0.0, 100.0, 0.5, "or_greater") var chi_cost: float = 0.0
## What the spell does, at full potency.
@export var effects: Array[SpellEffect] = []


## The spell's rhythm: the tick of each stroke, in order. An empty stroke,
## as the inspector adds one, is passed over here and in everything below
## that reads the strokes, as it is when the spell is laid out on a circle.
func ticks() -> Array[int]:
	var result: Array[int] = []
	for stroke in _filled():
		result.append(stroke.tick)
	return result


## Ticks from the first stroke to the last. Multiplied by a caster's tempo,
## this is how long the spell takes them to cast.
func span_ticks() -> int:
	var filled := _filled()
	if filled.is_empty():
		return 0
	return filled[-1].tick - filled[0].tick


## The ticks from each stroke to the next, in order. It is the rhythm
## with the tempo taken out: "1 2 1 2" is short, long, short, long.
func gaps() -> Array[int]:
	var filled := _filled()
	var result: Array[int] = []
	for i in range(1, filled.size()):
		result.append(filled[i].tick - filled[i - 1].tick)
	return result


## The rhythm in a few figures, e.g. "3 3 2 2 2".
func rhythm_text() -> String:
	return " ".join(gaps().map(func (gap): return str(gap)))


## True if every stroke is as long after the last as every other. A spell
## that is not even has a rhythm to be learned.
func is_even() -> bool:
	var found := gaps()
	return found.is_empty() or found.min() == found.max()


## How many times each rune appears, keyed by rune type.
func rune_counts() -> Dictionary[Rune.Type, int]:
	var counts: Dictionary[Rune.Type, int] = {}
	for stroke in _filled():
		counts[stroke.rune] = counts.get(stroke.rune, 0) + 1
	return counts


## The spell's runes in the notation of the runebook, e.g. "δ + ρ ×3 + λ".
## Runes are listed in the order they first appear.
func formula() -> String:
	var counts := rune_counts()
	var parts: PackedStringArray = []
	for rune in counts:
		if counts[rune] == 1:
			parts.append(Rune.RuneToID[rune])
		else:
			parts.append("%s ×%d" % [Rune.RuneToID[rune], counts[rune]])
	return " + ".join(parts)


## Everything wrong with the spell as written. Empty when it can be cast.
## A spell drawn for one particular scene need not fit the spell circle;
## pass false to leave that check out.
func problems(must_fit_circle: bool = true) -> PackedStringArray:
	var found: PackedStringArray = []
	if id.is_empty():
		found.append("The spell has no id.")
	if strokes.is_empty():
		found.append("The spell has no strokes.")
		return found
	var previous_tick := -1
	# The first stroke that is there, which need not be the first slot.
	var first := true
	for i in strokes.size():
		var stroke := strokes[i]
		if stroke == null:
			found.append("Stroke %d is empty." % [i + 1])
			continue
		if first and stroke.tick != 0:
			found.append("The first stroke is on tick %d; a spell starts on tick 0." % [stroke.tick])
		if not first and stroke.tick <= previous_tick:
			found.append(
				"Stroke %d is on tick %d, which is not after tick %d of the stroke before it."
				% [i + 1, stroke.tick, previous_tick]
			)
		first = false
		previous_tick = stroke.tick
		if must_fit_circle and stroke.position.length() > CIRCLE_RADIUS:
			found.append(
				"Stroke %d is %d px from the centre; the circle's radius is %d px."
				% [i + 1, roundi(stroke.position.length()), roundi(CIRCLE_RADIUS)]
			)
	return found


func is_castable() -> bool:
	return problems().is_empty()


## What the spell does at the given potency, e.g. "22 damage".
func describe_effects(potency: float = 1.0) -> String:
	var parts: PackedStringArray = []
	for effect in effects:
		if effect != null:
			parts.append(effect.describe(potency))
	return ", ".join(parts)


## The rules of the spell in a few figures: the same for two spells that
## play out alike, and all but surely not for two that do not. It is made
## of what decides a cast and what comes of it: each stroke's rune, tick
## and place on the circle, what the spell costs, and each effect's kind,
## amount and duration. The name, the description, the school and the rank
## change nothing in a duel, and are left out.
##
## A recording keeps the fingerprint of each spell that was brought, so
## that it can say whether any of them has changed since.
func fingerprint() -> String:
	var parts: PackedStringArray = []
	for stroke in strokes:
		if stroke == null:
			parts.append("-")
		else:
			parts.append("s%d,%d,%.2f,%.2f" % [int(stroke.rune), stroke.tick, stroke.position.x, stroke.position.y])
	parts.append("c%.3f" % [chi_cost])
	for effect in effects:
		if effect == null:
			parts.append("-")
		else:
			parts.append("e%d,%.4f,%.3f" % [int(effect.kind), effect.amount, effect.duration])
	return ";".join(parts).sha256_text().left(FINGERPRINT_LENGTH)


## True when every rune sits inside the spell circle.
func fits_circle() -> bool:
	for stroke in strokes:
		if stroke != null and stroke.position.length() > CIRCLE_RADIUS:
			return false
	return true


# The strokes that are there: every one but the empty slots.
func _filled() -> Array[RuneStroke]:
	var found: Array[RuneStroke] = []
	for stroke in strokes:
		if stroke != null:
			found.append(stroke)
	return found


## Reads a spell off a train whose runes were placed in the editor.
## Positions are taken relative to `centre`, in the train's own space.
static func from_train(train: Train, centre: Vector2 = Vector2.ZERO) -> Spell:
	var spell := Spell.new()
	for rune in train.bound_runes:
		spell.strokes.append(RuneStroke.make(rune.rune_type, rune.unscaled_ticks, rune.position - centre))
	return spell


func _to_string() -> String:
	var name_ := display_name if not display_name.is_empty() else String(id)
	return "<Spell %s: %s>" % [name_, " ".join(strokes.map(func (stroke): return str(stroke)))]
