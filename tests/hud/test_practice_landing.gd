extends TestCase
## The practice range's training sphere, and a spell landing on it as it
## would on a foe in a duel.

const RANGE := preload("res://magiteknician/levels/practice_range.tscn")
const BEAT := 250_000
const TRAVEL_USEC := int(SpellShow.TRAVEL_SECONDS * 1_000_000)

var practice: Node


func before_each() -> void:
	forget_settings()
	practice = add_managed(RANGE.instantiate())


func after_each() -> void:
	forget_settings()


func _spell(id: StringName) -> Spell:
	return SpellLibrary.find(id)


func _shown() -> SpellShow:
	return practice.spell_show


func _target() -> PracticeTarget:
	return practice.target


func _heard() -> Array:
	return _shown().voice.sounded.map(func (played): return played["sound"])


## A verdict on a cast of the given quality.
func _verdict(quality: float) -> CastResult:
	var tuning := CastScorer.default_tuning()
	var result := CastResult.new()
	result.quality = quality
	result.grade = tuning.grade(quality)
	result.potency = tuning.potency(quality) if result.grade != CastResult.Grade.FIZZLE else 0.0
	return result


## Lays `id` out on the circle and casts it as the keyboard would, every
## stroke on the beat, with `strays` strokes astray after the first.
func _cast(id: StringName, strays: int = 0, from_usec: int = 2_000_000) -> CastResult:
	var spell := _spell(id)
	practice.spell_bar.choose_spell(spell)
	var circle: SpellCircle = practice.circle
	for i in spell.strokes.size():
		var stroke := spell.strokes[i]
		circle.strike(stroke.rune, stroke.position, from_usec + stroke.tick * BEAT)
		if i == 0:
			for stray in strays:
				circle.strike(stroke.rune, Vector2(9999, 9999), from_usec)
	return circle.last_result


func _only(kind: SpellMark.Kind) -> SpellMark:
	var found := _shown().marks_of(kind)
	assert_eq(found.size(), 1, "one %s" % [SpellMark.Kind.find_key(kind)])
	return found[0] if not found.is_empty() else SpellMark.new(kind, Vector2.ZERO, 0, 1.0)


# The sphere

func test_a_training_sphere_stands_beside_the_circle() -> void:
	var mine := _shown().stand_of(practice.me)
	var its := _shown().stand_of(_target().duelist)
	assert_not_null(mine)
	assert_not_null(its)
	assert_eq(mine.circle, practice.circle)
	assert_eq(its.circle, _target())
	assert_eq(its.centre, _target().global_position)
	assert_lt(its.radius, mine.radius, "and is drawn smaller, as a foe is in a duel")
	var ward_room := SpellShow.WARD_GAP + SpellShow.WARD_MAX_WIDTH
	assert_gt(mine.centre.distance_to(its.centre), mine.radius + its.radius + 2.0 * ward_room, "clear of the circle, wards and all")
	assert_gt(its.centre.x - its.radius, 0.0, "on the screen")
	assert_lt(its.centre.x + its.radius + ward_room, practice.result_panel.position.x, "clear of the panels")
	assert_lt(its.centre.y + its.radius + ward_room, practice.spell_bar.position.y, "and of the spell bar")


func test_the_show_is_over_the_circle_and_the_sphere() -> void:
	assert_gt(_shown().get_index(), practice.circle.get_index())
	assert_gt(_shown().get_index(), _target().get_index())


func test_the_sphere_begins_whole_with_no_ward_and_no_cast() -> void:
	var sphere := _target().duelist
	assert_almost_eq(sphere.health, sphere.max_health)
	assert_false(sphere.is_warded())
	assert_null(sphere.casting)
	assert_eq(_shown().marks.size(), 0, "and nothing has landed on it")


# A cast landing

func test_a_cast_lands_on_the_sphere() -> void:
	var result := _cast(&"fire_bolt")
	assert_eq(result.grade, CastResult.Grade.S)
	var streak := _only(SpellMark.Kind.STREAK)
	assert_eq(streak.at, _target().global_position)
	var fire_bolt := _spell(&"fire_bolt")
	var last_rune: Vector2 = practice.circle.global_position + fire_bolt.strokes[-1].position
	assert_almost_eq(streak.from.distance_to(last_rune), Rune.RADIUS, 0.01, "from the last rune struck")
	assert_eq(_only(SpellMark.Kind.BURST).at, _target().global_position)
	assert_eq(_only(SpellMark.Kind.GRADE).text, "S")
	assert_eq(_only(SpellMark.Kind.NUMBER).text, "16")
	assert_eq(practice.result_panel.grade.text, "S", "and the verdict is on the panel as before")


