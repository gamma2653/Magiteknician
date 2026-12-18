extends RefCounted
## The balance report: which duels it plays, how it tallies them and how it
## writes them down. balance_report.gd runs it from the command line. All
## of it but play() can be built and checked without playing a duel.

const Options := preload("res://scripts/balance/balance_options.gd")
const Challengers := preload("res://scripts/balance/challengers.gd")

## The columns of every table. The first is the name of the row.
const HEADERS: Array[String] = ["", "Won", "Lost", "Undecided", "Length", "Escalated", "Casts", "Quality", "Winner kept"]
## Between one column and the next.
const GAP := "  "
## What a figure of no duels, or of no casts, is written as.
const NONE := "-"


## One pairing, and what came of the duels played in it, from the side of
## the challenger.
class Matchup:
	const WON := "won"
	const LOST := "lost"
	const UNDECIDED := "undecided"

	## What its row in the table is called.
	var label: String = ""
	var challenger: Opponent
	var opponent: Opponent
	var duels: int = 0
	var wins: int = 0
	var losses: int = 0
	var undecided: int = 0
	var total_seconds: float = 0.0
	## Duels that went on past the first minute, after which blows land
	## harder.
	var escalated: int = 0
	## Casts the challenger finished, fizzles among them, and their quality
	## summed.
	var casts: int = 0
	var total_quality: float = 0.0
	## The same for the opponent.
	var foe_casts: int = 0
	var foe_total_quality: float = 0.0
	## The share of their health the winner had left, summed over the duels
	## that somebody won.
	var total_kept: float = 0.0

	func _init(label_: String, challenger_: Opponent, opponent_: Opponent) -> void:
		label = label_
		challenger = challenger_
		opponent = opponent_

	## Adds one duel, as result_of() describes it.
	func note(result: Dictionary) -> void:
		duels += 1
		var seconds := float(result.get("seconds", 0.0))
		total_seconds += seconds
		if seconds > Duel.ESCALATION_STARTS:
			escalated += 1
		var verdict := str(result.get("verdict", UNDECIDED))
		if verdict == WON:
			wins += 1
		elif verdict == LOST:
			losses += 1
		else:
			undecided += 1
		if verdict == WON or verdict == LOST:
			total_kept += float(result.get("winner_kept", 0.0))
		for quality: Variant in result.get("qualities", []):
			casts += 1
			total_quality += float(quality)
		for quality: Variant in result.get("foe_qualities", []):
			foe_casts += 1
			foe_total_quality += float(quality)

	## The duels somebody won.
	func decided() -> int:
		return wins + losses


## A heading of the report, and the matchups under it.
class Section:
	var title: String = ""
	## Said under the title, before the table.
	var notes: PackedStringArray = []
	## Each a Matchup, a row of the table.
	var matchups: Array = []


## Everything `options` asks to be played in `campaign`, in the order it is
## reported: a section for each stage, with a row for each challenger, and
## then the climb, each stage's opponent against the one before.
static func sections(options: Options, campaign: Campaign) -> Array:
	var found: Array = []
	for index in options.stages:
		var stage := campaign.stage(index)
		var brought := Challengers.brought_to(campaign, index, options.brings)
		var section := Section.new()
		section.title = "Stage %d of %d: %s" % [index + 1, campaign.stage_count(), stage.opponent.display_name]
		section.notes.append(Challengers.describe(stage.opponent))
		section.notes.append("%s brings %s." % [stage.opponent.display_name, _listed(stage.opponent.spell_ids)])
		section.notes.append("The challengers bring %s." % [_listed(brought)])
		for challenger_name in options.challengers:
			section.matchups.append(Matchup.new(
				Challengers.title_of(challenger_name),
				Challengers.make(challenger_name, brought),
				stage.opponent
			))
		found.append(section)

	if options.climb:
		var climb := Section.new()
		climb.title = "The climb"
		climb.notes.append("Each stage's opponent, named first, against the opponent of the stage before.")
		climb.notes.append("A stage whose opponent does not win most of these is likely no harder than the one before it.")
		for index in options.stages:
			if index <= 0:
				continue
			var later := campaign.stage(index).opponent
			var earlier := campaign.stage(index - 1).opponent
			climb.matchups.append(Matchup.new("%s v %s" % [later.display_name, earlier.display_name], later, earlier))
		if not climb.matchups.is_empty():
			found.append(climb)
	return found


## What the report says before its first section: what was played, and how.
static func heading(options: Options, campaign: Campaign) -> String:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	var brought := "the spells a player who has never chosen brings to the stage: what they began with, and each spell won while there was room for it"
	if options.brings == Challengers.KNOWN:
		brought = "every spell a player knows by the stage, which can be more than the %d that may be brought" % [Loadout.SIZE]
	var lines: PackedStringArray = [
		"Balance report: %s, Magiteknician %s" % [campaign.title, version],
		"",
		"%d %s a matchup, with the seeds %d to %d. Every matchup is played with the same seeds, so the same options give the same report, and a stage reports the same alone as among the rest." % [
			options.duels, "duel" if options.duels == 1 else "duels", options.rng_seed, options.rng_seed + options.duels - 1,
		],
		"A duel that nobody has won after %d s is undecided." % [roundi(DuelSimulation.TIME_LIMIT_SECONDS)],
		"The challengers bring %s." % [brought],
		"",
		"The challengers:",
	]
	for challenger_name in options.challengers:
		var no_spells: Array[StringName] = []
		lines.append("  " + Challengers.describe(Challengers.make(challenger_name, no_spells)))
	return "\n".join(lines) + "\n"


