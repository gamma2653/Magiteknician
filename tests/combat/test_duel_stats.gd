extends TestCase
## DuelStats: what each side of a duel did, as the card at its end says.

const BEAT := 300_000

var caster: Duelist
var target: Duelist
var stats: DuelStats


func before_each() -> void:
	caster = Duelist.new("Caster")
	target = Duelist.new("Target")
	stats = DuelStats.new(caster, target)


## A verdict on `spell` cast with every stroke on the beat.
func _flawless(spell: Spell) -> CastResult:
	var ticks := spell.ticks()
	var times := []
	for tick in ticks:
		times.append(int(tick * BEAT))
	return CastScorer.score(ticks, times)


## Casts `id` flawlessly, by `by` at `at`, and counts what it did.
func _cast(id: StringName, by: Duelist, at: Duelist) -> SpellOutcome:
	var spell := SpellLibrary.find(id)
	var outcome := SpellResolver.resolve(spell, _flawless(spell), by, at)
	stats.count(outcome)
	return outcome


func test_nothing_counted_is_nothing_done() -> void:
	assert_true(stats.is_empty())
	assert_eq(stats.mine.casts, 0)
	assert_almost_eq(stats.mine.mean_quality(), 0.0)
	assert_eq(stats.player_heading, "Caster")
	assert_eq(stats.opponent_heading, "Target")


func test_a_blow_is_counted_for_the_side_that_struck_it() -> void:
	var outcome := _cast(&"fire_bolt", caster, target)
	var blow := SpellLibrary.find(&"fire_bolt").effects[0].amount
	assert_false(stats.is_empty())
	assert_eq(stats.mine.casts, 1)
	assert_eq(stats.mine.fizzles, 0)
	assert_eq(stats.mine.flawless, 1 if outcome.result.grade == CastResult.Grade.S else 0)
	assert_eq(outcome.result.grade, CastResult.Grade.S, "a cast on the beat is flawless")
	assert_almost_eq(stats.mine.mean_quality(), outcome.result.quality)
	assert_almost_eq(stats.mine.damage_dealt, blow, 0.0001)
	assert_eq(stats.theirs.casts, 0)
	assert_almost_eq(stats.theirs.damage_dealt, 0.0)
	assert_almost_eq(stats.theirs.damage_warded, 0.0)


func test_what_a_ward_soaks_up_is_counted_for_the_side_behind_it() -> void:
	_cast(&"ward", target, caster)
	_cast(&"fire_bolt", caster, target)
	var held := SpellLibrary.find(&"ward").effects[0].amount
	var blow := SpellLibrary.find(&"fire_bolt").effects[0].amount
	assert_eq(stats.theirs.casts, 1)
	assert_almost_eq(stats.theirs.damage_warded, held, 0.0001)
	assert_almost_eq(stats.mine.damage_dealt, blow - held, 0.0001, "only what got through is dealt")
	assert_almost_eq(stats.theirs.turned_back, 0.0)


func test_what_a_ward_turns_back_is_counted_for_the_side_behind_it() -> void:
	_cast(&"bulwark", target, caster)
	_cast(&"fire_bolt", caster, target)
	var blow := SpellLibrary.find(&"fire_bolt").effects[0].amount
	assert_almost_eq(stats.theirs.damage_warded, blow, 0.0001)
	assert_almost_eq(stats.theirs.turned_back, blow * 0.3, 0.0001)
	assert_almost_eq(stats.mine.damage_dealt, 0.0, 0.0001, "nothing got past the bulwark")
	assert_eq(DuelOverlay.stats_rows(stats)[5], PackedStringArray(["Warded", "0", "16, 5 turned back"]))


func test_what_is_turned_back_onto_a_ward_is_warded_by_the_side_behind_that_ward() -> void:
	_cast(&"ward", caster, target)
	_cast(&"bulwark", target, caster)
	var blow := SpellLibrary.find(&"fire_bolt").effects[0].amount
	var held := SpellLibrary.find(&"ward").effects[0].amount
	var outcome := _cast(&"fire_bolt", caster, target)
	assert_almost_eq(outcome.entries[0]["reflected"], blow * 0.3, 0.0001)
	assert_almost_eq(outcome.entries[0]["reflected_warded"], blow * 0.3, 0.0001, "all of it, on the striker's ward")
	assert_almost_eq(caster.health, 100.0, 0.0001)
	assert_almost_eq(caster.ward, held - blow * 0.3, 0.0001)
	assert_almost_eq(stats.mine.damage_warded, blow * 0.3, 0.0001)
	assert_almost_eq(stats.mine.turned_back, 0.0)
	assert_almost_eq(stats.theirs.damage_warded, blow, 0.0001)
	assert_almost_eq(stats.theirs.turned_back, blow * 0.3, 0.0001)

	# The guest, told by message, counts it the same.
	var me := Duelist.new("Target")
	var foe := Duelist.new("Caster")
	var told := DuelStats.new(me, foe)
	var message: Dictionary = DuelProtocol.through_json(outcome.to_dict())
	told.count(SpellOutcome.from_dict(message, foe, me))
	assert_almost_eq(told.theirs.damage_warded, blow * 0.3, 0.0001)
	assert_almost_eq(told.mine.damage_warded, blow, 0.0001)


