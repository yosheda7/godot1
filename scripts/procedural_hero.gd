extends Node2D
## Render-only rig. The parent owns all movement, timing and collision.

const INK := Color("#14232e")
const CLOTH := Color("#285366")
const LIGHT := Color("#628a91")
const EDGE := Color("#9ab5ae")
const GOLD := Color("#d6aa63")
const GLOW := Color("#8ce0ca")
const SHADOW := Color("#1b3546")

var phase := 0.0
var cloth_phase := 0.0
var stride := 0.0
var lean := 0.0
var lift := 0.0
var wind := 0.0
var last_pose := "idle"


func _process(delta: float) -> void:
	var actor = get_parent()
	if actor == null:
		return
	var speed: float = absf(actor.velocity.x)
	var moving: float = clampf(speed / 310.0, 0.0, 1.0)
	var airborne: bool = not actor.is_on_floor()
	var dashing: bool = actor.dash_timer > 0.0
	var target_stride := moving * (0.62 if moving < 0.75 else 1.0)
	var target_lean := moving * 0.12
	var target_lift := 0.0
	var target_wind := moving * 0.65
	last_pose = "run" if moving >= 0.75 else ("walk" if moving > 0.08 else "idle")
	if airborne:
		last_pose = "rise" if actor.velocity.y < 0.0 else "fall"
		target_lift = 0.8 if actor.velocity.y < 0.0 else -0.65
		target_lean = 0.12
		target_wind = 0.75
	if dashing:
		last_pose = "dash"
		target_lean = 0.52
		target_wind = 1.6
		target_stride = 0.35
	if actor.parry_timer > 0.0:
		last_pose = "parry"
		target_lean = -0.12
		target_wind = 0.25
	if actor.attack != 0:
		last_pose = "attack"
		target_lean = 0.20
		target_wind = 0.8
	if actor.dead:
		last_pose = "fallen"
		target_lean = 0.0
		target_stride = 0.0
		target_lift = -0.8
	phase = fmod(phase + delta * (1.5 + moving * 8.5), TAU)
	cloth_phase = fmod(cloth_phase + delta * (3.0 + moving * 5.0), TAU)
	stride = move_toward(stride, target_stride, delta * 5.0)
	lean = move_toward(lean, target_lean, delta * 2.8)
	lift = move_toward(lift, target_lift, delta * 4.5)
	wind = move_toward(wind, target_wind, delta * 4.0)
	queue_redraw()