## A section as text: its title, its notes and its table.
static func section_text(section: Section) -> String:
	var lines: PackedStringArray = [section.title, "=".repeat(section.title.length())]
	lines.append_array(section.notes)
	lines.append("")
	var rows: Array = [HEADERS]
	for matchup: Matchup in section.matchups:
		rows.append(cells(matchup))
	lines.append(table(rows))
	return "\n".join(lines) + "\n"


## What the report says after its last section: what each column means.
static func legend() -> String:
	return "\n".join(PackedStringArray([
		"Won, Lost, Undecided  The share of the duels, from the side of the one named first, and how many.",
		"Length                The mean length of a duel, the undecided ones included.",
		"Escalated             The share that went on past %d s, after which blows land harder." % [roundi(Duel.ESCALATION_STARTS)],
		"Casts                 Casts finished in a duel, fizzles included: the challenger's / the opponent's.",
		"Quality               The mean quality of those casts: the challenger's / the opponent's.",
		"Winner kept           The share of their health the winner had left, over the duels somebody won. Near 0% is close.",
	])) + "\n"


## The row of `matchup`, one cell for each of HEADERS.
static func cells(matchup: Matchup) -> Array[String]:
	var duels := matchup.duels
	var row: Array[String] = [
		matchup.label,
		_share(matchup.wins, duels),
		_share(matchup.losses, duels),
		_share(matchup.undecided, duels),
		NONE if duels == 0 else "%.0f s" % [matchup.total_seconds / duels],
		_percent(matchup.escalated, duels),
		NONE if duels == 0 else "%.1f / %.1f" % [float(matchup.casts) / duels, float(matchup.foe_casts) / duels],
		"%s / %s" % [_mean(matchup.total_quality, matchup.casts), _mean(matchup.foe_total_quality, matchup.foe_casts)],
		_mean(matchup.total_kept, matchup.decided()),
	]
	return row


## `rows` as a table, its columns lined up: the first to the left, as
## names are, and the rest to the right, as figures are. A row short of
## cells is filled out with empty ones.
static func table(rows: Array) -> String:
	var widths: Array[int] = []
	for row: Array in rows:
		for column in row.size():
			if column >= widths.size():
				widths.append(0)
			widths[column] = maxi(widths[column], str(row[column]).length())
	var lines: PackedStringArray = []
	for row: Array in rows:
		var padded: PackedStringArray = []
		for column in widths.size():
			var cell := str(row[column]) if column < row.size() else ""
			padded.append(cell.rpad(widths[column]) if column == 0 else cell.lpad(widths[column]))
		lines.append(GAP.join(padded))
	return "\n".join(lines)


## What came of `duel`, finished or timed out, from the side of its player,
## the challenger, for Matchup.note().
static func result_of(duel: Duel) -> Dictionary:
	var verdict := Matchup.UNDECIDED
	var kept := 0.0
	if duel.is_over():
		verdict = Matchup.WON if duel.player_won() else Matchup.LOST
		kept = duel.winner.health / duel.winner.max_health
	var qualities: Array[float] = []
	for cast in duel.player_casts:
		qualities.append(cast.quality)
	var foe_qualities: Array[float] = []
	for cast in duel.opponent_casts:
		foe_qualities.append(cast.quality)
	return {
		"verdict": verdict,
		"seconds": duel.elapsed_seconds,
		"qualities": qualities,
		"foe_qualities": foe_qualities,
		"winner_kept": kept,
	}


## Plays `duels` duels of `matchup` in `simulation`, with the seeds from
## `first_seed` on, and notes each. Each duel is let go once it is noted,
## as DuelSimulation.play_many() lets its duels go.
static func play(simulation: DuelSimulation, matchup: Matchup, duels: int, first_seed: int) -> void:
	for i in duels:
		var duel: Duel = await simulation.play(matchup.challenger, matchup.opponent, first_seed + i)
		matchup.note(result_of(duel))
		simulation.remove_child(duel)
		duel.queue_free()
		await simulation.get_tree().process_frame


static func _percent(part: int, whole: int) -> String:
	if whole <= 0:
		return NONE
	return "%d%%" % [roundi(100.0 * part / whole)]


static func _share(part: int, whole: int) -> String:
	if whole <= 0:
		return NONE
	return "%s (%d)" % [_percent(part, whole), part]


## `total` over `count`, as a percentage.
static func _mean(total: float, count: int) -> String:
	if count <= 0:
		return NONE
	return "%d%%" % [roundi(100.0 * total / count)]


static func _listed(ids: Array) -> String:
	var names: PackedStringArray = []
	for id: Variant in ids:
		names.append(str(id))
	return "nothing" if names.is_empty() else ", ".join(names)
