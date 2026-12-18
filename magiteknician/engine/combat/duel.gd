class_name Duel
extends Node
## A duel between two casters.
##
## The duel owns the rules that involve both sides: chi is paid when a
## cast begins, a finished cast is resolved against the two duelists, and
## the first to run out of health loses. Both sides cast in real time and
## nothing takes turns, so finishing a spell sooner is its own reward.

## The duel is under way.
signal began
## A cast finished and took effect, or fizzled.
signal spell_resolved(outcome: SpellOutcome)
## `caster` tried to begin `spell` without the chi for it.
signal cast_refused(caster: Duelist, spell: Spell)
signal finished(winner: Duelist, loser: Duelist)
## The duel has gone on long enough that blows now land harder.
signal escalated

enum State { WAITING, RUNNING, OVER }

## A duel that lasts this long, in seconds, begins to escalate.
const ESCALATION_STARTS := 60.0
## How much harder blows land for each further second, as a share.
const ESCALATION_PER_SECOND := 1.0 / 60.0
## The least time let pass at once while a caster is overdue, in seconds,
## so that one with nothing to do just now does not hold the duel up.
const SHORTEST_STEP_SECONDS := 0.001

var state: State = State.WAITING
var player: Duelist
var opponent: Duelist
var player_circle: SpellCircle
var opponent_circle: SpellCircle
## Whoever casts for the opponent: an NPC, or a player on another machine.
var opponent_caster: Caster
## Whoever casts for the player's side, if it is not the player at the
## keyboard. With an NPC here a duel plays itself, which is how the balance
## of an opponent is tried.
var player_caster: Caster
var winner: Duelist
## How casts are judged when nothing is interfering. A chilled duelist is
## judged by a stricter copy of it.
var tuning: CastTuning = CastScorer.default_tuning()
## How forgiving the timing of each side's casts is: `tuning` widened or
## narrowed as CastTuning.at_difficulty() says. The duel arena gives the
## player the difficulty chosen in the options. An NPC is judged at Normal:
## it is given hands, and how well it casts follows, so a gentler judge
## would only make it stronger. A duel between two players is at Normal on
## both sides. Set them before setup().
var player_difficulty: CastTuning.Difficulty = CastTuning.Difficulty.NORMAL
var opponent_difficulty: CastTuning.Difficulty = CastTuning.Difficulty.NORMAL
## Seconds the duel has been running.
var elapsed_seconds: float = 0.0
## The verdict on every cast the player finished, in order.
var player_casts: Array[CastResult] = []
## The same for the opponent.
var opponent_casts: Array[CastResult] = []
## Everything that has taken effect, in order.
var outcomes: Array[SpellOutcome] = []


## Brings the two sides together. Nothing happens until begin().
## Pass `player_caster_` to have an NPC cast for the player's side.
func setup(
	player_: Duelist,
	opponent_: Duelist,
	player_circle_: SpellCircle,
	opponent_circle_: SpellCircle,
	opponent_caster_: Caster,
	player_caster_: Caster = null
) -> void:
	player = player_
	opponent = opponent_
	player_circle = player_circle_
	opponent_circle = opponent_circle_
	opponent_caster = opponent_caster_
	player_caster = player_caster_

	player_circle.accepts_input = false
	player_circle.gate = player.can_afford
	player_circle.cast_started.connect(_on_cast_started.bind(player))
	player_circle.cast_refused.connect(_on_cast_refused.bind(player))
	player_circle.cast_finished.connect(_on_cast_finished.bind(player, opponent))
	player_circle.cast_abandoned.connect(_on_player_cast_ended)

	opponent_circle.accepts_input = false
	opponent_circle.rearm_after_cast = false
	opponent_circle.show_tempo_guide = false
	opponent_circle.gate = opponent.can_afford
	opponent_circle.cast_started.connect(_on_cast_started.bind(opponent))
	opponent_circle.cast_refused.connect(_on_cast_refused.bind(opponent))
	opponent_circle.cast_finished.connect(_on_cast_finished.bind(opponent, player))

	for side in [[player, player_circle], [opponent, opponent_circle]]:
		var duelist: Duelist = side[0]
		var circle: SpellCircle = side[1]
		var judged_by := tuning_for(duelist)
		circle.tuning = judged_by
		duelist.precision_changed.connect(_on_precision_changed.bind(circle, judged_by))
		duelist.interrupted.connect(_on_interrupted.bind(duelist))
		circle.cast_abandoned.connect(func (_spell):
			duelist.casting = null
			duelist.cadence_links = 0
		)
		circle.cadence_lapsed.connect(func (): duelist.cadence_links = 0)

	opponent_caster.circle = opponent_circle
	opponent_caster.me = opponent
	opponent_caster.foe = player
	# The duel feeds the NPC its time, so the two never drift apart.
	opponent_caster.set_process(false)

	if player_caster != null:
		player_circle.show_tempo_guide = false
		opponent_circle.cast_abandoned.connect(_on_opponent_cast_ended)
		player_caster.circle = player_circle
		player_caster.me = player
		player_caster.foe = opponent
		player_caster.set_process(false)


func begin() -> void:
	if state != State.WAITING:
		return
	state = State.RUNNING
	if player_caster != null:
		player_caster.begin()
	else:
		player_circle.accepts_input = true
	opponent_caster.begin()
	began.emit()


func _process(delta: float) -> void:
	advance(delta)


