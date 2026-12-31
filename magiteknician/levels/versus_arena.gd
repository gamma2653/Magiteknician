extends Transitionable
## Where duels between two players are fought. It looks like the arena
## for duels against NPCs, and it is one of two machines showing the same
## duel: the host, which runs it, or the guest, which is told how it goes.

## Seconds between the arena opening and the duel beginning.
const COUNTDOWN_SECONDS := 3.0
const REMATCH_TEXT := "Rematch"
## What the card before the duel says of how casts are judged, to a player
## whose options have another difficulty. The host judges both sides'
## casts, so one difficulty has to hold for both, and it is the one every
## version of the game has: Normal. At Normal nothing is said of it, as in
## the duel arena.
const JUDGED_TEXT := "Both of you are judged at %s, whatever the options say."

@onready var player_circle: SpellCircle = $PlayerCircle
@onready var opponent_circle: SpellCircle = $OpponentCircle
@onready var spell_show: SpellShow = $SpellShow
@onready var hud: DuelHud = $HUD

## What carries the messages. The game's own link unless a test says
## otherwise.
var link: Node
## One of these two is made, according to which side this machine is.
var host: DuelHost
var guest: DuelGuest
## Writes the duel down, on the machine that runs it.
var recorder: DuelRecorder
## Keeps a copy of what the host writes down, on the machine that does not.
var guest_recorder: GuestRecorder
## Why the duel could not be recorded on this machine, or "" if it was, or
## is not over. It is said on the card at its end.
var unrecorded: String = ""

var me: Duelist
var foe: Duelist
var is_over: bool = false

var _countdown: float = COUNTDOWN_SECONDS
var _begun: bool = false
var _said_escalated: bool = false
# How many of the things the recorder has written down the guest has been
# sent.
var _notes_sent: int = 0
var _destination: String = ""
# What was said of how the duel went, for the card to go on saying it.
var _verdict: String = ""
var _i_won: bool = false
# What each side did, as it was when the duel ended, for the card to go on
# showing it. Null when it is not known.
var _stats: DuelStats
## What the guest counts of each side, from what the host says each cast
## did. The host counts from its own duel.
var guest_stats: DuelStats
# How many casts the host has said took effect. A host from before it said
# what each cast did sends only the line for the log, and what the guest
# has counted then falls short of it.
var _resolutions_heard: int = 0
# True on a guest whose arena opened after the host had begun the duel.
var _missed_the_start: bool = false
## True once I have asked to fight the duel again, and once they have.
var i_want_a_rematch: bool = false
var they_want_a_rematch: bool = false


func _ready() -> void:
	if link == null:
		link = Net
	me = Duelist.new(DuelProtocol.tidy_name(Session.versus_name, "Host" if Session.versus_is_host else "Guest"))
	me.spellbook = _book_of(Session.versus_spells if not Session.versus_spells.is_empty() else Settings.versus_spells)
	foe = Duelist.new(DuelProtocol.tidy_name(Session.versus_foe_name, "Guest" if Session.versus_is_host else "Host"))
	foe.spellbook = _book_of(Session.versus_foe_spells)

	if Session.versus_is_host:
		_set_up_as_host()
	else:
		_set_up_as_guest()

	spell_show.place(me, player_circle)
	spell_show.place(foe, opponent_circle)

	link.received.connect(_on_received)
	link.peer_left.connect(_on_peer_left)

	hud.spell_chosen.connect(player_circle.prepare)
	hud.fade_finished.connect(_on_fade_transition_timeout)
	hud.show_duelists(me, foe)
	hud.spell_bar.choose(0)
	hud.overlay.declined.connect(leave)
	hud.overlay.confirmed.connect(ask_for_a_rematch)
	opponent_circle.prepared.connect(hud.name_opponent_spell)
	opponent_circle.cast_finished.connect(func (_spell, _result): hud.name_opponent_spell(null))
	opponent_circle.cast_abandoned.connect(func (_spell): hud.name_opponent_spell(null))
	player_circle.cast_refused.connect(hud.refuse)
	_show_countdown()
	hud.fade_in()


# The spells with these ids, or every spell if there are none: a player
# from before there were loadouts does not say what they bring.
func _book_of(ids: Array[StringName]) -> Spellbook:
	if ids.is_empty():
		return Spellbook.complete()
	return Spellbook.of(ids)


func _exit_tree() -> void:
	link.received.disconnect(_on_received)
	link.peer_left.disconnect(_on_peer_left)


