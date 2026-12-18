class_name GuestRecorder
extends RefCounted
## Keeps a recording of a versus duel on the machine that does not run it.
##
## The guest cannot write the duel down from what it sees. Its own strokes
## reach the host a little after they were made, and the host's reach it a
## little after they were made there, so the duel it watched is not quite
## the duel that was decided. The host's is: it records the duel as it runs
## it, and sends the guest each thing it writes down as it writes it
## (DuelProtocol.NOTED). This keeps those, turned round so that the guest is
## the player of its own recording. It keeps the spells the host sends too,
## as the host had them (DuelProtocol.DEFINITION). Played back, it goes as
## the host's does.

## The duel is over and `recording` is the whole of it.
signal finished(recording: DuelRecording)

## What the guest is told when its copy had a piece missing and was not
## kept.
const NOT_WHOLE_TEXT := "This duel was not recorded here: part of what the host sent did not arrive whole, and a recording with a piece missing would not play out as the duel did."

var recording := DuelRecording.new()
## False once a note could not be taken. A recording with something missing
## from it would not play out as the duel did, so it is not kept.
var is_whole: bool = true

var _has_finished: bool = false


## `me` is the player on this machine and `foe` the host, as they begin.
## The rules of the spells they brought are the host's to say, since the
## duel is decided by them, and until it says them they are not known.
func _init(me: Duelist, foe: Duelist) -> void:
	recording.game_version = SelfCheck.version()
	recording.recorded_at = Time.get_datetime_string_from_system(false, false)
	recording.occasion = "versus"
	recording.as_guest = true
	recording.describe_side(DuelRecording.PLAYER, me)
	recording.describe_side(DuelRecording.OPPONENT, foe)


## Takes what the host writes down, and the end of the duel, from `mirror`.
func watch(mirror: DuelMirror) -> void:
	mirror.noted.connect(take)
	mirror.told_rules.connect(take_fingerprints)
	mirror.told_spell.connect(take_definition)
	# A note the mirror would not pass on is a piece missing all the same.
	mirror.note_refused.connect(func (): is_whole = false)
	mirror.finished.connect(func (i_won: bool):
		finish(i_won, mirror.elapsed_seconds, mirror.my_mean_quality)
	)


## Takes `event` as the host wrote it down, in which the host is the
## player. Returns false if it could not be taken.
func take(event: Dictionary) -> bool:
	var copy := DuelRecording.event_from(event)
	if copy.is_empty() or _has_finished:
		is_whole = false
		return false
	if not recording.events.is_empty() and float(copy["t"]) < float(recording.events[-1]["t"]):
		is_whole = false
		return false
	copy["side"] = DuelRecording.OPPONENT if int(copy["side"]) == DuelRecording.PLAYER else DuelRecording.PLAYER
	recording.events.append(copy)
	return true


## Takes `written`, the fingerprints of the spells brought as the host's
## game has them. A spell this game has as the host had it is kept, and the
## copy is played with it as it was, however it is tuned later. A spell
## this game has differently is changed already: until the host sends it
## (take_definition()), how the host had it is not known here, so it is
## played as it is now, and the recording will say so. A host from before
## it sent its spells sends none.
## Returns false if they could not be taken; the recording is still whole,
## and does not know its spells.
func take_fingerprints(written: Variant) -> bool:
	var taken: Variant = DuelRecording.fingerprints_from(written)
	if taken is not Dictionary or _has_finished:
		return false
	recording.fingerprints = taken
	recording.knows_its_spells = true
	recording.definitions = {}
	for id: String in taken:
		var spell := SpellLibrary.find(StringName(id))
		if spell != null and spell.fingerprint() == taken[id]:
			recording.keep_definition(spell)
	return true


## Takes `written`, the spell with the id `id` as the host had it, and keeps
## it to be played with. It is kept only if it is a spell that can be cast
## and is the one the host's rules named: its fingerprint has to be the one
## they gave, so that it is the spell the duel was decided by. What is kept
## is the spell written again, not what arrived. Returns false if it was
## not kept; the recording is still whole, and plays the spell as it would
## have without it.
func take_definition(id: String, written: Variant) -> bool:
	if _has_finished or not recording.knows_its_spells or not recording.fingerprints.has(id):
		return false
	var spell := DuelRecording.spell_from(id, written)
	if spell == null or spell.fingerprint() != str(recording.fingerprints[id]):
		return false
	recording.keep_definition(spell)
	return true


## The duel is over. `seconds` is how long it lasted and `mean_quality` how
## well the player here cast, both as the host has them. The recording is
## given out only if it is whole: a host from before there were copies
## sends nothing, and then there is nothing to keep.
func finish(i_won: bool, seconds: float, mean_quality: float = 0.0) -> void:
	if _has_finished:
		return
	_has_finished = true
	recording.winner = DuelRecording.PLAYER if i_won else DuelRecording.OPPONENT
	recording.seconds = seconds
	recording.mean_quality = mean_quality
	if is_whole and not recording.events.is_empty():
		finished.emit(recording)
