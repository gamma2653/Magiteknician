extends Transitionable
## Where a recording of a duel is watched. It looks like the arena the
## duel was fought in, with nothing to cast and a strip of buttons where
## the spells were.

const PAUSE_TEXT := "Pause"
const PLAY_TEXT := "Play"
const AGAIN_TEXT := "Watch again"
## The heading of the card at the end of a recording in which nobody won.
const UNFINISHED_TEXT := "Not finished"
## Said at the end of a recording that ends, as the duel did, before
## anybody had won.
const ENDS_UNFINISHED := "The recording ends before either of them had won."
## How far the buttons either side of the slider go back or on, in seconds.
const SKIP_SECONDS := 10.0

const MenuTones := preload("res://magiteknician/menus/menu_tones.gd")

@onready var player_circle: SpellCircle = $PlayerCircle
@onready var opponent_circle: SpellCircle = $OpponentCircle
@onready var spell_show: SpellShow = $SpellShow
@onready var player: ReplayPlayer = $Player
@onready var hud: DuelHud = $HUD
@onready var strip: HBoxContainer = %Strip
@onready var pause_button: Button = %Pause
@onready var slower_button: Button = %Slower
@onready var faster_button: Button = %Faster
@onready var again_button: Button = %Again
@onready var earlier_button: Button = %Earlier
@onready var later_button: Button = %Later
@onready var seek_slider: HSlider = %Seek
@onready var progress: Label = %Progress
@onready var changes: Label = %Changes

var recording: DuelRecording
var _destination: String = ""
# True while the slider is held. It goes where it is put when it is let go.
var _dragging: bool = false
# How far into the duel it was when it set off for another moment.
var _sought_from: float = 0.0
# What was resolved on the way to another moment, each as [outcome,
# seconds into the duel], to be shown once it is there.
var _passed: Array = []


func _ready() -> void:
	recording = Session.replay
	hud.fade_finished.connect(_on_fade_transition_timeout)
	hud.overlay.confirmed.connect(_on_again_pressed)
	hud.overlay.declined.connect(leave)
	# There is nothing to choose, and the number keys choose nothing.
	hud.spell_bar.hide()
	hud.spell_bar.set_process_unhandled_input(false)
	hud.get_node("InputLegend").hide()
	player_circle.accepts_input = false
	player_circle.prepared.connect(_name_players_spell)
	opponent_circle.prepared.connect(hud.name_opponent_spell)
	# The host of a versus duel can cast a spell again without laying it out
	# again. In the guest's recording the host is the opponent, and each of
	# its casts is named as it begins, as it was in the duel.
	opponent_circle.cast_started.connect(hud.name_opponent_spell)
	opponent_circle.cast_finished.connect(func (_spell, _result): hud.name_opponent_spell(null))
	opponent_circle.cast_abandoned.connect(func (_spell): hud.name_opponent_spell(null))
	player.finished.connect(_on_finished)
	# Whenever a duel is made to play on, even on the way to a moment.
	player.duel_made.connect(_follow)
	player.seek_began.connect(_on_seek_began)
	player.sought.connect(_on_sought)
	# The tones go by what the buttons do, and Back is the lowest, as it
	# is in every menu. Slower and Faster are one control and share one,
	# and the buttons that go back and on say how it goes on too.
	MenuTones.give(self, [pause_button, [slower_button, faster_button, earlier_button, later_button], again_button, $HUD/Strip/Back])

	if recording == null or not recording.problems().is_empty():
		var why := "There is no recording here that can be played."
		if recording != null:
			why = "This recording cannot be played. %s" % [" ".join(recording.problems())]
		hud.overlay.show_notice("Nothing to watch", "", why, true)
		strip.hide()
		player.set_process(false)
		hud.fade_in()
		return
	# Which spells are not as they are now, and whether each is played as it
	# was or as it is. That is said for as long as the recording plays. Not
	# knowing is said in the list, and not here.
	var said := recording.spell_changes()
	if recording.knows_its_spells and not said.is_empty():
		changes.text = said
		changes.show()
	seek_slider.max_value = maxf(recording.seconds, 0.0)
	player.setup(recording, player_circle, opponent_circle)
	_begin()
	hud.fade_in()


func _process(_delta: float) -> void:
	if player.duel != null:
		progress.text = progress_text()
		if not _dragging:
			seek_slider.set_value_no_signal(player.duel.elapsed_seconds)


## How fast it is being played and how far it has got, e.g. "1× · 0:12 of 0:48".
## While the slider is held, how far it would get.
func progress_text() -> String:
	var at: float = seek_slider.value if _dragging else player.duel.elapsed_seconds
	return "%s× · %s of %s" % [
		String.num(player.speed, 2).trim_suffix(".0"),
		_clock(at), _clock(recording.seconds),
	]


## Goes to `seconds` into the recording.
func seek_to(seconds: float) -> void:
	if player.duel == null or not _destination.is_empty():
		return
	player.seek(seconds)
	seek_slider.set_value_no_signal(player.duel.elapsed_seconds)


func _begin() -> void:
	player.is_paused = false
	pause_button.text = PAUSE_TEXT
	player.begin()


## Shows `duel`, which the recording is now played on from its beginning.
func _follow(duel: Duel) -> void:
	hud.combat_log.clear()
	hud.show_duelists(duel.player, duel.opponent, recording.title_of(DuelRecording.OPPONENT))
	hud.spell_bar.hide()
	hud.chosen_spell.text = ""
	hud.name_opponent_spell(null)
	hud.overlay.hide()
	# The duelists of the duel before are shown no more, nor their wards.
	spell_show.clear()
	spell_show.place(duel.player, player_circle)
	spell_show.place(duel.opponent, opponent_circle)
	duel.spell_resolved.connect(_on_spell_resolved)
	duel.spell_resolved.connect(func (outcome): hud.add_line(outcome.describe()))
	duel.escalated.connect(func (): hud.add_line(DuelHud.ESCALATION_LINE))


