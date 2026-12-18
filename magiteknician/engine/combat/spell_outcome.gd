class_name SpellOutcome
extends RefCounted
## What a cast did once it was resolved. Made by SpellResolver.

var spell: Spell
var result: CastResult
var caster: Duelist
var target: Duelist
## One entry for each effect of the spell, in order. Each is a dictionary:
##   "kind": SpellEffect.Kind
##   "on": the Duelist it landed on
##   "amount": what was delivered, after scaling by potency
##   "absorbed": for damage, the part a ward soaked up
##   "through": for damage, the part that reached health
##   "reflected": for damage, the part the ward turned back on the caster
##   "reflected_warded": for damage, the part of what was turned back that
##     the caster's own ward soaked up
##   "broke_ward": true if it used up the ward it landed on
##   "echoed": for an echo, the Spell that was cast again, or null
##   "echo": true for an effect that came of an echo
##   "gave": for an exchange, the ward the target was left with
##   "took_ward": for an exchange, true if the target had a ward to take
##   "broke": for an interruption, the Spell it broke, or null
##   "landed": false for an effect that found nothing to act on
var entries: Array[Dictionary] = []

var fizzled: bool:
	get:
		return result == null or result.fizzled


## Total of `field` across entries of `kind`.
func total(kind: SpellEffect.Kind, field: String = "amount") -> float:
	var sum := 0.0
	for entry in entries:
		if entry["kind"] == kind:
			sum += float(entry.get(field, 0.0))
	return sum


func damage_dealt() -> float:
	return total(SpellEffect.Kind.DAMAGE, "through")


func damage_absorbed() -> float:
	return total(SpellEffect.Kind.DAMAGE, "absorbed")


func damage_reflected() -> float:
	return total(SpellEffect.Kind.DAMAGE, "reflected")


## True if the spell has an effect of `kind`.
func has(kind: SpellEffect.Kind) -> bool:
	for entry in entries:
		if entry["kind"] == kind:
			return true
	return false


## The spell this cast was an echo of, or null.
func spell_echoed() -> Spell:
	for entry in entries:
		if entry["kind"] == SpellEffect.Kind.ECHO and entry.get("echoed") != null:
			return entry["echoed"]
	return null


## The spell this cast broke, or null.
func spell_broken() -> Spell:
	for entry in entries:
		if entry["kind"] == SpellEffect.Kind.INTERRUPT and entry.get("broke") != null:
			return entry["broke"]
	return null


## The outcome as plain numbers and strings, to be sent to another
## machine. Who cast the spell and at whom is not in it: the two machines
## have different duelists for the same two players, and whoever sends it
## says whose cast it was.
func to_dict() -> Dictionary:
	var plain: Array = []
	for entry in entries:
		var broke: Spell = entry.get("broke")
		var echoed: Spell = entry.get("echoed")
		plain.append({
			"kind": int(entry["kind"]),
			"on_caster": entry.get("on") == caster,
			"amount": float(entry.get("amount", 0.0)),
			"absorbed": float(entry.get("absorbed", 0.0)),
			"through": float(entry.get("through", 0.0)),
			"reflected": float(entry.get("reflected", 0.0)),
			"reflected_warded": float(entry.get("reflected_warded", 0.0)),
			"landed": bool(entry.get("landed", true)),
			"broke": String(broke.id) if broke != null else "",
			"broke_ward": bool(entry.get("broke_ward", false)),
			"echoed": String(echoed.id) if echoed != null else "",
			"echo": bool(entry.get("echo", false)),
			"gave": float(entry.get("gave", 0.0)),
			"took_ward": bool(entry.get("took_ward", false)),
		})
	return {
		"spell": String(spell.id) if spell != null else "",
		"grade": int(result.grade) if result != null else int(CastResult.Grade.FIZZLE),
		"quality": result.quality if result != null else 0.0,
		"potency": result.potency if result != null else 0.0,
		"cadence_links": result.cadence_links if result != null else 0,
		"entries": plain,
	}


## The outcome that to_dict() made on another machine, as a cast by
## `caster_` at `target_`. It has what is needed to show the cast and to
## describe it. The strokes of the cast are not in it.
static func from_dict(data: Dictionary, caster_: Duelist, target_: Duelist) -> SpellOutcome:
	var outcome := SpellOutcome.new()
	outcome.caster = caster_
	outcome.target = target_
	outcome.spell = SpellLibrary.find(StringName(str(data.get("spell", ""))))
	# The cast's figures have the names CastResult.to_dict() gives them, and
	# are read by its rule: a grade that is none of them, or not a whole one,
	# is a fizzle, and a fizzle has no potency.
	outcome.result = CastResult.from_dict(data)
	var plain: Variant = data.get("entries", [])
	if plain is not Array:
		return outcome
	for entry: Variant in plain:
		if entry is not Dictionary:
			continue
		# The protocol checks an effect's kind and nothing else of it, so the
		# rest is read by the same rule as the cast: a number, or text that is
		# one, is taken, and anything else is read as if it were not written.
		# float() and bool() of null, a list or text would stop the read, and
		# the show with it. 0.5 is no kind, as 2.5 is no grade.
		var kind := _number(entry.get("kind"), NAN)
		if is_nan(kind) or kind != floorf(kind) or int(kind) not in SpellEffect.Kind.values():
			continue
		outcome.entries.append({
			"kind": int(kind) as SpellEffect.Kind,
			"on": caster_ if _flag(entry.get("on_caster"), false) else target_,
			"amount": _figure(entry.get("amount")),
			"absorbed": _figure(entry.get("absorbed")),
			"through": _figure(entry.get("through")),
			"reflected": _figure(entry.get("reflected")),
			"reflected_warded": _figure(entry.get("reflected_warded")),
			"landed": _flag(entry.get("landed"), true),
			"broke": _spell(entry.get("broke")),
			"broke_ward": _flag(entry.get("broke_ward"), false),
			"echoed": _spell(entry.get("echoed")),
			"echo": _flag(entry.get("echo"), false),
			"gave": _figure(entry.get("gave")),
			"took_ward": _flag(entry.get("took_ward"), false),
		})
	return outcome