func test_every_grade_lands_and_a_better_cast_lands_wider() -> void:
	var fire_bolt := _spell(&"fire_bolt")
	var widths: Array[float] = []
	for quality in [1.0, 0.9, 0.75, 0.6, 0.4]:
		_shown().marks.clear()
		var verdict := _verdict(quality)
		var outcome: SpellOutcome = practice.land(fire_bolt, verdict)
		assert_not_null(outcome)
		assert_eq(_only(SpellMark.Kind.GRADE).text, CastResult.GRADE_NAMES[verdict.grade])
		assert_eq(_only(SpellMark.Kind.BURST).at, _target().global_position)
		widths.append(_only(SpellMark.Kind.STREAK).size)
	for i in range(1, widths.size()):
		assert_lt(widths[i], widths[i - 1])


func test_a_fizzle_sputters_and_lands_nothing() -> void:
	var result := _cast(&"fire_bolt", 20)
	assert_true(result.fizzled)
	assert_eq(_shown().count_of(SpellMark.Kind.STREAK), 0)
	assert_eq(_shown().count_of(SpellMark.Kind.BURST), 0)
	assert_eq(_shown().count_of(SpellMark.Kind.NUMBER), 0)
	assert_eq(_shown().count_of(SpellMark.Kind.SPUTTER), 1)
	assert_eq(_only(SpellMark.Kind.GRADE).text, "Fizzle")
	assert_almost_eq(_target().duelist.health, _target().duelist.max_health)


func test_a_cast_given_up_shows_nothing() -> void:
	var fire_bolt := _spell(&"fire_bolt")
	practice.spell_bar.choose_spell(fire_bolt)
	var circle: SpellCircle = practice.circle
	for i in 2:
		var stroke := fire_bolt.strokes[i]
		circle.strike(stroke.rune, stroke.position, 2_000_000 + stroke.tick * BEAT)
	assert_eq(circle.state, SpellCircle.State.CASTING)
	circle.abandon()
	assert_eq(_shown().marks.size(), 0)
	assert_eq(_heard(), [])
	assert_almost_eq(_target().duelist.health, _target().duelist.max_health)


# What the caster casts on themselves

func test_a_ward_goes_up_round_the_caster_and_runs_down() -> void:
	practice.land(_spell(&"ward"), _verdict(1.0))
	assert_eq(_shown().count_of(SpellMark.Kind.STREAK), 0, "nothing crosses: it is the caster's own")
	assert_eq(_only(SpellMark.Kind.RAISE).at, practice.circle.global_position)
	assert_true(practice.me.is_warded())
	_shown().observe()
	assert_almost_eq(_shown().ward_left(practice.me), 1.0)
	practice.advance(4.0)
	_shown().observe()
	assert_almost_eq(_shown().ward_left(practice.me), 0.5)
	practice.advance(5.0)
	_shown().observe()
	assert_false(practice.me.is_warded())
	assert_almost_eq(_shown().ward_left(practice.me), 0.0)


func test_a_ward_that_turns_blows_back_has_its_second_ring() -> void:
	practice.land(_spell(&"bulwark"), _verdict(1.0))
	assert_eq(_shown().count_of(SpellMark.Kind.RAISE), 2)


func test_a_mending_has_something_to_mend_every_time() -> void:
	for i in 2:
		_shown().marks.clear()
		practice.land(_spell(&"mend"), _verdict(1.0))
		assert_eq(_only(SpellMark.Kind.MOTES).at, practice.circle.global_position)
		assert_eq(_only(SpellMark.Kind.NUMBER).text, "+12")
	_shown().marks.clear()
	practice.land(_spell(&"restoration"), _verdict(1.0))
	assert_eq(_only(SpellMark.Kind.NUMBER).text, "+30", "the most a mending mends")


func test_a_ward_given_to_the_sphere_takes_the_next_blow() -> void:
	practice.land(_spell(&"ward"), _verdict(1.0))
	practice.land(_spell(&"exchange"), _verdict(1.0))
	assert_true(_target().duelist.is_warded())
	assert_false(practice.me.is_warded())
	_shown().marks.clear()
	practice.land(_spell(&"fire_bolt"), _verdict(1.0))
	assert_eq(_shown().count_of(SpellMark.Kind.FLARE), 1)
	assert_eq(_shown().count_of(SpellMark.Kind.SHATTER), 1)
	var numbers := _shown().marks_of(SpellMark.Kind.NUMBER)
	assert_eq(numbers.size(), 2)
	if numbers.size() == 2:
		assert_eq(numbers[0].text, "12 warded")
		assert_eq(numbers[1].text, "4")


# What the sphere is hit with

func test_the_sphere_is_whole_again_for_every_cast() -> void:
	for i in 3:
		_shown().marks.clear()
		practice.land(_spell(&"cataclysm"), _verdict(1.0))
		assert_eq(_only(SpellMark.Kind.NUMBER).text, "50")
		assert_false(_target().duelist.is_defeated())