## Lets `seconds` pass for everyone in the duel.
##
## Time is let pass up to each moment a caster means to act, and the caster
## acts then. So what the two sides cast lands in the order it was made,
## however long the step: not the opponent's first because it is told of
## the time first. And a ward lapses, chi comes back and the duel escalates
## before a stroke made after it, and not after.
func advance(seconds: float) -> void:
	if state != State.RUNNING or seconds <= 0.0:
		return
	var left := seconds
	while state == State.RUNNING and left > 0.0:
		var step := minf(left, maxf(_seconds_until_a_caster_acts(), SHORTEST_STEP_SECONDS))
		_let_pass(step)
		left -= step


# The soonest either caster means to act, in seconds, or INF.
func _seconds_until_a_caster_acts() -> float:
	var soonest := opponent_caster.seconds_until_due()
	if player_caster != null:
		soonest = minf(soonest, player_caster.seconds_until_due())
	return soonest


# Lets `seconds` pass in one piece.
func _let_pass(seconds: float) -> void:
	var was_escalated := has_escalated()
	elapsed_seconds += seconds
	if has_escalated() and not was_escalated:
		escalated.emit()
	player.advance(seconds)
	opponent.advance(seconds)
	# A caster with nothing due in this time is brought up to its end first,
	# so that what the other does then (a cast it breaks, a spell it begins)
	# finds it at that moment and not at the start of the step. A caster due
	# within a microsecond of the end, the grain of its clock, is not, so a
	# tie still goes to the opponent.
	var player_side_waits := player_caster != null \
		and player_caster.seconds_until_due() > seconds + 0.000001
	if player_side_waits:
		player_caster.advance(seconds)
	opponent_caster.advance(seconds)
	if player_caster != null and not player_side_waits and state == State.RUNNING:
		player_caster.advance(seconds)


func is_over() -> bool:
	return state == State.OVER


## The state of the duel as a message for the other machine, on which the
## opponent here is the player.
func snapshot() -> Dictionary:
	return DuelProtocol.snapshot(player, opponent, elapsed_seconds)


## What damage is multiplied by at this point in the duel. It is 1 for the
## first minute and climbs after it, doubling by the end of the second.
## Two careful casters could otherwise ward and mend for ever.
func damage_scale() -> float:
	return 1.0 + maxf(elapsed_seconds - ESCALATION_STARTS, 0.0) * ESCALATION_PER_SECOND


func has_escalated() -> bool:
	return elapsed_seconds > ESCALATION_STARTS


## How `duelist`'s casts are judged when nothing is interfering: `tuning`
## at the difficulty of their side. At any difficulty but Normal it is a
## new copy.
func tuning_for(duelist: Duelist) -> CastTuning:
	return tuning.at_difficulty(player_difficulty if duelist == player else opponent_difficulty)


func player_won() -> bool:
	return state == State.OVER and winner == player


## Mean quality of the casts the player finished, or 0 if there were none.
func player_mean_quality() -> float:
	return _mean_quality(player_casts)


## Mean quality of the casts the opponent finished, or 0 if there were none.
func opponent_mean_quality() -> float:
	return _mean_quality(opponent_casts)


static func _mean_quality(casts: Array[CastResult]) -> float:
	if casts.is_empty():
		return 0.0
	var total := 0.0
	for cast in casts:
		total += cast.quality
	return total / casts.size()


# A chill narrows the windows from wherever the difficulty put them.
func _on_precision_changed(precision: float, circle: SpellCircle, judged_by: CastTuning) -> void:
	circle.tuning = judged_by if is_equal_approx(precision, 1.0) else judged_by.stricter(precision)


func _on_interrupted(_spell: Spell, duelist: Duelist) -> void:
	if duelist == opponent:
		opponent_caster.interrupt()
	elif player_caster != null:
		player_caster.interrupt()
	else:
		player_circle.abandon()


func _on_cast_started(spell: Spell, caster: Duelist) -> void:
	caster.pay_for(spell)
	caster.casting = spell
	if caster == player:
		# What the player is casting can be read off their circle, and the
		# NPC is allowed to read it.
		opponent_caster.foe_spell = spell
	elif player_caster != null:
		player_caster.foe_spell = spell


func _on_cast_refused(spell: Spell, caster: Duelist) -> void:
	cast_refused.emit(caster, spell)


func _on_player_cast_ended(_spell: Spell) -> void:
	opponent_caster.foe_spell = null


func _on_opponent_cast_ended(_spell: Spell) -> void:
	if player_caster != null:
		player_caster.foe_spell = null


func _on_cast_finished(spell: Spell, result: CastResult, caster: Duelist, target: Duelist) -> void:
	caster.casting = null
	caster.cadence_links = result.cadence_links
	if state != State.RUNNING:
		return
	if caster == player:
		opponent_caster.foe_spell = null
		player_casts.append(result)
	else:
		opponent_casts.append(result)
		if player_caster != null:
			player_caster.foe_spell = null
	var outcome := SpellResolver.resolve(spell, result, caster, target, damage_scale())
	if not outcome.fizzled:
		# What an echo echoed is what was cast, for the next echo.
		var echoed := outcome.spell_echoed()
		if echoed != null:
			caster.last_spell = echoed
		elif not outcome.has(SpellEffect.Kind.ECHO):
			caster.last_spell = spell
	outcomes.append(outcome)
	spell_resolved.emit(outcome)
	if target.is_defeated():
		_finish(caster, target)
	elif caster.is_defeated():
		_finish(target, caster)


func _finish(winner_: Duelist, loser: Duelist) -> void:
	state = State.OVER
	winner = winner_
	opponent_caster.halt()
	if player_caster != null:
		player_caster.halt()
	player_circle.accepts_input = false
	player_circle.abandon()
	finished.emit(winner, loser)
