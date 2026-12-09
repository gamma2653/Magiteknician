class_name PracticeTarget
extends Node2D
## What a spell lands on in the practice range: a training sphere, of the
## kind the academy's students spar with first. It is a metal sphere with
## runes set into the mesh of its face, and root-sap glowing at its heart.
##
## It casts nothing and raises no ward of its own, and it is never the
## worse for what it is hit with: it is made whole before every cast. A
## ward it is given, or a chill, lasts as long as it would on a foe.
##
## It is drawn as large as a spell circle, and is scaled down where it
## stands as an opponent's circle is in a duel, so that SpellShow draws
## what lands on it to its size.

## What it is called, as the rules know it.
const NAME := "Training Sphere"
## As large as a spell circle with its runes, which is how large SpellShow
## takes it to be.
const RADIUS := Spell.CIRCLE_RADIUS + Rune.RADIUS
## How much of RADIUS the sphere fills. Its ward is drawn just outside it.
const BODY := 0.88
## The metal, where the light falls on it and where it does not.
const METAL := Color(0.5, 0.54, 0.62)
const SHADOW := Color(0.1, 0.11, 0.15)
## Where the light comes from.
const LIGHT := Vector2(-0.45, -0.6)
const SHADING_STEPS := 7
const MESH_COLOUR := Color(0.75, 0.9, 1.0, 0.3)
## How wide the lines of the mesh are, before the sphere is scaled down.
const MESH_WIDTH := 5.0
## How large the runes set into the mesh are, before it is scaled down.
const STUD_RADIUS := 9.0
## Seconds the sap at its heart takes to brighten and dim again.
const GLOW_SECONDS := 2.6

## The sphere, as the rules know it.
var duelist := Duelist.new(NAME)


## Makes the sphere whole, as it is before every cast. Whatever it was hit
## with is forgotten. A ward or a chill it has been given is not: each
## wears off in its own time.
func mend() -> void:
	duelist.health = duelist.max_health
	duelist.casting = null


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var body := RADIUS * BODY
	var light := LIGHT.normalized()
	# The sphere, dark at its rim and lighter towards the light.
	draw_circle(Vector2.ZERO, body, SHADOW, true, -1.0, true)
	for step in SHADING_STEPS:
		var lit := float(step + 1) / SHADING_STEPS
		var radius := body * (1.0 - 0.8 * lit)
		var centre := light * (body - radius) * 0.7
		draw_circle(centre, radius, SHADOW.lerp(METAL, lit), true, -1.0, true)

	# The mesh of its face: lines of longitude and of latitude, with a rune
	# set where they cross.
	draw_line(Vector2(0.0, -body), Vector2(0.0, body), MESH_COLOUR, MESH_WIDTH, true)
	for across: float in [1.0 / 3.0, 2.0 / 3.0]:
		draw_polyline(_ellipse(body * across, body), MESH_COLOUR, MESH_WIDTH, true)
	for down: float in [-0.5, 0.0, 0.5]:
		var y := body * down
		var half := sqrt(body * body - y * y)
		draw_line(Vector2(-half, y), Vector2(half, y), MESH_COLOUR, MESH_WIDTH, true)
		for across: float in [-2.0 / 3.0, -1.0 / 3.0, 0.0, 1.0 / 3.0, 2.0 / 3.0]:
			if down == 0.0 and across == 0.0:
				# That is where the sap is.
				continue
			draw_circle(Vector2(half * across, y), STUD_RADIUS, _faded(CursorArt.SAP, 0.55), true, -1.0, true)

	# The sap at its heart, which brightens and dims as it breathes.
	var glow := 0.5 + 0.5 * sin(TAU * (Time.get_ticks_msec() / 1000.0) / GLOW_SECONDS)
	draw_circle(Vector2.ZERO, body * 0.34, _faded(CursorArt.SAP, 0.12 + 0.1 * glow), true, -1.0, true)
	draw_circle(Vector2.ZERO, body * 0.16, _faded(CursorArt.SAP, 0.7 + 0.25 * glow), true, -1.0, true)

	# A gleam where the light falls, and an edge that shows against anything.
	draw_circle(light * body * 0.55, body * 0.1, Color(1.0, 1.0, 1.0, 0.16), true, -1.0, true)
	draw_arc(Vector2.ZERO, body, 0.0, TAU, 96, CursorArt.OUTLINE, MESH_WIDTH * 1.6, true)


## The points round an ellipse `across` wide and `down` tall, either side
## of the middle, closed.
static func _ellipse(across: float, down: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var count := 48
	for i in count + 1:
		var angle := TAU * i / count
		points.append(Vector2(cos(angle) * across, sin(angle) * down))
	return points


static func _faded(colour: Color, alpha: float) -> Color:
	return Color(colour.r, colour.g, colour.b, clampf(alpha, 0.0, 1.0))