func test_nothing_is_warded_of_what_is_turned_back_on_a_striker_with_no_ward() -> void:
	_cast(&"bulwark", target, caster)
	var outcome := _cast(&"fire_bolt", caster, target)
	assert_gt(outcome.entries[0]["reflected"], 0.0)
	assert_almost_eq(outcome.entries[0]["reflected_warded"], 0.0)
	assert_almost_eq(stats.mine.damage_warded, 0.0)


func test_a_fizzle_is_a_cast_finished_that_did_nothing() -> void:
	var fire_bolt := SpellLibrary.find(&"fire_bolt")
	stats.count(SpellResolver.resolve(fire_bolt, CastResult.fizzle(), caster, target))
	assert_eq(stats.mine.casts, 1)
	assert_eq(stats.mine.fizzles, 1)
	assert_eq(stats.mine.flawless, 0)
	assert_almost_eq(stats.mine.damage_dealt, 0.0)
	assert_almost_eq(stats.mine.mean_quality(), 0.0)
	var rows := DuelOverlay.stats_rows(stats)
	assert_eq(rows[1], PackedStringArray(["Casts finished", "1, 1 fizzled", "0"]))
	assert_eq(rows[2], PackedStringArray(["Mean quality", "0%", "–"]))


func test_what_is_mended_is_what_came_back() -> void:
	caster.health = 95.0
	_cast(&"mend", caster, target)
	assert_almost_eq(stats.mine.healed, 5.0, 0.0001, "no more than was missing")
	assert_almost_eq(stats.theirs.healed, 0.0)


func test_a_broken_cast_is_counted_for_the_side_that_broke_it() -> void:
	target.casting = SpellLibrary.find(&"fire_bolt")
	_cast(&"flinch", caster, target)
	assert_eq(stats.mine.casts_broken, 1)
	_cast(&"flinch", caster, target)
	assert_eq(stats.mine.casts_broken, 1, "there was nothing being cast the second time")
	assert_eq(stats.mine.casts, 2)


func test_the_longest_cadence_is_kept() -> void:
	var fire_bolt := SpellLibrary.find(&"fire_bolt")
	for links in [2, 1]:
		var result := _flawless(fire_bolt)
		result.cadence_links = links
		stats.count(SpellResolver.resolve(fire_bolt, result, caster, target))
	assert_eq(stats.mine.longest_cadence, 3, "three casts in a row, the first and the two that followed it")
	assert_eq(stats.theirs.longest_cadence, 0)
	assert_eq(DuelOverlay.stats_rows(stats)[8], PackedStringArray(["Longest cadence", "3 in a row", "–"]))


func test_what_an_echo_does_is_the_echoers() -> void:
	_cast(&"fire_bolt", target, caster)
	# A duel keeps what each side last cast; resolving by hand does not.
	target.last_spell = SpellLibrary.find(&"fire_bolt")
	var echo := _cast(&"echo", caster, target)
	assert_gt(echo.damage_dealt(), 0.0)
	assert_almost_eq(stats.mine.damage_dealt, echo.damage_dealt(), 0.0001)
	assert_eq(stats.mine.casts, 1)
	assert_eq(stats.theirs.casts, 1)


func test_a_cast_by_somebody_else_is_passed_over() -> void:
	var stranger := Duelist.new("Stranger")
	var fire_bolt := SpellLibrary.find(&"fire_bolt")
	stats.count(SpellResolver.resolve(fire_bolt, _flawless(fire_bolt), stranger, target))
	assert_true(stats.is_empty())
	assert_eq(stats.counted, 0)


func test_what_a_host_says_is_counted_as_it_was_done() -> void:
	# The guest is the target here. It has duelists of its own, and is told
	# what each cast did as a message.
	var me := Duelist.new("Target")
	var foe := Duelist.new("Caster")
	var told := DuelStats.new(me, foe)
	var done: Array[SpellOutcome] = [
		_cast(&"ward", target, caster),
		_cast(&"fire_bolt", caster, target),
		_cast(&"fire_bolt", caster, target),
	]
	for outcome in done:
		var message: Dictionary = DuelProtocol.through_json(outcome.to_dict())
		var by_me := outcome.caster == target
		told.count(SpellOutcome.from_dict(message, me if by_me else foe, foe if by_me else me))
	assert_eq(told.mine.casts, stats.theirs.casts)
	assert_eq(told.theirs.casts, stats.mine.casts)
	assert_eq(told.theirs.flawless, stats.mine.flawless)
	assert_almost_eq(told.theirs.damage_dealt, stats.mine.damage_dealt, 0.0001)
	assert_almost_eq(told.mine.damage_warded, stats.theirs.damage_warded, 0.0001)
	assert_almost_eq(told.theirs.mean_quality(), stats.mine.mean_quality(), 0.0001)