func _on_spell_resolved(outcome: SpellOutcome) -> void:
	if player.is_seeking:
		# Shown once it is there, as far through as it would be by then.
		_passed.append([outcome, player.duel.elapsed_seconds])
		return
	spell_show.show_outcome(outcome)


func _on_seek_began() -> void:
	_passed.clear()
	_sought_from = player.duel.elapsed_seconds


## It is at another moment. Nothing that happened on the way is heard, and
## what would still be showing of it is shown, as far through as it would
## be had it been watched.
func _on_sought(_seconds: float) -> void:
	# Each rune chimed as it was struck on the way.
	for circle: SpellCircle in [player_circle, opponent_circle]:
		circle.expected.mute_audio()
	var now := Time.get_ticks_usec()
	var at := player.duel.elapsed_seconds
	# What was showing went on, as far as it went. Going back, there is
	# nothing: the show was cleared for the duel begun again.
	var gone := maxf(at - _sought_from, 0.0)
	for mark in spell_show.marks:
		mark.born_usec -= _usec(gone)
	for passed: Array in _passed:
		spell_show.show_outcome(passed[0], now - _usec(at - float(passed[1])))
	_passed.clear()
	spell_show.age(now)
	for mark in spell_show.marks:
		# It would have been heard as it was born.
		if mark.is_born(now):
			mark.is_announced = true
	spell_show.observe()
	spell_show.queue_redraw()


## How long `seconds` of the duel take to watch at the speed it is played
## at, in microseconds.
func _usec(seconds: float) -> int:
	return int(seconds / player.speed * 1_000_000.0)


func _name_players_spell(spell: Spell) -> void:
	hud.chosen_spell.text = "%s\n%s" % [spell.display_name, spell.describe_effects()]


func _on_finished() -> void:
	var duel := player.duel
	var parts: PackedStringArray = []
	var ending := ending_text()
	if not ending.is_empty():
		parts.append(ending)
	parts.append("The duel lasted %d seconds.\n%s ended with %d health of %d, and %s with %d of %d." % [
		roundi(duel.elapsed_seconds),
		duel.player.display_name, ceili(duel.player.health), roundi(duel.player.max_health),
		duel.opponent.display_name, ceili(duel.opponent.health), roundi(duel.opponent.max_health),
	])
	var text := "\n\n".join(parts)
	# What each side did in the duel as it was played now, which is what was
	# watched.
	var stats := DuelStats.of(duel)
	if duel.is_over():
		hud.overlay.show_result(duel.player_won(), duel.opponent.display_name, text, AGAIN_TEXT, stats)
	else:
		# Nobody won. Defeat would say that the player lost.
		hud.overlay.show_notice(UNFINISHED_TEXT, "against %s" % [duel.opponent.display_name], text, true, AGAIN_TEXT, stats)


## What is said of how the recording ended, above the figures: that
## nobody had won, or, if it has ended otherwise than the duel did, how
## that ended. Empty when it ended as the duel did, with a winner.
func ending_text() -> String:
	var duel := player.duel
	var now := -1
	if duel.is_over():
		now = DuelRecording.PLAYER if duel.player_won() else DuelRecording.OPPONENT
	if now == recording.winner:
		return ENDS_UNFINISHED if now == -1 else ""
	# It is played by the rules as they are now, or with a spell as it is now,
	# and has not gone as it went.
	if recording.winner == -1:
		return "When it was fought, it was left before either of them had won."
	return "When it was fought, %s won." % [recording.name_of(recording.winner)]


func _on_pause_pressed() -> void:
	player.is_paused = not player.is_paused
	pause_button.text = PLAY_TEXT if player.is_paused else PAUSE_TEXT


func _on_slower_pressed() -> void:
	player.change_speed(false)


func _on_faster_pressed() -> void:
	player.change_speed(true)


func _on_earlier_pressed() -> void:
	if player.duel != null:
		seek_to(player.duel.elapsed_seconds - SKIP_SECONDS)


func _on_later_pressed() -> void:
	if player.duel != null:
		seek_to(player.duel.elapsed_seconds + SKIP_SECONDS)


## Put where it was clicked, or turned with the wheel. While it is held,
## nothing is gone to until it is let go: going back would fight the duel
## again from the beginning at every step.
func _on_seek_value_changed(value: float) -> void:
	if not _dragging:
		seek_to(value)


func _on_seek_drag_started() -> void:
	_dragging = true


func _on_seek_drag_ended(_value_changed: bool) -> void:
	_dragging = false
	seek_to(seek_slider.value)


func _on_again_pressed() -> void:
	player.restart()
	_begin()


func _on_back_pressed() -> void:
	leave()


## Goes back to the list of recordings.
func leave() -> void:
	_go_to(Session.REPLAYS_SCENE)


func _go_to(scene_path: String) -> void:
	if not _destination.is_empty():
		return
	_destination = scene_path
	player.is_paused = true
	hud.fade_out()


func _on_fade_transition_timeout() -> void:
	# The same signal fires when the fade that opens the scene ends.
	if not _destination.is_empty():
		get_tree().change_scene_to_file(_destination)


static func _clock(seconds: float) -> String:
	var whole := maxi(floori(seconds), 0)
	return "%d:%02d" % [whole / 60, whole % 60]
