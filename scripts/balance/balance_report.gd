extends Node
## A balance report of the campaign, from the command line.
##
##   godot --headless --path . res://scripts/balance/balance_report.tscn
##   godot --headless --path . res://scripts/balance/balance_report.tscn -- --stage=3 --duels=100
##
## It plays seeded duels for each stage with nobody at the keyboard, and
## prints how they went. `--help` lists the options. The report goes to the
## standard output as each section is done, and what is being played to
## the error output.
##
## It exits with 0 when the report is done, with 2 when an option could not
## be read, and with 1 when the campaign cannot be played. It is a tool for
## whoever tunes the game, and is left out of a build with the rest of
## scripts/.

const Options := preload("res://scripts/balance/balance_options.gd")
const Report := preload("res://scripts/balance/report.gd")

## The exit status when the campaign cannot be played.
const BAD_CAMPAIGN := 1
## The exit status when an option could not be read.
const BAD_OPTIONS := 2


func _ready() -> void:
	var campaign: Campaign = Session.campaign
	var options := Options.new()
	options.read(OS.get_cmdline_user_args(), campaign)
	if options.help:
		print(Options.usage())
		get_tree().quit(0)
		return
	if not options.problems.is_empty():
		for problem in options.problems:
			printerr(problem)
		printerr("Nothing was played. Run it with --help to see the options.")
		get_tree().quit(BAD_OPTIONS)
		return
	var trouble := campaign.problems()
	if not trouble.is_empty():
		printerr("The campaign cannot be played, so nothing was played:")
		for problem in trouble:
			printerr("  %s" % [problem])
		get_tree().quit(BAD_CAMPAIGN)
		return
	await _play(options, campaign)
	get_tree().quit(0)


func _play(options: Options, campaign: Campaign) -> void:
	print(Report.heading(options, campaign))
	var simulation := DuelSimulation.new()
	add_child(simulation)
	for section: Report.Section in Report.sections(options, campaign):
		for matchup: Report.Matchup in section.matchups:
			# On the error output, so that the report can be kept by itself.
			printerr("Playing %s: %s" % [section.title, matchup.label])
			await Report.play(simulation, matchup, options.duels, options.rng_seed)
		print(Report.section_text(section))
	print(Report.legend())
	remove_child(simulation)
	simulation.queue_free()
