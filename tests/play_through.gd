extends Node
## Plays the game from the main menu, through real changes of scene, and
## exits with a status code.
##
##   godot --headless --path . res://tests/play_through.tscn
##
## The tests in test_*.gd check each screen on its own and ask where it
## means to go next. None of them can follow it there, because changing
## scene would replace the test runner. This does follow: it sits at the
## root of the tree, above the scenes that come and go, and drives them.
##
## Main menu, New Game, the campaign, a duel won, back to the campaign,
## Continue, the practice range, the versus menu, the replay of the duel
## that was won, the options, and back.

const SAVE_PATH := "user://play_through_save.json"
const SETTINGS_PATH := "user://play_through_settings.json"
const REPLAY_DIR := "user://play_through_replays"
const DRILL_BESTS_PATH := "user://play_through_drill_bests.json"
## How long to wait for a scene to arrive, in milliseconds.
const PATIENCE_MSEC := 8000
## A fade takes a second. Wait it out before touching the scene under it.
const FADE_SECONDS := 1.1
## Seconds a tick lasts when this script casts.
const SECONDS_PER_TICK := 0.1
## The longest the whole play-through may take, in seconds by the clock on
## the wall. It usually takes under a minute. A script error ends the
## function it happens in, so without this, one in the middle of the
## play-through would leave the game running for ever.
const PLAY_PATIENCE_SECONDS := 240

var failures: int = 0
var _catcher := TestErrorCatcher.new()
var _finished := false


func _ready() -> void:
	# Scenes save as they would in play, and must not write over a real save.
	Session.save_path = SAVE_PATH
	DirAccess.remove_absolute(SAVE_PATH)
	# Nor over what the player has chosen in the options.
	Session.replay_dir = REPLAY_DIR
	_forget_replays()
	Settings.path = SETTINGS_PATH
	DirAccess.remove_absolute(SETTINGS_PATH)
	Settings.reset()
	# Nor over the best drills: the practice range reads them as it opens,
	# and puts aside a file it cannot read.
	Session.drill_bests_path = DRILL_BESTS_PATH
	DirAccess.remove_absolute(DRILL_BESTS_PATH)
	# An error in a scene it passes through fails the play-through, as an
	# error during a test fails the test.
	OS.add_logger(_catcher)
	get_tree().create_timer(PLAY_PATIENCE_SECONDS, true, false, true).timeout.connect(_on_out_of_patience)
	# Move to the root, to outlive the scenes that are about to come and go.
	get_parent().remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	_play.call_deferred()


