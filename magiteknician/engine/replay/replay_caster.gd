class_name ReplayCaster
extends Caster
## Stands where a caster stands while a recording is played.
##
## It casts nothing of its own accord. The ReplayPlayer makes the strokes
## that were recorded, when they were made. This is here for the duel to
## have somebody to tell, and so that a cast that the duel breaks is broken.
## It also keeps the time the strokes are stamped with, to say when the beat
## of the last cast has run out.

# The time by the clock the recorded strokes are stamped with, in
# microseconds, or -1 before the first of them.
var _clock_usec: float = -1.0


## Says that a stroke stamped `usec` is about to be made.
func keep_time(usec: int) -> void:
	_clock_usec = usec


func advance(seconds: float) -> void:
	if circle == null or _clock_usec < 0.0:
		return
	_clock_usec += seconds * 1_000_000.0
	circle.tell_if_lapsed(roundi(_clock_usec))


func interrupt() -> bool:
	if circle == null or circle.state != SpellCircle.State.CASTING:
		return false
	circle.abandon()
	return true


func halt() -> void:
	if circle != null:
		circle.abandon()
