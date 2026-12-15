class_name ResultPanel
extends PanelContainer
## Shows the verdict on the most recent cast.

const GRADE_COLORS: Dictionary[CastResult.Grade, Color] = {
	CastResult.Grade.S: Color(1.0, 0.87, 0.35),
	CastResult.Grade.A: Color(0.5, 1.0, 0.55),
	CastResult.Grade.B: Color(0.5, 0.8, 1.0),
	CastResult.Grade.C: Color(0.85, 0.85, 0.85),
	CastResult.Grade.D: Color(1.0, 0.62, 0.3),
	CastResult.Grade.FIZZLE: Color(1.0, 0.35, 0.35),
}
## What the panel says before anything has been cast. The %s is the key
## that plays the spell, which is whichever the player has chosen for it:
## see nothing_yet_text().
const NOTHING_YET := "Press %s to hear the spell, then strike its first rune.\nGo as fast or as slowly as you like; keep the rhythm."

@onready var grade: Label = %Grade
@onready var summary: Label = %Summary
@onready var tempo: Label = %Tempo
@onready var judgements: Label = %Judgements
@onready var raster: CastRaster = %Raster


func _ready() -> void:
	clear()


func clear() -> void:
	grade.text = "–"
	grade.modulate = Color.WHITE
	summary.text = nothing_yet_text()
	tempo.text = ""
	judgements.text = ""
	raster.clear()


## What the panel says before anything has been cast, naming the key that
## plays the spell as the keys are now.
static func nothing_yet_text() -> String:
	return NOTHING_YET % [KeyBindings.name_of(KeyBindings.key_of(SpellCircle.LISTEN_ACTION))]


func show_result(spell: Spell, result: CastResult) -> void:
	grade.text = result.grade_name
	grade.modulate = GRADE_COLORS[result.grade]
	summary.text = summary_text(result)
	tempo.text = tempo_text(result)
	judgements.text = judgements_text(result)
	raster.show_cast(spell, result)


static func summary_text(result: CastResult) -> String:
	if result.fizzled:
		return "Quality %d%%. The spell fizzled." % [roundi(result.quality * 100.0)]
	var text := "Quality %d%%, cast at %d%% potency." % [
		roundi(result.quality * 100.0),
		roundi(result.potency * 100.0),
	]
	if result.cadence_links > 0:
		text += "\nIn cadence, %d in a row: %d%% of that is for keeping the beat." % [
			result.cadence_links + 1,
			roundi(result.cadence_bonus / (1.0 + result.cadence_bonus) * 100.0),
		]
	return text


static func tempo_text(result: CastResult) -> String:
	if result.usec_per_tick <= 0.0:
		return ""
	return "%d ticks a minute, %.2f s from first stroke to last." % [
		roundi(result.ticks_per_minute()),
		result.duration_usec / 1_000_000.0,
	]


static func judgements_text(result: CastResult) -> String:
	var parts: PackedStringArray = []
	if not result.rhythm_was_measured:
		parts.append("Too few strokes to judge the rhythm")
	else:
		for judgement in CastResult.Judgement.values():
			var count := result.count_of(judgement)
			if count > 0:
				parts.append("%s %d" % [CastResult.JUDGEMENT_NAMES[judgement], count])
	if result.strays > 0:
		parts.append("Stray %d" % [result.strays])
	return " · ".join(parts)