func _play() -> void:
	await get_tree().process_frame
	get_tree().change_scene_to_file(Session.MAIN_MENU_SCENE)
	var menu := await _arrive_at("MainMenu")
	_check(menu.get_node("ButtonManager/Continue").disabled, "Continue is greyed out when there is no save")

	menu._on_new_game_pressed()
	var campaign := await _arrive_at("CampaignMenu")
	_check(Session.save != null and Session.save.stages_cleared == 0, "a new game starts at the beginning")
	_check(campaign.selected == 0, "the campaign opens on the first duel")

	campaign._on_duel_pressed()
	var arena := await _arrive_at("DuelArena")
	var first := Session.campaign.stage(0)
	_check(arena.opponent == first.opponent, "the first duel is against the first opponent")
	_check(arena.duel.player.spellbook.ids() == Session.campaign.starting_spell_ids, "the player brings the starting spells")
	arena.overlay.confirm.pressed.emit()
	_check(arena.duel.state == Duel.State.RUNNING, "Begin starts the duel")

	await _win(arena)
	_check(arena.duel.player_won(), "the player won the duel")
	_check(arena.overlay.confirm.text == "Continue", "a win in the campaign offers Continue")
	for spell in first.rewards():
		_check("You have learned %s." % [spell.display_name] in arena.overlay.body.text, "the verdict says %s was learned" % [spell.display_name])

	arena.overlay.confirm.pressed.emit()
	campaign = await _arrive_at("CampaignMenu")
	_check(Session.save.stages_cleared == 1, "progress has moved on")
	_check(campaign.selected == 1, "the campaign opens on the second duel")
	_check(campaign.spells_button.text == "Spells: 4 of 6", "the spell that was won is brought to the next")
	campaign._on_spells_pressed()
	campaign.loadout.picker.button_of(&"ward").pressed.emit()
	campaign.loadout.done.pressed.emit()
	_check(campaign.spells_button.text == "Spells: 3 of 6" and not Session.save.bring().has(&"ward"), "a spell can be left behind")
	_check(campaign.CLEARED_MARK in campaign.stage_list.get_child(0).text, "the first duel is marked as won")
	var on_disk := SaveGame.read(SAVE_PATH)
	_check(on_disk != null and on_disk.stages_cleared == 1, "and the save on disk says so")

	campaign._on_back_pressed()
	menu = await _arrive_at("MainMenu")
	_check(not menu.get_node("ButtonManager/Continue").disabled, "Continue is offered once there is a save")

	menu._on_continue_pressed()
	campaign = await _arrive_at("CampaignMenu")
	_check(campaign.selected == 1, "Continue comes back to the second duel")
	_check(campaign.spells_button.text == "Spells: 3 of 6", "and to the spells that were chosen")
	campaign._on_back_pressed()
	menu = await _arrive_at("MainMenu")

	menu._on_practice_pressed()
	var practice := await _arrive_at("PracticeRange")
	_check(practice.spell_bar.spell_count() == SpellLibrary.all().size(), "the practice range offers every spell")
	var fire_bolt := SpellLibrary.find(&"fire_bolt")
	practice.spell_bar.choose_spell(fire_bolt)
	var from := Time.get_ticks_usec()
	for stroke in fire_bolt.strokes:
		practice.circle.strike(stroke.rune, stroke.position, from + stroke.tick * 250_000)
	_check(practice.spell_show.count_of(SpellMark.Kind.STREAK) == 1, "a cast in the practice range lands on its training sphere")
	# And the range is left while the spell is still on its way.
	practice._on_back_pressed()
	menu = await _arrive_at("MainMenu")

	menu._on_versus_pressed()
	var versus := await _arrive_at("VersusMenu")
	_check(versus.link == Net, "the versus menu uses the game's own link")
	versus._on_back_pressed()
	menu = await _arrive_at("MainMenu")

	menu._on_replays_pressed()
	var replays := await _arrive_at("ReplaysMenu")
	_check(replays.recordings.size() == 1, "the duel that was won was recorded")
	_check(replays.heading.text == "Victory against %s" % [first.opponent.display_name], "and says who won it")
	replays._on_watch_pressed()
	var watching := await _arrive_at("ReplayArena")
	watching.player.speed = 4.0
	var patience := Time.get_ticks_msec() + PATIENCE_MSEC * 3
	while not watching.player.is_over() and Time.get_ticks_msec() < patience:
		await get_tree().process_frame
	_check(watching.player.is_over(), "the recording plays to its end")
	_check(watching.player.duel.player_won(), "and comes out as the duel did")
	_check(watching.hud.overlay.visible and watching.hud.overlay.confirm.text == "Watch again", "and offers to be watched again")
	watching._on_back_pressed()
	replays = await _arrive_at("ReplaysMenu")
	replays._on_back_pressed()
	menu = await _arrive_at("MainMenu")

	menu._on_options_pressed()
	var options := await _arrive_at("Options")
	_check(options.ring.button_pressed, "the options open on the cursor the game comes with")
	options.brush.pressed.emit()
	_check(GameCursor.picture() == Loader.RESOURCES["img"]["cursor"]["brush"], "choosing the brush changes the cursor there and then")
	options._on_back_pressed()
	await _arrive_at("MainMenu")
	_check(GameCursor.is_brush(), "and it is still the brush in the main menu")
	Settings.read()
	_check(Settings.cursor == Settings.Cursor.BRUSH, "and the choice is on disk")

	menu = get_tree().current_scene
	menu._on_practice_pressed()
	practice = await _arrive_at("PracticeRange")
	_check(GameCursor.look == GameCursor.Look.RETICLE and GameCursor.hotspot() == GameCursor.BRUSH_HOTSPOT, "the brush aims with its tip in the practice range")
	practice._on_back_pressed()
	await _arrive_at("MainMenu")
	_finish()


