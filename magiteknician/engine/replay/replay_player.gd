class_name ReplayPlayer
extends Node
## Plays a recording of a duel.
##
## It fights the duel again. There is a real duel, with real duelists, the
## spells the recording kept and the rules as they are, and the strokes
## that were recorded are made on its spell circles at the times they were
## made. What follows from them is worked out afresh, and comes out as it
## did.
##
## Time is let pass exactly up to each thing that was done, and then the
## thing is done. So it does not matter how long a frame is, nor how fast
## the recording is played. Nor whether it is gone to a moment at once:
## that is a frame as long as the way there.

## The recording has been played to its end.
signal finished
## A duel has been made to play the recording on, from its beginning: the
## first, or one made to play it again or to go back in it.
signal duel_made(duel: Duel)
## It is about to go to another moment of the recording. What happens on
## the way there happens all at once, and is not to be shown or heard as
## it happens.
signal seek_began
## It has gone to `seconds` into the recording.
signal sought(seconds: float)

const SPEEDS: Array[float] = [0.25, 0.5, 1.0, 2.0, 4.0]

var recording: DuelRecording
var duel: Duel
var player_circle: SpellCircle
var opponent_circle: SpellCircle
## How fast it is played: 1 is as fast as it was fought.
var speed: float = 1.0
var is_paused: bool = false
## True while it is on its way to another moment, between seek_began and
## sought.
var is_seeking: bool = false

var _next: int = 0
var _has_finished: bool = false


## Makes ready to play `recording_` on the two circles. Nothing happens
## until begin().
func setup(recording_: DuelRecording, player_circle_: SpellCircle, opponent_circle_: SpellCircle) -> void:
	recording = recording_
	player_circle = player_circle_
	opponent_circle = opponent_circle_
	_make_duel()


func begin() -> void:
	duel.begin()


## Goes back to the beginning.
func restart() -> void:
	_make_duel()
	duel.begin()


func is_over() -> bool:
	return _has_finished


## How far through the recording it is, from 0 to 1.
func progress() -> float:
	if recording == null or recording.seconds <= 0.0:
		return 0.0
	return clampf(duel.elapsed_seconds / recording.seconds, 0.0, 1.0)


## Plays the next speed faster, or slower if `faster` is false. Returns
## the speed it is now played at.
func change_speed(faster: bool) -> float:
	var at := SPEEDS.find(speed)
	if at < 0:
		at = SPEEDS.find(1.0)
	speed = SPEEDS[clampi(at + (1 if faster else -1), 0, SPEEDS.size() - 1)]
	return speed


## Goes to `seconds` into the recording, and plays on from there as it was
## playing: paused, it stays paused. Going forward, the duel is let run on
## to that moment. Going back, it is begun again and let run up to it. So
## the duel there is the one that watching up to it would have shown.
## It goes no further back than the beginning and no further on than the
## end, and going on from an end it has reached goes nowhere. Returns how
## far into the recording it now is.
func seek(seconds: float) -> float:
	if duel == null or recording == null:
		return 0.0
	var target := clampf(seconds, 0.0, maxf(recording.seconds, 0.0))
	if _has_finished and target >= duel.elapsed_seconds:
		return duel.elapsed_seconds
	is_seeking = true
	seek_began.emit()
	if _has_finished or target < duel.elapsed_seconds:
		restart()
	advance(target - duel.elapsed_seconds)
	is_seeking = false
	sought.emit(duel.elapsed_seconds)
	return duel.elapsed_seconds


## Goes `by` seconds on in the recording, or back if `by` is negative.
func skip(by: float) -> float:
	if duel == null:
		return 0.0
	return seek(duel.elapsed_seconds + by)


func _process(delta: float) -> void:
	if not is_paused:
		advance(delta * speed)


## Lets `seconds` of the duel pass, doing whatever was done in them.
func advance(seconds: float) -> void:
	if duel == null or _has_finished or seconds <= 0.0:
		return
	var until := duel.elapsed_seconds + seconds
	while _next < recording.events.size() and not duel.is_over():
		var event := recording.events[_next]
		if float(event["t"]) > until:
			break
		duel.advance(float(event["t"]) - duel.elapsed_seconds)
		_next += 1
		_do(event)
	if not duel.is_over():
		duel.advance(until - duel.elapsed_seconds)
	if duel.is_over() or (_next >= recording.events.size() and duel.elapsed_seconds >= recording.seconds):
		_has_finished = true
		finished.emit()


func _do(event: Dictionary) -> void:
	var is_players := int(event["side"]) == DuelRecording.PLAYER
	var circle := player_circle if is_players else opponent_circle
	match int(event["kind"]):
		DuelRecording.Kind.PREPARE:
			# As it was when the duel was fought, if the recording kept it.
			circle.prepare(recording.spell_named(str(event["spell"])))
		DuelRecording.Kind.STRIKE:
			var caster := (duel.player_caster if is_players else duel.opponent_caster) as ReplayCaster
			caster.keep_time(int(event["usec"]))
			circle.strike(int(event["rune"]) as Rune.Type, Vector2(float(event["x"]), float(event["y"])), int(event["usec"]))
		DuelRecording.Kind.ABANDON:
			circle.abandon()


func _make_duel() -> void:
	if duel != null:
		# At once, and not at the end of the frame. The duel listens to the
		# circles, and a duel gone back in is made and played on in the same
		# frame: the old one would hear its strokes, and could end and give
		# up the cast in progress on them.
		remove_child(duel)
		duel.free()
	_next = 0
	_has_finished = false
	for circle: SpellCircle in [player_circle, opponent_circle]:
		circle.prepare(null)
		circle.cadence.drop()
	duel = Duel.new()
	duel.name = "Duel"
	add_child(duel)
	# This feeds the duel its time.
	duel.set_process(false)
	var casters: Array[ReplayCaster] = []
	for circle: SpellCircle in [player_circle, opponent_circle]:
		var caster := ReplayCaster.new()
		duel.add_child(caster)
		casters.append(caster)
	# Each side is judged as strictly as it was when the duel was fought.
	duel.player_difficulty = recording.difficulty_of(DuelRecording.PLAYER)
	duel.opponent_difficulty = recording.difficulty_of(DuelRecording.OPPONENT)
	duel.setup(
		recording.duelist(DuelRecording.PLAYER), recording.duelist(DuelRecording.OPPONENT),
		player_circle, opponent_circle, casters[1], casters[0]
	)
	if recording.as_guest:
		# The guest's recording is the host's turned round, so the host is
		# on this side. The host cast on a circle that is laid out again
		# after each cast, and could cast the same spell again without
		# laying it out anew, so here it has to be laid out again too. The
		# guest's side always laid each cast out, so it is the same either way.
		opponent_circle.rearm_after_cast = true
	duel_made.emit(duel)
