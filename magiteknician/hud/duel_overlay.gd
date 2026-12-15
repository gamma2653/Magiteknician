class_name DuelOverlay
extends Control
## The card shown over the arena before a duel and after it.

## The player pressed the first button.
signal confirmed
## The player pressed the second button.
signal declined

const WON_COLOR := Color(1.0, 0.87, 0.35)
const LOST_COLOR := Color(1.0, 0.45, 0.45)
const CARD_COLOUR := Color(0.09, 0.09, 0.13)
const CARD_EDGE := Color(0.75, 0.9, 1.0, 0.25)
const SCREEN_HEIGHT := 648.0
const SCREEN_WIDTH := 1152.0
## Said in place of the table of what each side did when neither side
## finished a cast.
const NO_CASTS_TEXT := "Neither side finished a cast."

const MenuTones := preload("res://magiteknician/menus/menu_tones.gd")

@onready var heading: Label = %Heading
@onready var subheading: Label = %Subheading
@onready var body: Label = %Body
@onready var confirm: Button = %Confirm
@onready var decline: Button = %Decline
@onready var card: PanelContainer = $Card
@onready var stats_box: VBoxContainer = %Stats

## What the card shows each side did, or null when it shows nothing of it.
var stats: DuelStats


func _ready() -> void:
	confirm.pressed.connect(func (): confirmed.emit())
	decline.pressed.connect(func (): declined.emit())
	# The main menu's tones: going on, then leaving.
	MenuTones.give(self, [confirm, decline])
	# A panel lets what is under it show through, and what is under this
	# one is a spell circle with runes on it.
	var face := StyleBoxFlat.new()
	face.bg_color = CARD_COLOUR
	face.border_color = CARD_EDGE
	face.set_border_width_all(1)
	face.set_corner_radius_all(4)
	card.add_theme_stylebox_override("panel", face)
	card.resized.connect(_centre)
	body.item_rect_changed.connect(_centre)
	stats_box.item_rect_changed.connect(_centre)


# Keeps the card in the middle of the screen however much is on it. With
# the table of what each side did beside the rest it is wider, so it is
# kept in the middle across as well as down.
func _centre() -> void:
	card.size = Vector2.ZERO
	var needed := card.get_combined_minimum_size()
	card.position = Vector2(
		maxf((SCREEN_WIDTH - needed.x) / 2.0, 8.0),
		maxf((SCREEN_HEIGHT - needed.y) / 2.0, 8.0),
	)


## Introduces `opponent` and waits for the player to begin. `prologue`
## is what happens first, and is told above the rest. `footnote` is told
## after the rest.
func show_introduction(opponent: Opponent, prologue: String = "", footnote: String = "") -> void:
	heading.text = opponent.display_name
	heading.modulate = Color.WHITE
	subheading.text = opponent.title
	var parts: PackedStringArray = []
	for part in [prologue, opponent.introduction, opponent.quoted(opponent.greeting), footnote]:
		if not part.strip_edges().is_empty():
			parts.append(part.strip_edges())
	body.text = "\n\n".join(parts)
	confirm.text = "Begin"
	confirm.show()
	decline.text = "Leave"
	decline.show()
	show_stats(null)
	show()


## Says how the duel went, and shows what each side did in it. `remarks`
## are put above the figures.
func show_verdict(duel: Duel, confirm_text: String = "Duel again", remarks: PackedStringArray = []) -> void:
	var parts := remarks.duplicate()
	parts.append(verdict_text(duel))
	# A line between one thing and the next: what was said, what
	# happened, what was learned, and the figures.
	show_result(duel.player_won(), duel.opponent.display_name, "\n\n".join(parts), confirm_text, DuelStats.of(duel))


## Says who won, against whom, and whatever else there is to say. With no
## `confirm_text` there is only the one button, to leave. `stats_`, when
## there is one, is shown beside the rest.
func show_result(won: bool, opponent_name: String, text: String, confirm_text: String = "", stats_: DuelStats = null) -> void:
	heading.text = "Victory" if won else "Defeat"
	heading.modulate = WON_COLOR if won else LOST_COLOR
	subheading.text = "against %s" % [opponent_name]
	body.text = text
	confirm.text = confirm_text
	confirm.visible = not confirm_text.is_empty()
	decline.text = "Leave"
	decline.show()
	show_stats(stats_)
	show()