func _set_up_as_host() -> void:
	host = DuelHost.new()
	host.name = "Host"
	add_child(host)
	# The arena feeds the host its time, so that nothing happens during
	# the countdown.
	host.set_process(false)
	host.setup(me, foe, player_circle, opponent_circle)
	host.outgoing.connect(link.send)
	# A cast lost at its first stroke never began on the circle, which then
	# has nothing to say of its end.
	host.remote.cast_lost.connect(func (_spell, _refused): hud.name_opponent_spell(null))
	host.duel.spell_resolved.connect(func (outcome):
		hud.add_line(DuelProtocol.in_second_person(outcome.describe(), me.display_name))
	)
	host.duel.spell_resolved.connect(spell_show.show_outcome)
	# The host has the whole of the duel, and can write it down. The
	# guest has its own strokes and what it was told of the rest, so it is
	# sent what is written down here, as it is, and keeps a copy.
	recorder = DuelRecorder.new()
	recorder.watch(host.duel, "versus")
	recorder.finished.connect(func (recording): unrecorded = recording.keep_or_say_why(Session.replay_dir))
	recorder.noted.connect(func (_event): _send_notes())
	host.duel.finished.connect(func (winner, _loser): _finish(winner == me))


func _set_up_as_guest() -> void:
	guest = DuelGuest.new()
	guest.name = "Guest"
	add_child(guest)
	guest.setup(me, foe, player_circle, opponent_circle)
	guest.outgoing.connect(link.send)
	guest.display.cast_lost.connect(func (_spell, _refused): hud.name_opponent_spell(null))
	guest.mirror.resolved.connect(func (line, _by_me): hud.add_line(line))
	# The host says what each cast did, and it is shown here as there.
	guest.mirror.shown.connect(spell_show.show_outcome)
	guest_stats = DuelStats.new(me, foe)
	guest.mirror.shown.connect(guest_stats.count)
	guest.mirror.resolved.connect(func (_line, _by_me): _resolutions_heard += 1)
	# The host knows better than this machine what chi there is. A cast it
	# refuses is said to be refused, as one refused here is.
	guest.mirror.cast_lost.connect(func (spell, refused):
		if refused and spell != null:
			hud.refuse(spell)
	)
	# What the guest saw is not quite what the host decided, since each
	# side's strokes reach the other late. It keeps the host's recording.
	guest_recorder = GuestRecorder.new(me, foe)
	guest_recorder.watch(guest.mirror)
	guest_recorder.finished.connect(func (recording): unrecorded = recording.keep_or_say_why(Session.replay_dir))
	# After the copy has been kept, or not, so that the card can say which.
	guest.mirror.finished.connect(_finish)


func _process(delta: float) -> void:
	if is_over:
		return
	if not link.is_joined() and not _has_left():
		# They left before this arena opened, while the menu or the last
		# arena faded out, and nothing here heard them go.
		_on_peer_left()
		return
	if not _begun:
		if host != null:
			_countdown -= delta
			if _countdown <= 0.0:
				begin()
			else:
				_show_countdown()
		return
	if host != null:
		host.advance(delta)
	if not _said_escalated and elapsed_seconds() > Duel.ESCALATION_STARTS:
		_said_escalated = true
		hud.add_line(DuelHud.ESCALATION_LINE)


## Seconds the duel has been running, as far as this machine knows.
func elapsed_seconds() -> float:
	if host != null:
		return host.duel.elapsed_seconds
	return guest.mirror.elapsed_seconds


## What each side has done so far, with this machine's player headed as
## the card heads them, or null when it is not known: before the duel has
## begun, on a guest whose host did not say what each cast did, or on one
## that missed the start of it.
func duel_stats() -> DuelStats:
	if not _begun:
		return null
	var stats: DuelStats
	if host != null:
		stats = DuelStats.of(host.duel)
	elif _missed_the_start or guest_stats.counted < _resolutions_heard:
		return null
	else:
		stats = guest_stats
	stats.player_heading = Duelist.SECOND_PERSON
	return stats


## Begins the duel. The host does this when its countdown runs out, and
## the guest when the host says so.
func begin() -> void:
	if _begun:
		return
	_begun = true
	hud.overlay.hide()
	if host != null:
		link.send(DuelProtocol.go())
		host.begin()
		# The duel is decided by the rules of the host's spells, and the
		# guest's copy of the recording keeps them.
		link.send(DuelProtocol.rules(recorder.recording.fingerprints))
		# And the spells themselves, one to a message, so that its copy is
		# played with them as they were here.
		for id: String in recorder.recording.definitions:
			link.send(DuelProtocol.definition(id, recorder.recording.definitions[id]))
		_send_notes()
	else:
		guest.begin()


## Sends the guest what the recorder has written down that it has not yet
## been sent. Nothing goes before the duel has begun, when the guest may not
## be listening: what was written down in the countdown, the spell the host
## laid out, goes when it begins.
func _send_notes() -> void:
	if recorder == null or not _begun:
		return
	var events := recorder.recording.events
	while _notes_sent < events.size():
		link.send(DuelProtocol.noted(events[_notes_sent]))
		_notes_sent += 1


