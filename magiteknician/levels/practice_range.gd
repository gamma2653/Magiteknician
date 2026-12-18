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
##
## Drill casts the spell on the circle PracticeDrill.ROUNDS times over and
## keeps score, above the circle as it goes and in a summary when it ends.
## It ends after its last cast, when it is stopped, or when another spell
## is chosen; a cast part-way through then is given up and not counted.
##
## A drill that ran all its casts may set the best of its spell, which is
## kept from one visit to the next (see DrillBests). The best of the spell
## on the circle is shown above it while no drill is under way, the best
## to beat while one is, and the summary says what the drill made of it.

## Where the training sphere stands, and how much smaller than a spell
## circle it is drawn: below the circle's left, clear of the circle, the
## panels and the spell bar.
const TARGET_AT := Vector2(80, 480)
const TARGET_SCALE := 0.25
## The health the caster is taken to have when each cast lands. It leaves
## room for the most that any mending mends.
const HURT_HEALTH := 50.0
## What the drill button says when it would begin a drill, and when it
## would stop one.
const DRILL_TEXT := "Drill"
const STOP_TEXT := "Stop drill"
## What the button under a drill's summary says. It drills the spell that
## is on the circle, which is another if another was chosen.
const AGAIN_TEXT := "Drill %s"
## What is said under Back of how the casts are judged, when it is not as
## the game was tuned.
const JUDGED_TEXT := "Judged at %s"
## What the summary adds when a new best could not be written.
const UNSAVED_TEXT := "It could not be saved, so it is kept only until you leave the range."

@onready var circle: SpellCircle = $SpellCircle
@onready var spell_bar: SpellBar = %SpellBar
@onready var spell_info: SpellInfo = %SpellInfo
@onready var result_panel: ResultPanel = %ResultPanel
@onready var drill_button: Button = %Drill
@onready var drill_status: Label = %DrillStatus
@onready var drill_best: Label = %DrillBest
@onready var drill_summary: PanelContainer = %DrillSummary
@onready var drill_title: Label = %DrillTitle
@onready var drill_body: Label = %DrillBody
@onready var drill_again: Button = %DrillAgain
@onready var drill_close: Button = %DrillClose
@onready var difficulty_label: Label = %Difficulty

## The spells on offer. Left empty, the range offers every spell there is.
@export var spellbook: Spellbook

## What a finished cast lands on.
var target: PracticeTarget
## Shows a cast landing on the target, as a duel shows it landing on a foe.
var spell_show: SpellShow
## The caster, as the rules know them.
var me := Duelist.new(Duelist.SECOND_PERSON)
## The drill under way, or null.
var drill: PracticeDrill
## The drill that ended last, whose summary is or was shown, or null.
var last_drill: PracticeDrill
## What came of the best when the last drill ended, as DrillBests.record()
## says.
var last_outcome: Dictionary = {}
## The best drill of each spell, read as the range opens.
var bests: DrillBests
## Where the bests are kept: Session.drill_bests_path as the range opened.
var bests_path: String = ""
## Why the bests could not be written the last time they were, or OK.
var bests_error: Error = OK
## The difficulty the circle judges at. A drill is judged at it, and a
## best is kept for each.
var judged_at: CastTuning.Difficulty = CastTuning.Difficulty.NORMAL

var _leaving: bool = false


func _ready() -> void:
	$HUD/FadeTransition.end_transition()
	bests_path = Session.drill_bests_path
	bests = DrillBests.read(bests_path)
	judge_at(Settings.difficulty)
	spell_bar.spell_chosen.connect(_on_spell_chosen)
	_put_up_the_target()
	circle.cast_finished.connect(_on_cast_finished)
	circle.cast_abandoned.connect(_on_cast_abandoned)
	if spellbook == null:
		spellbook = Spellbook.complete()
	spell_bar.spellbook = spellbook
	spell_bar.choose(0)
	_show_drill()
	# The spell bar sounds for itself, as it does in a duel: see spell_bar.gd.
	MenuTones.give(self, [$HUD/Back, drill_button, drill_again, drill_close])


## Has the circle judge casts at `difficulty`, and says so under Back when
## it is not Normal. The range does this as it opens, at the difficulty
## chosen in the options.
func judge_at(difficulty: CastTuning.Difficulty) -> void:
	circle.tuning = CastScorer.default_tuning().at_difficulty(difficulty)
	judged_at = difficulty
	difficulty_label.text = "" if difficulty == CastTuning.Difficulty.NORMAL else JUDGED_TEXT % [CastTuning.difficulty_name(difficulty)]
	_show_drill()


func _on_spell_chosen(spell: Spell) -> void:
	# The bar says a spell was chosen even when it is the one on the circle.
	# Choosing the drilled spell again is not choosing another: the drill
	# goes on, and a cast part-way through is given up and counted, as Esc
	# gives it up, so that it is no free way to begin a bad cast again.
	if drill != null and spell == drill.spell:
		circle.prepare(spell)
		return
	# A drill is of one spell, so choosing another ends it. It is let go
	# first, so that the cast the circle gives up is not counted.
	var ended := drill
	drill = null
	_close_summary()
	circle.prepare(spell)
	spell_info.show_spell(spell)
	result_panel.clear()
	if ended != null:
		_end_drill(ended)
	else:
		_show_drill()


