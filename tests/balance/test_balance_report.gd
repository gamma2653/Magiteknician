extends TestCase
## The balance report: who it sends against whom, how it tallies the duels,
## how it writes them down, and that it is left out of a build.

const Options := preload("res://scripts/balance/balance_options.gd")
const Challengers := preload("res://scripts/balance/challengers.gd")
const Report := preload("res://scripts/balance/report.gd")
const PRESETS := "res://export_presets.cfg"
const TOOL_DIR := "res://scripts/balance"

var campaign: Campaign


func before_each() -> void:
	campaign = Session.DEFAULT_CAMPAIGN


func _options(args: Array) -> Options:
	var options := Options.new()
	options.read(PackedStringArray(args), campaign)
	return options


func _result(verdict: String, seconds: float, qualities: Array = [], foe_qualities: Array = [], kept: float = 0.0) -> Dictionary:
	return {"verdict": verdict, "seconds": seconds, "qualities": qualities, "foe_qualities": foe_qualities, "winner_kept": kept}


# A win in 30 s, a loss in 90 s and a duel nobody won.
func _three_duels() -> Report.Matchup:
	var matchup := Report.Matchup.new("Beginner", null, null)
	matchup.note(_result(Report.Matchup.WON, 30.0, [0.8, 1.0], [0.5], 0.5))
	matchup.note(_result(Report.Matchup.LOST, 90.0, [0.6], [0.9, 0.7, 0.9], 0.3))
	matchup.note(_result(Report.Matchup.UNDECIDED, 240.0, [], [], 0.9))
	return matchup


# The challengers

func test_the_challengers_grow_steadier_and_quicker() -> void:
	var last: CasterProfile = null
	for challenger_name in Challengers.NAMES:
		var profile := Challengers.make(challenger_name, campaign.spell_ids_after(0)).profile
		if last != null:
			assert_lt(profile.timing_error, last.timing_error, challenger_name)
			assert_lt(profile.usec_per_tick, last.usec_per_tick, challenger_name)
		last = profile


func test_a_challenger_is_an_opponent_that_can_duel() -> void:
	for challenger_name in Challengers.NAMES:
		var challenger := Challengers.make(challenger_name, campaign.spell_ids_after(0))
		assert_eq(challenger.problems(), PackedStringArray(), challenger_name)
		assert_eq(challenger.spell_ids, campaign.spell_ids_after(0), challenger_name)


func test_a_challenger_has_the_body_of_a_player() -> void:
	var player := Duelist.new()
	var challenger := Challengers.make("practised", campaign.spell_ids_after(0)).make_duelist()
	assert_eq(challenger.max_health, player.max_health)
	assert_eq(challenger.max_chi, player.max_chi)
	assert_eq(challenger.chi_per_second, player.chi_per_second)


func test_a_challenger_brings_what_a_player_who_never_chose_brings() -> void:
	assert_eq(Challengers.brought_to(campaign, 0, Challengers.KEPT), Loadout.tidy([], campaign.starting_spell_ids))
	var before: Array[StringName] = []
	for index in campaign.stage_count():
		var brought := Challengers.brought_to(campaign, index, Challengers.KEPT)
		var known := campaign.spell_ids_after(index)
		var stage := "stage %d" % [index + 1]
		assert_eq(brought.size(), mini(known.size(), Loadout.SIZE), "%s: as many as there is room for" % [stage])
		for id in brought:
			assert_true(known.has(id), "%s: %s is known" % [stage, id])
		assert_eq(brought.slice(0, before.size()), before, "%s: what was brought before is still brought" % [stage])
		before = brought


func test_a_challenger_who_brings_what_they_know_brings_every_spell_known() -> void:
	for index in campaign.stage_count():
		assert_eq(Challengers.brought_to(campaign, index, Challengers.KNOWN), campaign.spell_ids_after(index))


# What is played