# `value` as a number: one that is a number, or text that is one. Anything
# else, or a number too large to be one, is `otherwise`. It is the rule
# CastResult reads by.
static func _number(value: Variant, otherwise: float) -> float:
	var number := otherwise
	if value is float or value is int:
		number = float(value)
	elif value is String and (value as String).is_valid_float():
		number = (value as String).to_float()
	return number if is_finite(number) else otherwise


# What an effect delivered, as `value` says: never below 0, as nothing the
# resolver writes is, and 0 when it says nothing that is a number.
static func _figure(value: Variant) -> float:
	return maxf(_number(value, 0.0), 0.0)


# `value` if it is true or false, and otherwise `otherwise`. Text such as
# "false" is not false.
static func _flag(value: Variant, otherwise: bool) -> bool:
	if value is bool:
		return value
	return otherwise


# The spell whose id `value` is, or null. str() of what is not text is a
# name nobody wrote: of null, it is "<null>".
static func _spell(value: Variant) -> Spell:
	if value is not String or (value as String).is_empty():
		return null
	return SpellLibrary.find(StringName(value as String))


# `amount` as it is written: to the nearest whole number, but a sliver is 1
# and never 0, as the show writes it. Amounts are scaled by potency, so a
# ward or a blow is often a fraction.
static func _whole(amount: float) -> int:
	return 0 if amount <= 0.0 else maxi(roundi(amount), 1)


## The outcome in a line, for a combat log.
func describe() -> String:
	var who := caster.display_name if caster != null else "Someone"
	var whose := caster.possessive if caster != null else "Someone's"
	var what := spell.display_name if spell != null else "a spell"
	if fizzled:
		return "%s %s fizzled." % [whose, what]
	var parts: PackedStringArray = []
	for entry in entries:
		match entry["kind"]:
			SpellEffect.Kind.DAMAGE:
				var line := "%d damage" % [_whole(entry["through"])]
				if entry["absorbed"] > 0.0:
					line += " (%d warded)" % [_whole(entry["absorbed"])]
				if entry.get("reflected", 0.0) > 0.0:
					line += ", %d turned back" % [_whole(entry["reflected"])]
				parts.append(line)
			SpellEffect.Kind.WARD:
				# A ward wasted on a stronger one was not raised.
				if entry.get("landed", true):
					parts.append("a ward of %d" % [_whole(entry["amount"])])
			SpellEffect.Kind.HEAL:
				# Nor was anything healed at full health. A sliver healed is
				# written as 1, as the show writes it, and never as 0.
				if entry["amount"] > 0.0:
					parts.append("%d healed" % [maxi(roundi(entry["amount"]), 1)])
			SpellEffect.Kind.BATTER:
				if entry["landed"]:
					parts.append("%d off the ward" % [_whole(entry["amount"])])
			SpellEffect.Kind.INTERRUPT:
				if entry["broke"] != null:
					parts.append("broke %s" % [entry["broke"].display_name])
			SpellEffect.Kind.CHILL:
				parts.append("chilled")
			SpellEffect.Kind.REFLECT:
				if entry["landed"]:
					parts.append("turning back %d%%" % [roundi(entry["amount"] * 100.0)])
			SpellEffect.Kind.ECHO:
				if entry.get("echoed") != null:
					parts.append("echoing %s" % [entry["echoed"].display_name])
				else:
					parts.append("with nothing to echo")
			SpellEffect.Kind.TRANSMUTE:
				if entry["landed"]:
					parts.append("%d of the ward made health" % [maxi(roundi(entry["amount"]), 1)])
			SpellEffect.Kind.EXCHANGE:
				if entry["landed"]:
					parts.append("wards exchanged, a ward of %d for one of %d" % [_whole(entry["amount"]), _whole(entry.get("gave", 0.0))])
	var how := result.grade_name
	if result.cadence_links > 0:
		how = "%s, %d in cadence" % [how, result.cadence_links + 1]
	if parts.is_empty():
		return "%s cast %s (%s) to no effect." % [who, what, how]
	return "%s cast %s (%s): %s." % [who, what, how, ", ".join(parts)]