func _on_cast_finished(spell: Spell, result: CastResult) -> void:
	result_panel.show_result(spell, result)
	land(spell, result)
	if drill == null or _leaving:
		return
	drill.take(result)
	_after_a_cast()


func _on_cast_abandoned(_spell: Spell) -> void:
	if drill == null or _leaving:
		return
	drill.give_up()
	_after_a_cast()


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


## Begins a drill of `rounds` casts of the spell on the circle, and plays
## its rhythm once. A cast in progress is given up first, and not counted.
## The drill keeps a beat of its own: its first cast follows nothing in
## cadence, however well it would follow a cast made before the drill.
## Returns false if there is no spell to drill or the range is being left.
func start_drill(rounds: int = PracticeDrill.ROUNDS) -> bool:
	if _leaving or circle.spell == null:
		return false
	_close_summary()
	drill = null
	circle.abandon()
	# abandon() drops the beat only of a cast in progress. Between casts the
	# last one's beat is still alive, and would lend its cadence bonus to a
	# cast that is not the drill's.
	circle.cadence.drop()
	drill = PracticeDrill.new(circle.spell, rounds)
	drill.difficulty = judged_at
	drill.best = bests.best_of(circle.spell, judged_at, drill.rounds)
	if drill.best.is_empty():
		drill.outgrown = bests.kept_best(circle.spell, judged_at)
	result_panel.clear()
	circle.demonstrate()
	_show_drill()
	return true


## Ends the drill under way before its last cast, and shows what it came
## to if anything was cast. A cast in progress is given up, and not
## counted. Returns the drill that was ended, or null if there was none.
func stop_drill() -> PracticeDrill:
	var ended := drill
	if ended == null:
		return null
	drill = null
	circle.abandon()
	_end_drill(ended)
	return ended


# A cast of the drill has been counted: the drill goes on, or is over.
func _after_a_cast() -> void:
	if not drill.is_over():
		_show_drill()
		return
	var ended := drill
	drill = null
	_end_drill(ended)


func _end_drill(ended: PracticeDrill) -> void:
	last_drill = ended
	# Only a drill that ran all its casts can set a best: record() sees to it.
	last_outcome = bests.record(ended)
	if last_outcome.get("is_new", false):
		_keep_bests()
	_show_drill()
	if ended.casts_done() > 0:
		_open_summary(ended)


# Writes the bests. If they cannot be written they are still kept here,
# and written with the next best.
func _keep_bests() -> void:
	bests_error = bests.write(bests_path)
	if bests_error != OK:
		push_warning("The best drills could not be saved to %s: %s" % [bests_path, error_string(bests_error)])


## What the summary of `ended`, the drill that ended last, says: what it
## came to, and what it made of the best.
func summary_of(ended: PracticeDrill) -> String:
	var said := "%s\n%s" % [ended.summary_text(), DrillBests.verdict(ended, last_outcome)]
	if last_outcome.get("is_new", false) and bests_error != OK:
		said += "\n" + UNSAVED_TEXT
	return said


# Shows the summary of `ended` over the circle, which takes no strokes
# while it is up.
func _open_summary(ended: PracticeDrill) -> void:
	drill_title.text = ended.summary_title()
	drill_body.text = summary_of(ended)
	var spell := circle.spell
	drill_again.text = AGAIN_TEXT % [spell.display_name] if spell != null else DRILL_TEXT
	drill_again.disabled = spell == null
	drill_summary.visible = true
	circle.accepts_input = false


func _close_summary() -> void:
	drill_summary.visible = false
	circle.accepts_input = not _leaving


# Has the drill button and the line above the circle say what the drill is
# doing, and while there is none, what the best drill of the spell on the
# circle is.
func _show_drill() -> void:
	var drilling := drill != null
	drill_button.text = STOP_TEXT if drilling else DRILL_TEXT
	drill_button.disabled = _leaving or (not drilling and circle.spell == null)
	drill_status.text = drill.status_text() if drilling else ""
	drill_best.text = "" if drilling or _leaving or bests == null else bests.line_for(circle.spell, judged_at)


func _on_drill_pressed() -> void:
	if drill != null:
		stop_drill()
	else:
		start_drill()


func _on_drill_again_pressed() -> void:
	start_drill()


func _on_drill_close_pressed() -> void:
	_close_summary()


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
	# A drill is dropped on the way out, and nothing is said of it.
	drill = null
	# The summary goes too. On the way out the circle stays deaf.
	_close_summary()
	_show_drill()
	$HUD/FadeTransition.start_transition()


func _on_fade_transition_timeout() -> void:
	# The same signal fires when the fade that opens the scene ends.
	if _leaving:
		get_tree().change_scene_to_packed(Loader.LEVELS["menu"]["main_menu"].call())