func test_each_stage_is_tried_by_each_challenger() -> void:
	var sections := Report.sections(_options(["--stage=2,3"]), campaign)
	assert_eq(sections.size(), 3, "two stages and the climb")
	for i in 2:
		var section: Report.Section = sections[i]
		var stage := campaign.stage(i + 1)
		assert_true(section.title.contains("Stage %d" % [i + 2]), section.title)
		assert_true(section.title.contains(stage.opponent.display_name), section.title)
		assert_eq(section.matchups.size(), Challengers.NAMES.size())
		for j in section.matchups.size():
			var matchup: Report.Matchup = section.matchups[j]
			assert_eq(matchup.opponent, stage.opponent)
			assert_eq(matchup.challenger.id, StringName(Challengers.NAMES[j]))
			assert_eq(matchup.challenger.spell_ids, Challengers.brought_to(campaign, i + 1, Challengers.KEPT))


func test_the_climb_sets_each_stage_against_the_one_before() -> void:
	var sections := Report.sections(_options(["--stage=1,2,3", "--challenger=adept"]), campaign)
	assert_eq(sections.size(), 4)
	var climb: Report.Section = sections[sections.size() - 1]
	assert_eq(climb.matchups.size(), 2, "the first stage has none before it")
	for j in climb.matchups.size():
		var matchup: Report.Matchup = climb.matchups[j]
		assert_eq(matchup.challenger, campaign.stage(j + 1).opponent, "the later one is the challenger")
		assert_eq(matchup.opponent, campaign.stage(j).opponent)


func test_there_is_no_climb_without_a_stage_before_or_when_it_is_left_out() -> void:
	assert_eq(Report.sections(_options(["--stage=1"]), campaign).size(), 1)
	assert_eq(Report.sections(_options(["--stage=3", "--no-climb"]), campaign).size(), 1)


func test_the_challengers_can_bring_every_spell_they_know() -> void:
	var sections := Report.sections(_options(["--stage=5", "--brings=known", "--no-climb"]), campaign)
	var section: Report.Section = sections[0]
	var matchup: Report.Matchup = section.matchups[0]
	assert_eq(matchup.challenger.spell_ids, campaign.spell_ids_after(4))


# The tally

func test_a_matchup_tallies_its_duels() -> void:
	var matchup := _three_duels()
	assert_eq(matchup.duels, 3)
	assert_eq(matchup.wins, 1)
	assert_eq(matchup.losses, 1)
	assert_eq(matchup.undecided, 1)
	assert_almost_eq(matchup.total_seconds, 360.0)
	assert_eq(matchup.escalated, 2, "the duels past the first minute")
	assert_eq(matchup.casts, 3)
	assert_almost_eq(matchup.total_quality, 2.4)
	assert_eq(matchup.foe_casts, 4)
	assert_almost_eq(matchup.foe_total_quality, 3.0)
	assert_almost_eq(matchup.total_kept, 0.8, 1e-6, "a duel nobody won has no winner")


func test_a_row_says_how_the_duels_went() -> void:
	assert_eq(
		Report.cells(_three_duels()),
		["Beginner", "33% (1)", "33% (1)", "33% (1)", "120 s", "67%", "1.0 / 1.3", "80% / 75%", "40%"]
	)


func test_a_row_of_no_duels_says_so() -> void:
	assert_eq(Report.cells(Report.Matchup.new("Adept", null, null)), ["Adept", "-", "-", "-", "-", "-", "-", "- / -", "-"])


func test_a_side_that_finished_no_cast_has_no_quality() -> void:
	var matchup := Report.Matchup.new("Adept", null, null)
	matchup.note(_result(Report.Matchup.WON, 20.0, [1.0], [], 1.0))
	var row := Report.cells(matchup)
	assert_eq(row[6], "1.0 / 0.0")
	assert_eq(row[7], "100% / -")
	assert_eq(row[8], "100%")


# The text