## Puts up a notice with no buttons under it, or with one to leave by.
## With a `confirm_text`, the first button is shown too, with that on it.
## `stats_`, when there is one, is shown beside the rest: how a duel stood
## when it ended with nobody having won.
func show_notice(title: String, subtitle: String, text: String, can_leave: bool = false, confirm_text: String = "", stats_: DuelStats = null) -> void:
	heading.text = title
	heading.modulate = Color.WHITE
	subheading.text = subtitle
	body.text = text
	confirm.text = confirm_text
	confirm.visible = not confirm_text.is_empty()
	decline.text = "Leave"
	decline.visible = can_leave
	show_stats(stats_)
	show()


## Puts what each side did beside what is said, as a table headed by the
## two sides, or takes it away when `stats_` is null. When neither side
## finished a cast, that is said in its place.
func show_stats(stats_: DuelStats) -> void:
	stats = stats_
	for child in stats_box.get_children():
		stats_box.remove_child(child)
		child.queue_free()
	stats_box.visible = stats != null
	if stats == null:
		return
	if stats.is_empty():
		stats_box.add_child(_cell(NO_CASTS_TEXT))
		return
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 18)
	var rows := stats_rows(stats)
	for row in rows.size():
		for column in rows[row].size():
			var cell := _cell(rows[row][column])
			if column > 0:
				cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			if row == 0 or column == 0:
				# The headings and the names of the figures are dimmed, as the
				# subheading is, and the figures stand out.
				cell.modulate = Color(1.0, 1.0, 1.0, 0.6)
			table.add_child(cell)
	stats_box.add_child(table)


static func _cell(text: String) -> Label:
	var cell := Label.new()
	cell.text = text
	return cell


## What the table of `stats_` says, a row at a time: the two sides'
## headings first, and then the name of each figure and what it came to for
## each side.
static func stats_rows(stats_: DuelStats) -> Array[PackedStringArray]:
	var mine := stats_.mine
	var theirs := stats_.theirs
	var rows: Array[PackedStringArray] = [
		PackedStringArray(["", stats_.player_heading, stats_.opponent_heading]),
		PackedStringArray(["Casts finished", _casts_text(mine), _casts_text(theirs)]),
		PackedStringArray(["Mean quality", _quality_text(mine), _quality_text(theirs)]),
		PackedStringArray(["Flawless", str(mine.flawless), str(theirs.flawless)]),
		PackedStringArray(["Damage dealt", str(_whole(mine.damage_dealt)), str(_whole(theirs.damage_dealt))]),
		PackedStringArray(["Warded", _warded_text(mine), _warded_text(theirs)]),
		PackedStringArray(["Healed", str(_whole(mine.healed)), str(_whole(theirs.healed))]),
		PackedStringArray(["Casts broken", str(mine.casts_broken), str(theirs.casts_broken)]),
		PackedStringArray(["Longest cadence", _cadence_text(mine), _cadence_text(theirs)]),
	]
	return rows


static func _casts_text(side: DuelStats.SideFigures) -> String:
	if side.fizzles == 0:
		return str(side.casts)
	return "%d, %d fizzled" % [side.casts, side.fizzles]


# A side that finished no cast has no quality, and not a quality of 0.
static func _quality_text(side: DuelStats.SideFigures) -> String:
	return "–" if side.casts == 0 else "%d%%" % [roundi(side.mean_quality() * 100.0)]


static func _warded_text(side: DuelStats.SideFigures) -> String:
	if side.turned_back <= 0.0:
		return str(_whole(side.damage_warded))
	return "%d, %d turned back" % [_whole(side.damage_warded), _whole(side.turned_back)]


static func _cadence_text(side: DuelStats.SideFigures) -> String:
	return "–" if side.longest_cadence == 0 else "%d in a row" % [side.longest_cadence]


# `amount` as the show writes it: to the nearest whole number, but a
# sliver is 1 and never 0.
static func _whole(amount: float) -> int:
	return 0 if amount <= 0.0 else maxi(roundi(amount), 1)


static func verdict_text(duel: Duel) -> String:
	var lines: PackedStringArray = []
	lines.append("The duel lasted %d seconds." % [roundi(duel.elapsed_seconds)])
	var casts := duel.player_casts.size()
	if casts == 0:
		lines.append("You did not finish a single cast.")
	else:
		var fizzles := 0
		for cast in duel.player_casts:
			if cast.fizzled:
				fizzles += 1
		var line := "You finished %d %s at a mean quality of %d%%" % [
			casts,
			"cast" if casts == 1 else "casts",
			roundi(duel.player_mean_quality() * 100.0),
		]
		if fizzles > 0:
			line += ", of which %d fizzled" % [fizzles]
		lines.append(line + ".")
	lines.append("You ended with %d health of %d." % [ceili(duel.player.health), roundi(duel.player.max_health)])
	return "\n".join(lines)
