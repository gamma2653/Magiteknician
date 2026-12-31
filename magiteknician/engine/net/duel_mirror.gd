class_name DuelMirror
extends RefCounted
## The duel as seen from the machine that is not running it.
##
## The host owns the duel and decides what happens in it. The guest keeps
## two duelists of its own to show on its HUD and sets them from the
## snapshots the host sends. It works nothing out for itself.

## A cast took effect on the host. `line` is for the combat log.
signal resolved(line: String, by_me: bool)
## The same, as what the cast did, for it to be shown. The duelists in it
## are the two here.
signal shown(outcome: SpellOutcome)
## My cast came to nothing on the host.
signal cast_lost(spell: Spell, refused: bool)
signal finished(i_won: bool)
## The host wrote `event` down in its recording of the duel, in which the
## host is the player.
signal noted(event: Dictionary)
## The host wrote something down, and what arrived could not be taken. A
## copy of its recording now has a piece missing.
signal note_refused
## The host said what the rules of the spells brought are: the fingerprint
## of each, by id, as its game has them.
signal told_rules(fingerprints: Dictionary)
## The host sent one of the spells brought, `written` as its recording
## keeps it.
signal told_spell(id: String, written: Dictionary)

## The player on this machine, and the one on the host.
var me: Duelist
var foe: Duelist
var elapsed_seconds: float = 0.0
var is_over: bool = false
var i_won: bool = false
## Mean quality of the casts I finished, as the host judged them, once the
## duel is over. A host from before it said so says nothing, and it is 0.
var my_mean_quality: float = 0.0


func _init(me_: Duelist, foe_: Duelist) -> void:
	me = me_
	foe = foe_


## Takes a message from the host. Returns false if it could not be acted
## on, in which case nothing has changed.
func receive(contents: Variant) -> bool:
	if not DuelProtocol.problems(contents).is_empty():
		if DuelProtocol.type_of(contents) == DuelProtocol.NOTED:
			note_refused.emit()
		return false
	match contents[DuelProtocol.TYPE]:
		DuelProtocol.SNAPSHOT:
			foe.apply_dict(_without_name(contents["host"]))
			me.apply_dict(_without_name(contents["guest"]))
			elapsed_seconds = float(contents["elapsed"])
		DuelProtocol.RESOLVED:
			var by_me: bool = not contents["by_host"]
			var line := DuelProtocol.tidy_line(contents["line"])
			if by_me:
				line = DuelProtocol.in_second_person(line, me.display_name)
			resolved.emit(line, by_me)
			if not contents.has("entries"):
				pass
			elif by_me:
				shown.emit(SpellOutcome.from_dict(contents, me, foe))
			else:
				shown.emit(SpellOutcome.from_dict(contents, foe, me))
		DuelProtocol.BROKEN:
			# A message that names no spell is of no spell.
			cast_lost.emit(SpellLibrary.find(StringName(str(contents.get("spell", "")))), contents["refused"])
		DuelProtocol.NOTED:
			# The protocol has checked that it is a note. Whether what it says
			# was done could have been done is the recording's to say.
			if not DuelRecording.event_problems(contents["event"]).is_empty():
				note_refused.emit()
				return false
			noted.emit(DuelRecording.event_from(contents["event"]))
		DuelProtocol.RULES:
			told_rules.emit(contents["spells"])
		DuelProtocol.DEFINITION:
			# The protocol has checked its shape and size. Whether it is a spell
			# that can be cast is the recording's to say. One that is not is not
			# kept, and nothing that was done is missing for it.
			if DuelRecording.spell_from(contents["id"], contents["spell"]) == null:
				return false
			told_spell.emit(contents["id"], contents["spell"])
		DuelProtocol.FINISHED:
			is_over = true
			i_won = not contents["host_won"]
			my_mean_quality = clampf(float(contents.get("guest_quality", 0.0)), 0.0, 1.0)
			finished.emit(i_won)
		_:
			return false
	return true


# What a snapshot says of a duelist, but for their name. The two were named
# before the duel, and the names were made fit to show then.
static func _without_name(duelist: Dictionary) -> Dictionary:
	var rest := duelist.duplicate()
	rest.erase("name")
	return rest