func test_a_table_lines_its_columns_up() -> void:
	var text := Report.table([Report.HEADERS, Report.cells(_three_duels()), ["A much longer name than the rest"]])
	var lines := text.split("\n")
	assert_eq(lines.size(), 3)
	for line in lines:
		assert_eq(line.length(), lines[0].length(), line)
	assert_true(lines[0].ends_with("Winner kept"), lines[0])
	assert_true(lines[1].begins_with("Beginner "), lines[1])
	assert_true(lines[1].ends_with("40%"), lines[1])
	assert_true(lines[2].begins_with("A much longer name than the rest"), lines[2])


func test_a_section_has_its_title_its_notes_and_a_row_for_each_matchup() -> void:
	var section: Report.Section = Report.sections(_options(["--stage=1", "--no-climb"]), campaign)[0]
	var text := Report.section_text(section)
	assert_true(text.begins_with(section.title + "\n"), text)
	for note in section.notes:
		assert_true(text.contains(note), note)
	for matchup: Report.Matchup in section.matchups:
		assert_true(text.contains(matchup.label), matchup.label)
	assert_true(text.contains("Undecided"))


func test_the_heading_says_what_was_played() -> void:
	var text := Report.heading(_options(["--duels=7", "--seed=40"]), campaign)
	assert_true(text.contains(campaign.title), text)
	assert_true(text.contains("7 duels a matchup"), text)
	assert_true(text.contains("40 to 46"), text)
	for challenger_name in Challengers.NAMES:
		assert_true(text.contains(Challengers.title_of(challenger_name)), challenger_name)
	assert_true(Report.heading(_options(["--duels=1"]), campaign).contains("1 duel a matchup"))


func test_the_legend_explains_every_column() -> void:
	var legend := Report.legend()
	for header in Report.HEADERS.slice(1):
		assert_true(legend.contains(header), header)


# Playing

func test_the_same_seed_gives_the_same_report() -> void:
	var simulation: DuelSimulation = add_managed(DuelSimulation.new())
	var options := _options(["--stage=1", "--challenger=practised", "--no-climb"])
	var texts: Array[String] = []
	for attempt in 2:
		var section: Report.Section = Report.sections(options, campaign)[0]
		var matchup: Report.Matchup = section.matchups[0]
		await Report.play(simulation, matchup, 2, 11)
		assert_eq(matchup.duels, 2)
		assert_eq(matchup.wins + matchup.losses + matchup.undecided, 2)
		assert_gt(matchup.casts, 0, "the challenger finished casts")
		if matchup.decided() > 0:
			assert_gt(matchup.total_kept, 0.0, "a winner has health left")
		texts.append(Report.section_text(section))
	assert_eq(texts[0], texts[1])
	assert_eq(simulation.get_child_count(), 0, "every duel was let go")


# The build

func test_the_report_is_left_out_of_a_build() -> void:
	assert_true(Options.SCENE.begins_with(TOOL_DIR + "/"), Options.SCENE)
	assert_true(ResourceLoader.exists(Options.SCENE), Options.SCENE)
	var presets := ConfigFile.new()
	assert_eq(presets.load(PRESETS), OK)
	for section in presets.get_sections():
		if section.begins_with("preset.") and not section.ends_with(".options"):
			assert_true("scripts/*" in str(presets.get_value(section, "exclude_filter", "")), section)


func test_no_script_of_the_report_names_a_class() -> void:
	# A build lists the game's named classes. One left out of the build
	# would be listed all the same, with nothing behind it.
	var checked := 0
	for file in DirAccess.get_files_at(TOOL_DIR):
		if not file.ends_with(".gd"):
			continue
		var script := load(TOOL_DIR.path_join(file)) as Script
		assert_not_null(script, file)
		if script != null:
			assert_eq(script.get_global_name(), &"", file)
			checked += 1
	assert_gt(checked, 0, "found the report's scripts")
