extends TestCase
## The balance report's options, as they are read from the command line.

const Options := preload("res://scripts/balance/balance_options.gd")
const Challengers := preload("res://scripts/balance/challengers.gd")

var campaign: Campaign


func before_each() -> void:
	campaign = Session.DEFAULT_CAMPAIGN


func _read(args: Array) -> Options:
	var options := Options.new()
	options.read(PackedStringArray(args), campaign)
	return options


func _every_stage() -> Array[int]:
	var every: Array[int] = []
	for index in campaign.stage_count():
		every.append(index)
	return every


# What is read

func test_with_no_options_it_reports_on_everything() -> void:
	var options := _read([])
	assert_eq(options.problems, PackedStringArray())
	assert_eq(options.duels, Options.DEFAULT_DUELS)
	assert_eq(options.rng_seed, Options.DEFAULT_SEED)
	assert_eq(options.stages, _every_stage())
	assert_eq(options.challengers, Challengers.NAMES)
	assert_eq(options.brings, Challengers.KEPT)
	assert_true(options.climb)
	assert_false(options.help)


func test_each_option_is_read() -> void:
	var options := _read(["--duels=5", "--seed=0", "--stage=2", "--challenger=adept,beginner", "--brings=known", "--no-climb"])
	assert_eq(options.problems, PackedStringArray())
	assert_eq(options.duels, 5)
	assert_eq(options.rng_seed, 0)
	assert_eq(options.stages, [1])
	assert_eq(options.challengers, ["adept", "beginner"], "in the order written")
	assert_eq(options.brings, Challengers.KNOWN)
	assert_false(options.climb)


func test_a_stage_is_named_by_its_number_or_its_opponent() -> void:
	var last := campaign.stage_count()
	assert_eq(_read(["--stage=%d" % [last]]).stages, [last - 1])
	assert_eq(_read(["--stage=1"]).stages, [0])
	assert_eq(_read(["--stage=%s" % [campaign.stage(0).opponent.id]]).stages, [0])
	assert_eq(_read(["--stage=3, %s,3" % [campaign.stage(0).opponent.id]]).stages, [2, 0], "in the order written, each once")
	assert_eq(_read(["--stage=all"]).stages, _every_stage())


func test_a_challenger_is_named_in_any_case() -> void:
	assert_eq(_read(["--challenger=Adept"]).challengers, ["adept"])
	assert_eq(_read(["--challenger=adept,ADEPT"]).challengers, ["adept"], "once")
	assert_eq(_read(["--challenger=all"]).challengers, Challengers.NAMES)


func test_the_last_of_an_option_given_twice_counts() -> void:
	assert_eq(_read(["--duels=5", "--duels=9"]).duels, 9)


func test_help_is_asked_for() -> void:
	assert_true(_read(["--help"]).help)
	assert_true(_read(["-h"]).help)
	assert_false(_read(["--duels=3"]).help)


func test_the_usage_names_every_option() -> void:
	var usage := Options.usage()
	for option: String in Options.EXAMPLES:
		assert_true(usage.contains(option + "="), option)
	for option in ["--no-climb", "--help"]:
		assert_true(usage.contains(option), option)
	assert_true(usage.contains(Options.SCENE), "and how it is run")


# What is wrong

func test_a_bad_option_is_named() -> void:
	# Each argument, and what its one problem must mention.
	var cases := {
		"--duels=0": "--duels",
		"--duels=%d" % [Options.MOST_DUELS + 1]: "--duels",
		"--duels=ten": "ten",
		"--duels=2.5": "2.5",
		"--duels": "--duels",
		"--duels=": "--duels",
		"--seed=-1": "--seed",
		"--seed=soon": "soon",
		"--stage=0": "'0'",
		"--stage=%d" % [campaign.stage_count() + 1]: "'%d'" % [campaign.stage_count() + 1],
		"--stage=nobody": "nobody",
		"--stage=,": "--stage",
		"--challenger=pro": "pro",
		"--challenger=,": "--challenger",
		"--brings=everything": "everything",
		"--no-climb=yes": "--no-climb",
		"--help=me": "--help",
		"--frobnicate=3": "--frobnicate",
		"stray": "stray",
	}
	for argument: String in cases:
		var options := _read([argument])
		assert_eq(options.problems.size(), 1, argument)
		if options.problems.size() == 1:
			assert_true(options.problems[0].contains(cases[argument]), "%s: %s" % [argument, options.problems[0]])


func test_a_stage_that_is_not_there_says_which_there_are() -> void:
	var problems := _read(["--stage=nobody"]).problems
	assert_eq(problems.size(), 1)
	if problems.size() == 1:
		assert_true(problems[0].contains(String(campaign.stage(0).opponent.id)), problems[0])
		assert_true(problems[0].contains("1 to %d" % [campaign.stage_count()]), problems[0])


func test_every_problem_is_said_at_once() -> void:
	assert_eq(_read(["--duels=0", "--stage=nobody", "--challenger=pro"]).problems.size(), 3)


func test_a_bad_value_leaves_the_default_in_place() -> void:
	assert_eq(_read(["--duels=ten"]).duels, Options.DEFAULT_DUELS)
	assert_eq(_read(["--seed=soon"]).rng_seed, Options.DEFAULT_SEED)
	assert_eq(_read(["--brings=everything"]).brings, Challengers.KEPT)
