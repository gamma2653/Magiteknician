extends Transitionable

const MenuTones := preload("res://magiteknician/menus/menu_tones.gd")
## A place to cast with nothing at stake: pick a spell, cast it, read the
## verdict, cast it again.
##
## A training sphere stands beside the circle, and a finished cast lands on
## it as a cast lands on a foe in a duel: it is resolved by the duel's
## rules and shown by the duel's SpellShow, which sounds it as well.
## Nothing is at stake all the same. Before each cast the sphere is made
## whole again, and the caster is taken to have HURT_HEALTH, so that a
## mending always has something to mend.

## Where the training sphere stands, and how much smaller than a spell
## circle it is drawn: below the circle's left, clear of the circle, the
## panels and the spell bar.
const TARGET_AT := Vector2(80, 480)
const TARGET_SCALE := 0.25
## The health the caster is taken to have when each cast lands. It leaves
## room for the most that any mending mends.
const HURT_HEALTH := 50.0

@onready var circle: SpellCircle = $SpellCircle
@onready var spell_bar: SpellBar = %SpellBar
@onready var spell_info: SpellInfo = %SpellInfo
@onready var result_panel: ResultPanel = %ResultPanel

## The spells on offer. Left empty, the range offers every spell there is.
@export var spellbook: Spellbook

## What a finished cast lands on.
var target: PracticeTarget
## Shows a cast landing on the target, as a duel shows it landing on a foe.
var spell_show: SpellShow
## The caster, as the rules know them.
var me := Duelist.new(Duelist.SECOND_PERSON)

var _leaving: bool = false


func _ready() -> void:
	$HUD/FadeTransition.end_transition()
	spell_bar.spell_chosen.connect(_on_spell_chosen)
	_put_up_the_target()
	circle.cast_finished.connect(_on_cast_finished)
	if spellbook == null:
		spellbook = Spellbook.complete()
	spell_bar.spellbook = spellbook
	spell_bar.choose(0)
	# The spell bar is left silent: it is the bar a duel is fought with,
	# and is chosen from while the runes chime.
	MenuTones.give(self, [$HUD/Back])


func _on_spell_chosen(spell: Spell) -> void:
	circle.prepare(spell)
	spell_info.show_spell(spell)
	result_panel.clear()


func _on_cast_finished(spell: Spell, result: CastResult) -> void:
	result_panel.show_result(spell, result)
	land(spell, result)


## Lands a cast of `spell`, judged `result`, on the sphere: resolves it as a
## duel would and shows what it did. A cast that fizzled sputters where it
## was cast and goes nowhere, as in a duel. Returns what the cast did, or
## null on the way out of the range, when nothing more is shown.
func land(spell: Spell, result: CastResult) -> SpellOutcome:
	if _leaving or spell == null or result == null:
		return null
	target.mend()
	me.health = minf(HURT_HEALTH, me.max_health)
	var outcome := SpellResolver.resolve(spell, result, me, target.duelist)
	spell_show.show_outcome(outcome)
	return outcome


func _process(delta: float) -> void:
	advance(delta)


## Lets `seconds` pass for the caster and the sphere: a ward runs down,
## and a chill wears off.
func advance(seconds: float) -> void:
	me.advance(seconds)
	target.duelist.advance(seconds)


# Puts the sphere up beside the circle, and the show that lands casts on it
# over the two of them and under the HUD, as in a duel.
func _put_up_the_target() -> void:
	target = PracticeTarget.new()
	target.name = "Target"
	target.position = TARGET_AT
	target.scale = Vector2(TARGET_SCALE, TARGET_SCALE)
	add_child(target)
	move_child(target, circle.get_index() + 1)
	spell_show = SpellShow.new()
	spell_show.name = "SpellShow"
	add_child(spell_show)
	move_child(spell_show, target.get_index() + 1)
	spell_show.place(me, circle)
	spell_show.place(target.duelist, target)


func _on_back_pressed() -> void:
	_leaving = true
	circle.accepts_input = false
	$HUD/FadeTransition.start_transition()


func _on_fade_transition_timeout() -> void:
	# The same signal fires when the fade that opens the scene ends.
	if _leaving:
		get_tree().change_scene_to_packed(Loader.LEVELS["menu"]["main_menu"].call())
