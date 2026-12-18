class_name DuelStats
extends RefCounted
## What each side of a duel did, for the card at its end: how many casts
## each finished and how well, what got through, what was warded, mended
## and broken.
##
## It is counted from what each cast did and from nothing else, so it can
## be counted wherever that is known: from a duel here, from what a host
## says each cast did, from a recording played again, and from a duel that
## was left before it was over. Like the show, it has no say in the duel.


## What one side did. (Not named Side: that is a global enum in Godot,
## and in a type it would be taken for that.)
class SideFigures:
	## Casts finished, the fizzles among them.
	var casts: int = 0
	var fizzles: int = 0
	## Casts graded S.
	var flawless: int = 0
	## The quality of every cast finished, added up.
	var total_quality: float = 0.0
	## Damage of this side's that got through the foe's ward.
	var damage_dealt: float = 0.0
	## Damage at this side that its own ward soaked up.
	var damage_warded: float = 0.0
	## What this side's ward turned back on whoever struck it.
	var turned_back: float = 0.0
	## Health this side got back, by mending or by making a ward health.
	var healed: float = 0.0
	## Casts of the foe's that this side broke.
	var casts_broken: int = 0
	## The most casts in a row that this side kept in cadence, or 0 if
	## none followed the one before.
	var longest_cadence: int = 0

	## Mean quality of the casts finished, or 0 if there were none. As in
	## Duel.player_mean_quality(), a fizzle counts.
	func mean_quality() -> float:
		return 0.0 if casts == 0 else total_quality / casts


var player: Duelist
var opponent: Duelist
## What each side is headed by on the card: the duelist's name, unless it
## is said otherwise.
var player_heading: String = ""
var opponent_heading: String = ""
## What the player did, and what the opponent did.
var mine := SideFigures.new()
var theirs := SideFigures.new()
## How many casts were counted.
var counted: int = 0


func _init(player_: Duelist, opponent_: Duelist) -> void:
	player = player_
	opponent = opponent_
	player_heading = player_.display_name if player_ != null else ""
	opponent_heading = opponent_.display_name if opponent_ != null else ""


## What was done in `duel` so far, whether or not it is over.
static func of(duel: Duel) -> DuelStats:
	var stats := DuelStats.new(duel.player, duel.opponent)
	for outcome in duel.outcomes:
		stats.count(outcome)
	return stats


## True when neither side finished a cast.
func is_empty() -> bool:
	return mine.casts == 0 and theirs.casts == 0


## The side `duelist` is on, or null if they are in neither.
func side_of(duelist: Duelist) -> SideFigures:
	if duelist == null:
		return null
	if duelist == player:
		return mine
	if duelist == opponent:
		return theirs
	return null


## Counts what `outcome` did. A cast by somebody who is in neither side is
## passed over.
func count(outcome: SpellOutcome) -> void:
	var side := side_of(outcome.caster)
	if side == null:
		return
	counted += 1
	side.casts += 1
	if outcome.result != null:
		side.total_quality += outcome.result.quality
	if outcome.fizzled:
		side.fizzles += 1
		return
	if outcome.result.grade == CastResult.Grade.S:
		side.flawless += 1
	if outcome.result.cadence_links > 0:
		side.longest_cadence = maxi(side.longest_cadence, outcome.result.cadence_links + 1)
	# What an echo did is among the entries, and is the echoer's.
	for entry in outcome.entries:
		var on := side_of(entry.get("on"))
		match entry["kind"]:
			SpellEffect.Kind.DAMAGE:
				if on != side:
					side.damage_dealt += float(entry.get("through", 0.0))
				if on != null:
					# The ward that soaked the blow up, and turned part of it
					# back, is the struck side's.
					on.damage_warded += float(entry.get("absorbed", 0.0))
					on.turned_back += float(entry.get("reflected", 0.0))
				# What was turned back on the striker and soaked up by the
				# striker's own ward is the striker's warded.
				side.damage_warded += float(entry.get("reflected_warded", 0.0))
			SpellEffect.Kind.HEAL, SpellEffect.Kind.TRANSMUTE:
				# What came back, and not what was cast: nothing is healed at
				# full health.
				if on != null:
					on.healed += float(entry.get("amount", 0.0))
			SpellEffect.Kind.INTERRUPT:
				if entry.get("broke") != null:
					side.casts_broken += 1