## Tidies up, says how it went and ends the game. It does so once: at the
## end, at the first scene that does not arrive, or when time is up.
func _finish() -> void:
	if _finished:
		return
	_finished = true
	_check_for_errors()
	OS.remove_logger(_catcher)
	for path in [SAVE_PATH, SETTINGS_PATH, DRILL_BESTS_PATH]:
		DirAccess.remove_absolute(path)
		# And what was put aside, or left part-written, beside them.
		DirAccess.remove_absolute(path + KeptFile.WRITING)
		DirAccess.remove_absolute(path + KeptFile.UNREADABLE)
	_forget_replays()
	DirAccess.remove_absolute(REPLAY_DIR)
	print("")
	print("play-through: %s" % ["passed" if failures == 0 else "%d failed" % [failures]])
	get_tree().quit(0 if failures == 0 else 1)


## Each engine or script error since the last look is a failure.
func _check_for_errors() -> void:
	for error in _catcher.take_errors():
		_check(false, "engine error: %s" % [error])


func _on_out_of_patience() -> void:
	if _finished:
		return
	_check(false, "the play-through finished within %d seconds" % [PLAY_PATIENCE_SECONDS])
	_finish()


func _forget_replays() -> void:
	for path in DuelRecording.paths_in(REPLAY_DIR):
		DirAccess.remove_absolute(path)


## Casts Fire Bolt at the arena's opponent, in time, until the duel ends.
func _win(arena: Node) -> void:
	var fire_bolt := SpellLibrary.find(&"fire_bolt")
	for attempt in 40:
		if arena.duel.is_over():
			return
		if arena.duel.player.can_afford(fire_bolt):
			arena.spell_bar.choose_spell(fire_bolt)
			for i in fire_bolt.strokes.size():
				var stroke := fire_bolt.strokes[i]
				if i > 0:
					var gap := stroke.tick - fire_bolt.strokes[i - 1].tick
					await get_tree().create_timer(gap * SECONDS_PER_TICK).timeout
				arena.player_circle.strike(stroke.rune, stroke.position, Time.get_ticks_usec())
		await get_tree().create_timer(0.3).timeout


## Waits for the scene called `scene_name` to be the current one and for
## the fade that opens it to finish. If it never comes, that is a failure,
## and the play-through ends there.
func _arrive_at(scene_name: String) -> Node:
	var deadline := Time.get_ticks_msec() + PATIENCE_MSEC
	while Time.get_ticks_msec() < deadline:
		var current := get_tree().current_scene
		if current != null and current.name == scene_name and current.is_node_ready():
			await get_tree().create_timer(FADE_SECONDS).timeout
			print("  at    %s" % [scene_name])
			_check_for_errors()
			return current
		await get_tree().process_frame
	var current := get_tree().current_scene
	_check(false, "arrived at %s (still at %s)" % [scene_name, "nothing" if current == null else String(current.name)])
	# What comes next was meant for the scene that never came, and would
	# only fail for that. The game ends at the end of this frame, so the
	# timer below never runs out and nothing after this is done.
	_finish()
	await get_tree().create_timer(PATIENCE_MSEC / 1000.0).timeout
	return current


func _check(passed: bool, what: String) -> void:
	if not passed:
		failures += 1
	print("  %s  %s" % ["pass" if passed else "FAIL", what])