func test_a_chill_leaves_frost_on_the_sphere_until_it_wears_off() -> void:
	practice.land(_spell(&"frost_bolt"), _verdict(1.0))
	assert_eq(_only(SpellMark.Kind.FROST).at, _target().global_position)
	assert_true(_target().duelist.is_chilled())
	_shown().observe()
	assert_almost_eq(_shown().chill_left(_target().duelist), 1.0)
	practice.advance(6.5)
	_shown().observe()
	assert_false(_target().duelist.is_chilled())


func test_a_flinch_crosses_and_has_nothing_to_break() -> void:
	practice.land(_spell(&"flinch"), _verdict(1.0))
	assert_eq(_shown().count_of(SpellMark.Kind.STREAK), 1)
	assert_eq(_shown().count_of(SpellMark.Kind.CRACK), 0)


# Casting again, choosing again, and going

func test_a_cast_made_while_the_last_is_landing_lands_as_well() -> void:
	_cast(&"fire_bolt")
	assert_eq(practice.circle.state, SpellCircle.State.READY, "the spell is laid out again at once")
	_cast(&"fire_bolt", 0, 4_000_000)
	var streaks := _shown().marks_of(SpellMark.Kind.STREAK)
	assert_eq(streaks.size(), 2)
	assert_eq(_shown().count_of(SpellMark.Kind.BURST), 2)
	for streak in streaks:
		assert_eq(streak.at, _target().global_position)
	await get_tree().create_timer(SpellShow.TRAVEL_SECONDS + 0.12).timeout
	assert_eq(_heard(), [SpellSounds.BLOW, SpellSounds.BLOW], "and both are heard")


func test_choosing_another_spell_lets_the_landing_be() -> void:
	_cast(&"fire_bolt")
	practice.spell_bar.choose(1)
	assert_eq(_shown().count_of(SpellMark.Kind.STREAK), 1)
	assert_eq(practice.result_panel.summary.text, ResultPanel.nothing_yet_text())


func test_leaving_lets_the_landing_finish_and_lands_nothing_more() -> void:
	_cast(&"fire_bolt")
	practice._on_back_pressed()
	assert_eq(_shown().count_of(SpellMark.Kind.STREAK), 1, "what was cast is still on its way")
	assert_null(practice.land(_spell(&"lightning"), _verdict(1.0)), "nothing more lands on the way out")
	assert_eq(_shown().count_of(SpellMark.Kind.STREAK), 1)
	# Well inside the second the fade takes.
	await get_tree().create_timer(SpellShow.TRAVEL_SECONDS + 0.12).timeout
	assert_eq(_heard(), [SpellSounds.BLOW], "and it gets there")


func test_the_range_can_go_while_a_spell_is_on_its_way() -> void:
	_cast(&"fire_bolt")
	var shown := _shown()
	var voice := shown.voice
	var sphere := _target()
	assert_eq(shown.count_of(SpellMark.Kind.STREAK), 1, "a spell is on its way")
	remove_child(practice)
	practice.free()
	for frame in 4:
		await get_tree().process_frame
	assert_false(is_instance_valid(shown), "the show goes with the range")
	assert_false(is_instance_valid(voice), "and so do its voices, so nothing is heard after")
	assert_false(is_instance_valid(sphere), "and so does the sphere")


# How loud it is

func test_a_spell_landing_in_the_range_is_as_loud_as_the_spells_are() -> void:
	var voice: SpellVoice = _shown().voice
	assert_eq(voice.get_child_count(), SpellVoice.VOICES)
	for player: AudioStreamPlayer in voice.get_children():
		assert_eq(player.bus, Settings.SOUND_BUSES[Settings.Sound.SPELLS])
	Settings.choose_sound_volume(Settings.Sound.SPELLS, 0.0, false)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(Settings.SOUND_BUSES[Settings.Sound.SPELLS])))
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index(Settings.SOUND_BUSES[Settings.Sound.RUNES])), "the runes still chime")
	practice.land(_spell(&"fire_bolt"), _verdict(1.0))
	_shown().announce(Time.get_ticks_usec() + TRAVEL_USEC)
	assert_eq(_heard(), [SpellSounds.BLOW], "it is the setting that silences it, and not the range")


# Drawing

func test_the_sphere_and_what_lands_on_it_can_be_drawn() -> void:
	# Nothing is looked at here. It is that nothing goes wrong.
	for id in [&"ward", &"exchange", &"fire_bolt", &"frost_bolt", &"mend", &"flinch"]:
		practice.land(_spell(id), _verdict(0.9))
	practice.land(_spell(&"spark"), _verdict(0.1))
	for frame in 8:
		await get_tree().process_frame
	assert_true(_shown().is_showing())