func _show_countdown() -> void:
	var brought := "They bring %s." % [_names_of(foe.spellbook)]
	if Settings.difficulty != CastTuning.Difficulty.NORMAL:
		brought += "\n" + (JUDGED_TEXT % [CastTuning.difficulty_name(CastTuning.Difficulty.NORMAL)])
	var text := "%s\nWaiting for the host." % [brought]
	if host != null:
		text = "%s\nThe duel begins in %d." % [brought, ceili(maxf(_countdown, 0.0))]
	hud.overlay.show_notice(foe.display_name, "against you", text)


func _names_of(book: Spellbook) -> String:
	if book.spells.size() > Loadout.SIZE:
		return "every spell"
	var names: PackedStringArray = []
	for spell in book.spells:
		names.append(spell.display_name)
	return ", ".join(names)


func _on_received(contents: Dictionary) -> void:
	var type := DuelProtocol.type_of(contents)
	if type == DuelProtocol.REMATCH:
		if is_over and not _has_left():
			they_want_a_rematch = true
			_settle_the_rematch()
		return
	if is_over:
		return
	if type == DuelProtocol.GO:
		if guest != null:
			begin()
		return
	if host != null:
		if _begun:
			host.receive(contents)
	else:
		if not _begun and type == DuelProtocol.SNAPSHOT and DuelProtocol.problems(contents).is_empty():
			# The host says the duel is under way before it sends the first of
			# these, so that was said while this arena was still opening. It is
			# said once, and to wait for it would be to wait for ever. What else
			# was sent before now is gone too, so the copy of the recording has
			# a piece missing.
			_missed_the_start = true
			guest_recorder.is_whole = false
			begin()
		guest.receive(contents)


func _on_peer_left() -> void:
	# A host whose guest has gone is still hosting. Nobody else is to come
	# in to a duel that is over: they would wait on it for ever.
	link.close()
	if is_over:
		# The duel is over and they have gone. There is nobody to fight
		# it again with.
		if not _verdict.is_empty() and _destination.is_empty():
			they_want_a_rematch = false
			i_want_a_rematch = false
			hud.overlay.show_result(_i_won, foe.display_name, "%s\n\n%s has left." % [_verdict, foe.display_name], "", _stats)
		return
	is_over = true
	player_circle.accepts_input = false
	player_circle.abandon()
	# A duel that had begun is told as it stood when they left. It is
	# recorded on neither side.
	var stats := duel_stats()
	var text := "There is nobody to fight."
	if _begun:
		text += "\n\nThe duel had lasted %d seconds." % [roundi(elapsed_seconds())]
		if stats != null:
			text += " This is how it stood."
	hud.overlay.show_notice(foe.display_name, "has left the duel", text, true, "", stats)


func _finish(i_won: bool) -> void:
	is_over = true
	hud.name_opponent_spell(null)
	opponent_circle.prepare(null)
	var text := "The duel lasted %d seconds.\nYou ended with %d health of %d, and %s with %d of %d." % [
		roundi(elapsed_seconds()),
		ceili(me.health), roundi(me.max_health),
		foe.display_name, ceili(foe.health), roundi(foe.max_health),
	]
	if guest_recorder != null and not guest_recorder.is_whole:
		unrecorded = GuestRecorder.NOT_WHOLE_TEXT
	if not unrecorded.is_empty():
		text += "\n\n" + unrecorded
	_verdict = text
	_i_won = i_won
	_stats = duel_stats()
	hud.overlay.show_result(i_won, foe.display_name, text, REMATCH_TEXT, _stats)


## Asks to fight the duel again. It is fought again once both have asked.
func ask_for_a_rematch() -> void:
	if not is_over or i_want_a_rematch or _verdict.is_empty() or _has_left():
		return
	i_want_a_rematch = true
	link.send(DuelProtocol.rematch())
	_settle_the_rematch()


func _settle_the_rematch() -> void:
	if i_want_a_rematch and they_want_a_rematch:
		# The link is kept, and the arena is come into afresh. The host's
		# counts down again, and the guest's waits for it.
		_go_to(Session.VERSUS_ARENA_SCENE)
		return
	var said := "You have asked to fight again. Waiting for %s." % [foe.display_name]
	if they_want_a_rematch:
		said = "%s asks to fight again." % [foe.display_name]
	hud.overlay.show_result(_i_won, foe.display_name, "%s\n\n%s" % [_verdict, said], "" if i_want_a_rematch else REMATCH_TEXT, _stats)


func _has_left() -> bool:
	return not _destination.is_empty()


## Lets go of the other player and goes back to the versus menu.
func leave() -> void:
	if _has_left():
		# On the way already. On the way to a rematch, letting go of the other
		# player now would have the next arena say that they had left.
		return
	link.close()
	_go_to(Session.VERSUS_MENU_SCENE)


func _go_to(scene_path: String) -> void:
	if not _destination.is_empty():
		return
	_destination = scene_path
	player_circle.accepts_input = false
	hud.fade_out()


func _on_fade_transition_timeout() -> void:
	# The same signal fires when the fade that opens the scene ends.
	if not _destination.is_empty():
		get_tree().change_scene_to_file(_destination)
