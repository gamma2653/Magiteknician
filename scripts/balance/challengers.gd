extends RefCounted
## The stand-ins the balance report sends against each stage of the
## campaign: a player at three degrees of practice, played by an NPC.
##
## Like any NPC they are given hands and not a quality to cast at, and how
## well they cast follows. Their minds are those of the stand-ins in the
## campaign's tests, and their bodies a player's.

## The challengers, from the least practised to the most.
const NAMES: Array[String] = ["beginner", "practised", "adept"]

## The hands of each: the length of a tick in microseconds, the timing
## error in ticks, and the chance of going on in the beat of the last cast.
## The beginner and the practised player have the ticks and timing errors
## of the campaign's tests' stand-ins. Those never go on in the beat of the
## last cast; the practised player here sometimes does.
const HANDS := {
	"beginner": [450_000, 0.13, 0.0],
	"practised": [340_000, 0.075, 0.3],
	"adept": [280_000, 0.04, 0.6],
}

## The challengers bring what a player who has never chosen brings to the
## stage: what they began with, and each spell won while there was room.
const KEPT := "kept"
## The challengers bring every spell a player knows by the stage, which can
## be more than may be brought.
const KNOWN := "known"


## The challenger called `challenger_name`, one of NAMES, bringing
## `spell_ids`.
static func make(challenger_name: String, spell_ids: Array[StringName]) -> Opponent:
	var hands: Array = HANDS[challenger_name]
	var stand_in := Opponent.new()
	stand_in.id = StringName(challenger_name)
	stand_in.display_name = title_of(challenger_name)
	stand_in.spell_ids.assign(spell_ids)
	# A player's body, as the duel arena gives it.
	var body := Duelist.new()
	stand_in.max_health = body.max_health
	stand_in.max_chi = body.max_chi
	stand_in.chi_per_second = body.chi_per_second
	stand_in.profile = CasterProfile.make(hands[0], hands[1], 0.3, 0.02)
	stand_in.profile.cadence = hands[2]
	stand_in.profile.think_seconds_min = 1.0
	stand_in.profile.think_seconds_max = 1.6
	stand_in.profile.caution = 0.7
	return stand_in


## The name of the challenger as the report writes it.
static func title_of(challenger_name: String) -> String:
	return challenger_name.capitalize()


## What a challenger brings to the stage at `stage_index` of `campaign`:
## KEPT or KNOWN, as `what` says.
static func brought_to(campaign: Campaign, stage_index: int, what: String) -> Array[StringName]:
	if what == KNOWN:
		return campaign.spell_ids_after(stage_index)
	# As Session.new_game() begins the campaign and a won stage goes on
	# with it.
	var save := SaveGame.new()
	save.spell_ids = campaign.starting_spell_ids.duplicate()
	save.loadout = save.bring()
	for index in mini(stage_index, campaign.stage_count()):
		for spell in campaign.stage(index).rewards():
			save.learn(spell.id)
	return save.bring()


## How `who` casts and what they have to cast with, in a line.
static func describe(who: Opponent) -> String:
	var profile := who.profile
	return "%s: a tick of %d ms, a timing error of %s ticks, in cadence %d%% of the time; %d health, %d chi, %.1f chi a second" % [
		who.display_name,
		roundi(profile.usec_per_tick / 1000.0),
		str(profile.timing_error),
		roundi(profile.cadence * 100.0),
		roundi(who.max_health),
		roundi(who.max_chi),
		who.chi_per_second,
	]
