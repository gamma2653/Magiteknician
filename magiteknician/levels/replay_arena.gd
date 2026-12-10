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
@onready var progress: Label = %Progress
@onready var changes: Label = %Changes

var recording: DuelRecording
var _destination: String = ""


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
	# The tones go by what the buttons do, and Back is the lowest, as it
	# is in every menu. Slower and Faster are one control and share one.
	MenuTones.give(self, [pause_button, [slower_button, faster_button], again_button, $HUD/Strip/Back])

	if recording == null or not recording.problems().is_empty():
		var why := "There is no recording here that can be played."
		if recording != null:
			why = "This recording cannot be played. %s" % [" ".join(recording.problems())]
		hud.overlay.show_notice("Nothing to watch", "", why, true)
		strip.hide()
		player.set_process(false)
		hud.fade_in()
		return
	# A spell that has changed since is played as it is now. That is said for
	# as long as the recording plays. Not knowing is said in the list, and
	# not here.
	if not recording.changed_spells().is_empty():
		changes.text = recording.spell_changes()
		changes.show()
	player.setup(recording, player_circle, opponent_circle)
	_begin()
	hud.fade_in()


func _process(_delta: float) -> void:
	if player.duel != null:
		progress.text = progress_text()


## How fast it is being played and how far it has got, e.g. "1× · 0:12 of 0:48".
func progress_text() -> String:
	return "%s× · %s of %s" % [
		String.num(player.speed, 2).trim_suffix(".0"),
		_clock(player.duel.elapsed_seconds), _clock(recording.seconds),
	]


func _begin() -> void:
	var duel := player.duel
	hud.combat_log.clear()
	hud.show_duelists(duel.player, duel.opponent, recording.title_of(DuelRecording.OPPONENT))
	hud.spell_bar.hide()
	hud.chosen_spell.text = ""
	hud.name_opponent_spell(null)
	hud.overlay.hide()
	spell_show.marks.clear()
	spell_show.place(duel.player, player_circle)
	spell_show.place(duel.opponent, opponent_circle)
	duel.spell_resolved.connect(spell_show.show_outcome)
	duel.spell_resolved.connect(func (outcome): hud.add_line(outcome.describe()))
	duel.escalated.connect(func (): hud.add_line(DuelHud.ESCALATION_LINE))
	player.is_paused = false
	pause_button.text = PAUSE_TEXT
	player.begin()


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
	if duel.is_over():
		hud.overlay.show_result(duel.player_won(), duel.opponent.display_name, text, AGAIN_TEXT)
	else:
		# Nobody won. Defeat would say that the player lost.
		hud.overlay.show_notice(UNFINISHED_TEXT, "against %s" % [duel.opponent.display_name], text, true, AGAIN_TEXT)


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
	# It is played by the rules as they are now, and has not gone as it went.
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
