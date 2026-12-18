extends RefCounted
## What the balance report was asked for on the command line, and what was
## wrong with what it was asked. See balance_report.gd.
##
## Each option is written as `--name=value`, as the test runner's `--only=`
## is, after the `--` that ends Godot's own options.

const Challengers := preload("res://scripts/balance/challengers.gd")

## The scene that runs the report.
const SCENE := "res://scripts/balance/balance_report.tscn"
const DEFAULT_DUELS := 20
const MOST_DUELS := 1000
const DEFAULT_SEED := 1
const MOST_SEED := 2_147_483_647
## Written for --stage or --challenger, it means every one.
const ALL := "all"
## Each option that takes a value, with a value it could take, for the
## message that says it needs one.
const EXAMPLES := {
	"--duels": "50",
	"--seed": "7",
	"--stage": "3",
	"--challenger": "adept",
	"--brings": "known",
}

## Duels played for each matchup.
var duels: int = DEFAULT_DUELS
## The seed of the first duel of each matchup. Each next duel takes the
## next seed, and every matchup is played with the same ones.
var rng_seed: int = DEFAULT_SEED
## Indices of the stages to report on, in the order they were asked for.
var stages: Array[int] = []
## The challengers to send, each one of Challengers.NAMES.
var challengers: Array[String] = []
## What the challengers bring: Challengers.KEPT or Challengers.KNOWN.
var brings: String = Challengers.KEPT
## Whether each stage's opponent is also sent against the one before.
var climb: bool = true
## Whether only the options were asked for.
var help: bool = false
## What could not be read, each in a sentence. Nothing is played unless it
## is empty.
var problems: PackedStringArray = []


## Reads `args`, the arguments after `--`, for the stages of `campaign`.
func read(args: PackedStringArray, campaign: Campaign) -> void:
	var stages_written := ALL
	var challengers_written := ALL
	for argument: String in args:
		var option := argument.get_slice("=", 0)
		var has_value := argument.contains("=")
		var value := argument.substr(option.length() + 1) if has_value else ""
		if option in ["--help", "-h", "--no-climb"]:
			if has_value:
				problems.append("%s takes no value." % [option])
			elif option == "--no-climb":
				climb = false
			else:
				help = true
		elif EXAMPLES.has(option):
			if value.strip_edges().is_empty():
				problems.append("%s needs a value, as in %s=%s." % [option, option, EXAMPLES[option]])
			elif option == "--duels":
				duels = _whole_number(option, value, 1, MOST_DUELS, duels)
			elif option == "--seed":
				rng_seed = _whole_number(option, value, 0, MOST_SEED, rng_seed)
			elif option == "--stage":
				stages_written = value
			elif option == "--challenger":
				challengers_written = value
			elif value == Challengers.KEPT or value == Challengers.KNOWN:
				brings = value
			else:
				problems.append("--brings must be %s or %s, not '%s'." % [Challengers.KEPT, Challengers.KNOWN, value])
		else:
			problems.append("There is no option '%s'." % [argument])
	_read_stages(stages_written, campaign)
	_read_challengers(challengers_written)


## What the report can be asked, as --help says it.
static func usage() -> String:
	return "\n".join(PackedStringArray([
		"Plays duels of the campaign with nobody at the keyboard, and says how they went.",
		"",
		"  godot --headless --path . %s -- [options]" % [SCENE],
		"",
		"  --duels=N        Duels for each matchup, from 1 to %d. %d if not given." % [MOST_DUELS, DEFAULT_DUELS],
		"  --seed=N         The seed of the first duel of each matchup, from 0 to %d. Each next duel takes the next seed. %d if not given." % [MOST_SEED, DEFAULT_SEED],
		"  --stage=S        The stages to report on: a number from 1, or the id of the stage's opponent, or several joined by commas. %s, or nothing given, is every stage." % [ALL],
		"  --challenger=C   The challengers to send, in any case: %s, or several joined by commas. %s, or nothing given, is every challenger." % [", ".join(PackedStringArray(Challengers.NAMES)), ALL],
		"  --brings=B       %s: the challengers bring the spells a player who has never chosen brings to the stage. %s: every spell a player knows by then. %s if not given." % [Challengers.KEPT, Challengers.KNOWN, Challengers.KEPT],
		"  --no-climb       Leave out each stage's opponent against the one before.",
		"  --help           Say this, and play nothing.",
	]))


## The index of the stage of `campaign` that `written` names, by its
## number from 1 or by its opponent's id, or -1 if it names none.
static func stage_index(written: String, campaign: Campaign) -> int:
	if written.is_valid_int():
		var number := written.to_int()
		return number - 1 if number >= 1 and number <= campaign.stage_count() else -1
	return campaign.index_of(StringName(written))


func _whole_number(option: String, value: String, lowest: int, highest: int, otherwise: int) -> int:
	if value.is_valid_int():
		var number := value.to_int()
		if number >= lowest and number <= highest:
			return number
	problems.append("%s must be a whole number from %d to %d, not '%s'." % [option, lowest, highest, value])
	return otherwise


func _read_stages(written: String, campaign: Campaign) -> void:
	stages = []
	if campaign == null:
		return
	if written.strip_edges() == ALL:
		for index in campaign.stage_count():
			stages.append(index)
		return
	var parts := written.split(",", false)
	if parts.is_empty():
		problems.append("--stage=%s names no stage." % [written])
	for part: String in parts:
		var index := stage_index(part.strip_edges(), campaign)
		if index < 0:
			problems.append("There is no stage '%s'. A stage is a number from 1 to %d, or the id of its opponent: %s." % [
				part.strip_edges(), campaign.stage_count(), ", ".join(_opponent_ids(campaign)),
			])
		elif not stages.has(index):
			stages.append(index)


func _read_challengers(written: String) -> void:
	challengers = []
	if written.strip_edges() == ALL:
		challengers.assign(Challengers.NAMES)
		return
	var parts := written.split(",", false)
	if parts.is_empty():
		problems.append("--challenger=%s names no challenger." % [written])
	for part: String in parts:
		var challenger_name := part.strip_edges().to_lower()
		if challenger_name not in Challengers.NAMES:
			problems.append("There is no challenger '%s'. The challengers are %s." % [
				part.strip_edges(), ", ".join(PackedStringArray(Challengers.NAMES)),
			])
		elif not challengers.has(challenger_name):
			challengers.append(challenger_name)


static func _opponent_ids(campaign: Campaign) -> PackedStringArray:
	var ids: PackedStringArray = []
	for index in campaign.stage_count():
		var stage := campaign.stage(index)
		if stage != null and stage.opponent != null:
			ids.append(String(stage.opponent.id))
	return ids