func _draw() -> void:
	var actor = get_parent()
	if actor == null:
		return
	var face: float = actor.facing
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(face, 1.0))
	# The ground shadow stays in world space while the upper body leans.
	draw_set_transform(Vector2(0, -1), 0.0, Vector2(1, 0.19))
	draw_circle(Vector2.ZERO, 19, Color(0.02, 0.06, 0.09, 0.55), true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(face, 1.0))
	if actor.dash_timer > 0.0:
		for i in range(5, 0, -1):
			var x := -float(i) * 15.0
			var a := 0.19 * (1.0 - float(i) / 6.0)
			var trail := PackedVector2Array([Vector2(x - 25, -36), Vector2(x + 9, -48), Vector2(x + 1, -30), Vector2(x - 31, -24)])
			draw_colored_polygon(trail, Color(GLOW, a))
			draw_line(Vector2(x - 32, -27), Vector2(x + 5, -32), Color(EDGE, a), 1.4, true)
	var bob := sin(phase * 2.0) * 1.8 * stride + sin(cloth_phase * 0.66) * 0.65
	var hip := Vector2(-2, -23 + bob)
	var shoulder := Vector2(lean * 25.0, -42 + bob)
	var head := shoulder + Vector2(3 + lean * 5.0, -10)
	var swing := sin(phase) * 11.0 * stride
	var foot_a := Vector2(-6 + swing - lift * 4.0, -maxf(0.0, cos(phase)) * 5.0 * stride - absf(lift) * 3.0)
	var foot_b := Vector2(5 - swing + lift * 4.0, -maxf(0.0, -cos(phase)) * 5.0 * stride - absf(lift) * 4.0)
	limb(hip + Vector2(-3, 1), foot_a, SHADOW, 5.0, -3.0)
	boot(foot_a, SHADOW)
	limb(hip + Vector2(3, 1), foot_b, LIGHT, 5.5, 3.0)
	boot(foot_b, CLOTH)
	# Layered hem follows a continuous wind field with a delayed ripple.
	var flutter := sin(cloth_phase) * (2.0 + wind * 2.0)
	var tail := Vector2(-19 - wind * 10.0, -17 + flutter - wind * 5.0)
	var cape := PackedVector2Array([
		shoulder + Vector2(-8, -2), shoulder + Vector2(6, 1),
		hip + Vector2(9, 3), hip + Vector2(1, 8),
		hip + Vector2(-9, 6 + flutter * 0.3), tail,
		tail + Vector2(4, -8), shoulder + Vector2(-11, 8)])
	shape(cape, CLOTH, INK)
	draw_polyline(PackedVector2Array([shoulder + Vector2(-8, 3), tail + Vector2(5, -4), hip + Vector2(-5, 4)]), LIGHT, 1.2, true)
	draw_polyline(PackedVector2Array([shoulder + Vector2(-7, 5), shoulder + Vector2(-10, 14), tail + Vector2(5, -3)]), Color(EDGE, 0.58), 0.8, true)
	for i in range(4):
		var stitch := tail.lerp(hip + Vector2(-6, 4), float(i + 1) / 5.0)
		draw_line(stitch, stitch + Vector2(1, -2.2), Color(GOLD, 0.75), 0.8, true)
	draw_line(hip + Vector2(-6, 5), tail + Vector2(1, -2), Color(GOLD, 0.75), 1.2, true)
	shape(PackedVector2Array([shoulder + Vector2(-5, 0), shoulder + Vector2(6, 0), hip + Vector2(7, 1), hip + Vector2(-6, 2)]), SHADOW, INK)
	draw_line(hip + Vector2(-6, -1), hip + Vector2(7, -2), GOLD, 2.0, true)
	var hand := shoulder + Vector2(8, 12)
	if actor.attack != 0:
		var data: Dictionary = actor.ATTACKS[actor.attack]
		var progress := clampf(float(actor.attack_time) / (float(data.startup) + float(data.active) + float(data.recovery)), 0.0, 1.0)
		var sweep := sin(progress * PI)
		hand = shoulder + Vector2(5 + sweep * 18, 10 - sweep * 17)
		if actor.attack == 4:
			hand = shoulder + Vector2(3 + sweep * 16, -10 + sweep * 20)
	elif actor.parry_timer > 0.0:
		hand = shoulder + Vector2(13, 2)
	else:
		hand += Vector2(-swing * 0.65, -absf(lift) * 3.0)
	limb(shoulder + Vector2(-3, 2), shoulder + Vector2(-8 + swing * 0.5, 12), SHADOW, 4.2, -2)
	limb(shoulder + Vector2(4, 2), hand, LIGHT, 4.5, 2)
	draw_circle(hand, 2.7, GOLD, true, -1.0, true)
	# Hood, inset face and a single luminous eye make the silhouette readable.
	var hood := PackedVector2Array([head + Vector2(-11, 3), head + Vector2(-11, -3), head + Vector2(-7, -8), head + Vector2(-3, -11), head + Vector2(3, -10), head + Vector2(9, -4), head + Vector2(8, 4), head + Vector2(0, 8)])
	shape(hood, CLOTH, INK)
	draw_polyline(PackedVector2Array([head + Vector2(-8, -4), head + Vector2(-3, -8), head + Vector2(3, -7)]), EDGE, 1.4, true)
	shape(PackedVector2Array([head + Vector2(2, -4), head + Vector2(8, -2), head + Vector2(7, 4), head + Vector2(2, 6), head + Vector2(-1, 1)]), Color("#708c8e"), INK)
	draw_line(head + Vector2(3, -1), head + Vector2(7, -1), GLOW, 1.7, true)
	var scarf := PackedVector2Array([shoulder + Vector2(5, -1), shoulder + Vector2(-7, -3), shoulder + Vector2(-15 - wind * 10, 1 + flutter), shoulder + Vector2(-22 - wind * 9, 4 + flutter), shoulder + Vector2(-9, 2)])
	shape(scarf, Color("#557a7e"), INK)
	draw_circle(shoulder + Vector2(3, 3), 2.5, GOLD, true, -1.0, true)
	if actor.damage_flash > 0.0:
		draw_arc(head, 11, PI, TAU, 14, Color("#f1a187"), 1.5, true)
	if actor.parry_timer > 0.0:
		var parry_color := GOLD if actor.parry_age <= actor.PERFECT_WINDOW else GLOW
		draw_arc(Vector2(1, -29), 34, -1.4, 1.4, 32, Color(parry_color, 0.85), 2.5, true)
	if actor.attack != 0 and actor.is_attack_active():
		if actor.attack == 7:
			for i in range(3):
				draw_arc(Vector2(4, -31), 24 + i * 12, -0.65, 0.65, 28, Color(GLOW, 0.8 - i * 0.18), 2.0, true)
		elif actor.attack == 6:
			draw_arc(Vector2(0, -8), 28, 0, PI, 24, Color(GOLD, 0.8), 3.0, true)
		else:
			var col := GOLD if actor.attack == 4 else GLOW
			var radius := 53.0 if actor.attack == 4 else 43.0
			draw_arc(Vector2(5, -31), radius, -1.05, 0.65, 32, Color(col, 0.8), 3.5, true)
			draw_arc(Vector2(5, -31), radius - 5.0, -0.85, 0.5, 28, Color(col, 0.38), 1.3, true)
	draw_set_transform(Vector2.ZERO)


func shape(points: PackedVector2Array, fill: Color, outline: Color) -> void:
	draw_colored_polygon(points, fill)
	var edge := points.duplicate()
	edge.append(points[0])
	draw_polyline(edge, outline, 1.7, true)


func limb(a: Vector2, b: Vector2, col: Color, width: float, bend: float) -> void:
	var mid := a.lerp(b, 0.55) + Vector2(bend, 0)
	draw_polyline(PackedVector2Array([a, mid, b]), INK, width + 2.0, true)
	draw_polyline(PackedVector2Array([a, mid, b]), col, width, true)


func boot(p: Vector2, col: Color) -> void:
	draw_line(p + Vector2(-2, -2), p + Vector2(5, 0), INK, 5.0, true)
	draw_line(p + Vector2(-2, -3), p + Vector2(4, -1), col, 3.0, true)
