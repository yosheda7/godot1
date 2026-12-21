extends RefCounted
## Render-only shell and mantle studies for the shore inhabitants.

const INK := Color("#192a34")
const SHELL := Color("#435e65")
const EDGE := Color("#78918a")
const BRASS := Color("#ad936b")
const PEARL := Color("#a0d7be")


static func plate(c: CanvasItem, p: PackedVector2Array, fill: Color) -> void:
	c.draw_colored_polygon(p, fill)
	var outline := p.duplicate()
	outline.append(p[0])
	c.draw_polyline(outline, INK, 1.8, true)


static func sentinel(c: CanvasItem, kind: int, facing: float, state: int, timer: float, flash: float) -> void:
	c.draw_set_transform(Vector2(0, -1), 0, Vector2(1, 0.18))
	c.draw_circle(Vector2.ZERO, 28, Color(0.03, 0.07, 0.09, 0.55), true, -1, true)
	c.draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	var shell := Color("#c5bda0") if flash > 0 else SHELL
	if kind == 0:
		# The shore runner has a low, swept profile and a split mantle.
		c.draw_line(Vector2(-12, -16), Vector2(-20, -2), EDGE, 5, true)
		c.draw_line(Vector2(8, -16), Vector2(14, -1), EDGE, 5, true)
		plate(c, PackedVector2Array([Vector2(-34, -17), Vector2(-19, -43), Vector2(6, -53), Vector2(19, -40), Vector2(15, -19), Vector2(-3, -10)]), shell)
		plate(c, PackedVector2Array([Vector2(-23, -33), Vector2(-31, -45), Vector2(-9, -49), Vector2(3, -42), Vector2(-11, -27)]), Color("#58746f"))
		c.draw_polyline(PackedVector2Array([Vector2(-25, -34), Vector2(-13, -39), Vector2(1, -41)]), BRASS, 1.6, true)
		plate(c, PackedVector2Array([Vector2(3, -48), Vector2(14, -55), Vector2(24, -48), Vector2(22, -36), Vector2(11, -32)]), Color("#637e79"))
		c.draw_line(Vector2(13, -45), Vector2(20, -44), PEARL, 2.4, true)
	else:
		# Bellwardens carry a broad, fluted shell with a visible seam.
		c.draw_line(Vector2(-11, -15), Vector2(-16, -2), EDGE, 6, true)
		c.draw_line(Vector2(10, -15), Vector2(15, -2), EDGE, 6, true)
		plate(c, PackedVector2Array([Vector2(-24, -13), Vector2(-20, -49), Vector2(-13, -68), Vector2(1, -74), Vector2(16, -65), Vector2(24, -42), Vector2(25, -13), Vector2(5, -9)]), shell)
		c.draw_arc(Vector2(0, -43), 24, PI, TAU, 24, BRASS, 3, true)
		for x in [-16, -8, 1, 10, 18]:
			c.draw_line(Vector2(x * 0.65, -43), Vector2(x, -17), EDGE, 1.4, true)
		c.draw_circle(Vector2(4, -57), 10, INK, true, -1, true)
		c.draw_line(Vector2(3, -58), Vector2(10, -57), PEARL, 2.5, true)
	if state == 1:
		var duration := 0.95 if kind == 1 else 0.52
		c.draw_arc(Vector2(0, -39), 31 if kind == 0 else 39, -PI * 0.5, -PI * 0.5 + TAU * clampf(1 - timer / duration, 0, 1), 36, Color("#dfaa72"), 2.2, true)
	elif state == 2:
		c.draw_arc(Vector2(22, -34), 35, -0.85, 0.85, 28, Color("#d8aa77"), 3, true)
	elif state == 4:
		c.draw_arc(Vector2(0, -38), 30, 0, TAU, 32, Color(0.55, 0.85, 0.74, 0.6), 1.5, true)
	c.draw_set_transform(Vector2.ZERO)


static func keeper(c: CanvasItem, facing: float, phase_two: bool, state: int, warning: float, flash: float) -> void:
	c.draw_set_transform(Vector2(0, -2), 0, Vector2(1, 0.17))
	c.draw_circle(Vector2.ZERO, 42, Color(0.04, 0.05, 0.09, 0.65), true, -1, true)
	c.draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	var mantle := Color("#b6a59a") if flash > 0 else Color("#665467")
	c.draw_line(Vector2(-15, -22), Vector2(-21, -2), INK, 9, true)
	c.draw_line(Vector2(15, -22), Vector2(22, -2), INK, 9, true)
	plate(c, PackedVector2Array([Vector2(-35, -5), Vector2(-30, -44), Vector2(-22, -73), Vector2(-8, -85), Vector2(17, -78), Vector2(28, -49), Vector2(37, -7), Vector2(12, -13), Vector2(-4, -4)]), mantle)
	c.draw_polyline(PackedVector2Array([Vector2(-26, -49), Vector2(-15, -65), Vector2(2, -71), Vector2(20, -61)]), BRASS, 3, true)
	for x in [-24, -13, 0, 13, 25]:
		c.draw_line(Vector2(x * 0.55, -57), Vector2(x, -18), Color("#897985"), 1.5, true)
	plate(c, PackedVector2Array([Vector2(-14, -78), Vector2(-12, -94), Vector2(0, -103), Vector2(13, -95), Vector2(17, -81), Vector2(7, -72), Vector2(-5, -72)]), Color("#58495e"))
	c.draw_arc(Vector2(0, -90), 19, PI, TAU, 24, BRASS, 2.5, true)
	c.draw_line(Vector2(3, -88), Vector2(12, -88), PEARL, 3, true)
	c.draw_circle(Vector2(0, -64), 3.5, BRASS, true, -1, true)
	if phase_two:
		c.draw_arc(Vector2(0, -91), 25, PI * 1.04, TAU * 0.98, 32, Color("#d7a071"), 2.5, true)
	if state == 2:
		c.draw_arc(Vector2(0, -48), 64, -PI * 0.5, -PI * 0.5 + TAU * clampf(1 - warning, 0, 1), 48, Color("#efad73"), 3, true)
	elif state == 3:
		c.draw_arc(Vector2(24, -43), 69, -0.85, 0.85, 36, Color("#e5a274"), 5, true)
	elif state == 5:
		c.draw_arc(Vector2(0, -48), 48, 0, TAU, 40, PEARL, 2, true)
	c.draw_set_transform(Vector2.ZERO)
