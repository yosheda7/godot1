extends RefCounted
## Cached, seeded illustration geometry. All coordinates are visual only.

const INK := Color("#192d38")
const ROCK := Color("#334953")
const ROCK_LIGHT := Color("#52676a")
const MOSS := Color("#667d72")
const RIM := Color("#91a69a")
const BRASS := Color("#a68e68")
const TILE_WIDTH := 1800.0

var hills: Array[Dictionary] = []
var terrain: Array[Dictionary] = []
var props: Array[Dictionary] = []
var sky: Array[Color] = []
var built := false


func build(platforms: Array) -> void:
	if built:
		return
	built = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 247189
	for i in range(48):
		var t := float(i) / 47.0
		sky.append(Color("#101e32").lerp(Color("#527677"), pow(t, 1.6)))
	for layer in range(3):
		var ridge := PackedVector2Array()
		var cuts: Array[PackedVector2Array] = []
		var base := 270.0 + layer * 77.0
		var amplitude := 58.0 - layer * 10.0
		for i in range(121):
			var a := TAU * float(i) / 120.0
			var h := sin(a * (3 + layer) + layer * 1.8) * 0.53
			h += sin(a * (8 + layer * 2) + 0.8) * 0.29
			h += sin(a * 19.0 + 2.0) * 0.13 + sin(a * 31.0) * 0.05
			ridge.append(Vector2(TILE_WIDTH * i / 120.0, base + h * amplitude))
		for i in range(75):
			var x := rng.randf_range(10.0, TILE_WIDTH - 60.0)
			var idx := mini(119, int(x / TILE_WIDTH * 120.0))
			var y := ridge[idx].y + rng.randf_range(12.0, 70.0)
			cuts.append(PackedVector2Array([Vector2(x, y), Vector2(x + 14, y + 3), Vector2(x + rng.randf_range(25, 52), y + rng.randf_range(5, 11))]))
		var silhouette := ridge.duplicate()
		silhouette.append(Vector2(TILE_WIDTH, 610))
		silhouette.append(Vector2(0, 610))
		var cut_lines := PackedVector2Array()
		for line in cuts:
			for j in range(line.size() - 1):
				cut_lines.append_array(PackedVector2Array([line[j], line[j + 1]]))
		hills.append({"silhouette": silhouette, "cuts": cut_lines})
	for rect in platforms:
		terrain.append(make_ledge(rect, rng))
	# Props are positioned deliberately, with seeded variation in their profiles.
	for x in [470, 1190, 1760, 2430, 3000, 3570, 4230]:
		props.append({"kind": "ruin", "at": Vector2(x, 610), "seed": rng.randi()})
	for x in [600, 1340, 1830, 2500, 2950, 3590, 4110, 4400]:
		props.append({"kind": "weed", "at": Vector2(x, 610), "seed": rng.randi()})
	for x in [2190, 3340]:
		props.append({"kind": "wreck", "at": Vector2(x, 608), "seed": rng.randi()})


func make_ledge(r: Rect2, rng: RandomNumberGenerator) -> Dictionary:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var marks := PackedVector2Array()
	var facets: Array[PackedVector2Array] = []
	var facet_colors: Array[Color] = []
	var etching := PackedVector2Array()
	var count := maxi(2, int(r.size.x / 19.0))
	for i in range(count + 1):
		var x := r.position.x + r.size.x * float(i) / count
		var jitter := 0.0 if i == 0 or i == count else rng.randf_range(-2.0, 2.0)
		top.append(Vector2(x, r.position.y + jitter))
		bottom.append(Vector2(x, r.end.y + rng.randf_range(-4, 3)))
	var body := top.duplicate()
	bottom.reverse()
	body.append_array(bottom)
	for i in range(count):
		var x := r.position.x + r.size.x * float(i) / count
		var w := r.size.x / count
		if rng.randf() < 0.42:
			var y2 := r.position.y + rng.randf_range(4, 7)
			marks.append_array(PackedVector2Array([Vector2(x + 2, y2), Vector2(x + w * rng.randf_range(0.5, 0.95), y2 + rng.randf_range(-1, 2))]))
	if r.size.y > 35:
		# Broad, interlocking strata share edges. Fine cuts follow the stone grain.
		var palette := [Color("#344b53"), Color("#394f56"), Color("#30464f"), Color("#3c5056")]
		for row in range(3):
			var x := r.position.x
			var y := r.position.y + 8 + row * (r.size.y - 8) / 3.0
			var h := (r.size.y - 8) / 3.0
			var slant := rng.randf_range(-4, 5)
			while x < r.end.x - 1:
				var width := minf(rng.randf_range(46, 105), r.end.x - x)
				var end_x := x + width
				var next_slant := rng.randf_range(-4, 5)
				var p := PackedVector2Array([
					Vector2(x, y + slant), Vector2(x + width * 0.53, y + rng.randf_range(-2, 2)),
					Vector2(end_x, y + next_slant), Vector2(end_x - minf(5, width * 0.12), y + h),
					Vector2(x + minf(4, width * 0.1), y + h - 1)])
				facets.append(p)
				facet_colors.append(palette[rng.randi_range(0, palette.size() - 1)])
				if width > 18:
					var a := Vector2(x + 5, y + h * 0.57)
					etching.append_array(PackedVector2Array([a, a + Vector2(width * 0.36, -2), a + Vector2(width * 0.36, -2), a + Vector2(width * 0.63, -1)]))
					var crack := Vector2(end_x - 3, y + next_slant)
					etching.append_array(PackedVector2Array([crack, crack + Vector2(-3, h * 0.4), crack + Vector2(-3, h * 0.4), crack + Vector2(2, h * 0.69)]))
				x = end_x
				slant = next_slant
	return {"rect": r, "body": body, "top": top, "marks": marks, "facets": facets, "colors": facet_colors, "etching": etching}


func draw_background(c: CanvasItem, camera_x: float, time: float) -> void:
	var left := camera_x - 660.0
	for i in range(sky.size()):
		c.draw_rect(Rect2(left, i * 15.2, 1320, 16.2), sky[i])
	var moon := Vector2(left + 1000, 125)
	for i in range(6, 0, -1):
		c.draw_circle(moon, 32 + i * 5, Color(0.62, 0.77, 0.70, 0.018), true, -1, true)
	c.draw_circle(moon, 31, Color("#a1b7a6"), true, -1, true)
	c.draw_circle(moon + Vector2(10, -5), 30, Color("#647e7c"), true, -1, true)
	var colors := [Color("#344d5c"), Color("#284351"), Color("#203944")]
	var factors := [0.08, 0.20, 0.37]
	for layer in range(hills.size()):
		var h: Dictionary = hills[layer]
		var shift := fposmod(camera_x * factors[layer], TILE_WIDTH)
		for repeat in range(2):
			var x := left - shift + repeat * TILE_WIDTH
			if x + TILE_WIDTH < left or x > left + 1320:
				continue
			c.draw_set_transform(Vector2(x, 0))
			c.draw_colored_polygon(h.silhouette, colors[layer])
			c.draw_multiline(h.cuts, Color(0.55, 0.65, 0.62, 0.12), 1.0, true)
			c.draw_set_transform(Vector2.ZERO)
	for i in range(3):
		var x := left + fposmod(240.0 + i * 520.0 - camera_x * 0.29, 1560.0)
		if x < left + 1380:
			draw_distant_ruin(c, Vector2(x, 424 + i * 9), i)
	# Translucent, feathered veils drift behind the playable silhouettes.
	for band in range(3):
		var upper := PackedVector2Array()
		var middle := PackedVector2Array()
		var lower := PackedVector2Array()
		for i in range(19):
			var x := left - 40 + i * 78.0
			var wave := sin(i * 0.53 + time * 0.24 + band * 2.0) * 8.0
			var y := 423.0 + band * 42.0 + wave
			upper.append(Vector2(x, y - 9 - band * 2))
			middle.append(Vector2(x, y + 5))
			lower.append(Vector2(x, y + 20 + band * 3))
		draw_veil(c, upper, middle, lower)
	for i in range(42):
		var x := left + fposmod(i * 113.7 - camera_x * 0.12 + time * 2.0, 1320.0)
		var y := 110.0 + fposmod(i * 67.3 + sin(time * 0.4 + i) * 8.0, 420.0)
		c.draw_circle(Vector2(x, y), 0.8 + fposmod(i * 0.37, 1.1), Color(0.65, 0.81, 0.74, 0.30), true, -1, true)


func draw_veil(c: CanvasItem, upper: PackedVector2Array, middle: PackedVector2Array, lower: PackedVector2Array) -> void:
	var transparent := Color(0.55, 0.70, 0.66, 0.0)
	var visible := Color(0.55, 0.70, 0.66, 0.065)
	var top_strip := upper.duplicate()
	var bottom_strip := middle.duplicate()
	var reverse_middle := middle.duplicate()
	var reverse_lower := lower.duplicate()
	reverse_middle.reverse()
	reverse_lower.reverse()
	top_strip.append_array(reverse_middle)
	bottom_strip.append_array(reverse_lower)
	var top_colors := PackedColorArray()
	var bottom_colors := PackedColorArray()
	for i in range(upper.size()):
		top_colors.append(transparent)
		bottom_colors.append(visible)
	for i in range(upper.size()):
		top_colors.append(visible)
		bottom_colors.append(transparent)
	c.draw_polygon(top_strip, top_colors)
	c.draw_polygon(bottom_strip, bottom_colors)


func draw_distant_ruin(c: CanvasItem, base: Vector2, variant: int) -> void:
	var col := Color("#29434d")
	var edge := Color("#38545b")
	var h := 65.0 + variant * 21.0
	c.draw_colored_polygon(PackedVector2Array([base + Vector2(-26, 0), base + Vector2(-20, -h), base + Vector2(-13, -h - 9), base + Vector2(-8, -h + 5), base + Vector2(-9, 0)]), col)
	c.draw_colored_polygon(PackedVector2Array([base + Vector2(9, 0), base + Vector2(10, -h + 18), base + Vector2(21, -h + 8), base + Vector2(28, 0)]), col)
	c.draw_arc(base + Vector2(0, -h + 18), 17, PI, TAU - 0.35, 18, col, 8, true)
	c.draw_line(base + Vector2(-18, -h + 6), base + Vector2(-15, -h + 27), edge, 1.5, true)


func draw_terrain(c: CanvasItem, camera_x: float) -> void:
	var view := Rect2(camera_x - 730, 0, 1460, 740)
	for entry in terrain:
		var r: Rect2 = entry.rect
		if camera_x >= 0.0 and not view.intersects(r):
			continue
		paint(c, entry.body, INK)
		var inset: PackedVector2Array = entry.body
		paint(c, inset, ROCK)
		for i in range(entry.facets.size()):
			paint(c, entry.facets[i], entry.colors[i])
		if entry.etching.size() > 0:
			c.draw_multiline(entry.etching, Color(0.46, 0.54, 0.49, 0.45), 1.0, true)
		c.draw_polyline(entry.top, MOSS, 5.0, true)
		c.draw_polyline(entry.top, RIM, 1.5, true)
		c.draw_multiline(entry.marks, Color("#71847b"), 1.15, true)
	for prop in props:
		var at: Vector2 = prop.at
		if camera_x >= 0.0 and not view.grow(180).has_point(at):
			continue
		match prop.kind:
			"weed":
				draw_weed(c, at, prop.seed)
			"ruin":
				draw_ruin(c, at, prop.seed)
			"wreck":
				draw_wreck(c, at, prop.seed)


func draw_weed(c: CanvasItem, at: Vector2, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(rng.randi_range(7, 11)):
		var root := at + Vector2(rng.randf_range(-18, 18), 0)
		var tip := root + Vector2(rng.randf_range(-30, 30), -rng.randf_range(16, 48))
		var mid := root.lerp(tip, 0.52) + Vector2(7, 0)
		c.draw_polyline(PackedVector2Array([root, mid, tip]), Color("#526e63"), 2.0, true)
		var normal := (tip - mid).orthogonal().normalized()
		var center := mid.lerp(tip, 0.48)
		paint(c, PackedVector2Array([mid, center + normal * 2.8, tip, center - normal * 1.8]), Color("#779080"))
		c.draw_line(mid, tip, Color(0.52, 0.62, 0.53, 0.55), 0.8, true)


func draw_ruin(c: CanvasItem, at: Vector2, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var height := rng.randf_range(76, 118)
	var variant := seed_value % 3
	for side in [-1, 1]:
		var x: float = side * 29.0
		var top := -height + 25.0
		if variant == 1 and side == 1:
			top += 27
		var pts := PackedVector2Array([at + Vector2(x - 12, 0), at + Vector2(x - 9, top + 5), at + Vector2(x + 5, top), at + Vector2(x + 11, -4)])
		paint(c, pts, ROCK_LIGHT)
		c.draw_polyline(pts, INK, 1.8, true)
		for j in range(1, 5):
			var y := at.y + top * float(j) / 5.0
			c.draw_line(Vector2(at.x + x - 8, y), Vector2(at.x + x + 8, y - 2), INK, 1.5, true)
			c.draw_line(Vector2(at.x + x - 6, y + 3), Vector2(at.x + x + 3, y + 1), MOSS, 1.1, true)
	var arch := at + Vector2(0, -height + 26)
	for i in range(9):
		if (variant == 1 and i > 4) or (variant == 2 and i == 3):
			continue
		var a := PI + PI * i / 9.0
		var b := PI + PI * (i + 1) / 9.0
		var stone := PackedVector2Array([arch + Vector2.from_angle(a + 0.015) * 22, arch + Vector2.from_angle(a + 0.015) * 39, arch + Vector2.from_angle(b - 0.015) * 39, arch + Vector2.from_angle(b - 0.015) * 22])
		paint(c, stone, ROCK_LIGHT if i % 3 else MOSS)
		c.draw_polyline(stone, INK, 1.3, true)
	if variant != 2:
		var bell := arch + Vector2(4, 12)
		c.draw_line(arch + Vector2(4, -20), bell, BRASS, 1.8, true)
		paint(c, PackedVector2Array([bell + Vector2(-5, 0), bell + Vector2(5, 0), bell + Vector2(10, 13), bell + Vector2(1, 11), bell + Vector2(-9, 14)]), BRASS)
		c.draw_line(bell + Vector2(2, 1), bell + Vector2(-1, 10), INK, 1.6, true)


func draw_wreck(c: CanvasItem, at: Vector2, seed_value: int) -> void:
	var tilt := float(seed_value % 9) - 4.0
	var hull := PackedVector2Array([at + Vector2(-90, -13), at + Vector2(-62, 12), at + Vector2(39, 17), at + Vector2(78, -1), at + Vector2(95, -25), at + Vector2(25, -9)])
	paint(c, hull, Color("#283c44"))
	c.draw_polyline(hull, Color("#52656a"), 2.5, true)
	for i in range(8):
		var x := -57.0 + i * 15.0
		c.draw_line(at + Vector2(x, -8), at + Vector2(x + 5, 10), Color("#536367"), 1.5, true)
	c.draw_line(at + Vector2(-8, -8), at + Vector2(10 + tilt, -98), Color("#3d5157"), 5.0, true)
	c.draw_line(at + Vector2(-37, -55), at + Vector2(28, -67), Color("#526469"), 3.0, true)
	c.draw_line(at + Vector2(10 + tilt, -96), at + Vector2(68, -20), Color("#506267"), 1.3, true)


func paint(c: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	c.draw_colored_polygon(points, color)


func draw_memory(c: CanvasItem, p: Vector2, time: float) -> void:
	var pulse := 1.0 + sin(time * 2.4) * 0.08
	for i in range(5, 0, -1):
		c.draw_circle(p, (10 + i * 7) * pulse, Color(0.92, 0.72, 0.36, 0.025 + (5 - i) * 0.012), true, -1, true)
	c.draw_arc(p, 25 * pulse, time * 0.3, time * 0.3 + 1.7, 28, Color("#bc995c"), 1.3, true)
	c.draw_arc(p, 25 * pulse, time * 0.3 + PI, time * 0.3 + PI + 1.7, 28, Color("#78b9a9"), 1.3, true)
	var gem := PackedVector2Array([p + Vector2(0, -19), p + Vector2(10, -3), p + Vector2(5, 9), p + Vector2(0, 17), p + Vector2(-9, 0)])
	c.draw_colored_polygon(gem, Color("#c8954d"))
	c.draw_colored_polygon(PackedVector2Array([gem[0], p + Vector2(1, -2), gem[3], gem[4]]), Color("#f4d991"))
	c.draw_line(gem[0], gem[3], Color("#fff1bf"), 1.4, true)
	for i in range(4):
		var a := time * 0.55 + i * TAU / 4.0
		var q := p + Vector2(cos(a) * 31, sin(a) * 22)
		c.draw_circle(q, 1.5, Color("#d1b370"), true, -1, true)


func draw_gate(c: CanvasItem, unlocked: bool) -> void:
	var center := Vector2(1150, 410)
	var glow := Color("#83d5bb") if unlocked else Color("#ac816b")
	c.draw_rect(Rect2(1095, 409, 110, 201), Color("#20343d"))
	for side in [-1, 1]:
		var x: float = center.x + side * 58
		for row in range(7):
			var y := 410.0 + row * 28.0
			var offset := sin(row * 2.1 + side) * 2.0
			var block := PackedVector2Array([Vector2(x - 9 + offset, y), Vector2(x + 9, y + 2), Vector2(x + 8, y + 26), Vector2(x - 10, y + 27)])
			c.draw_colored_polygon(block, ROCK_LIGHT if row % 3 else ROCK)
			c.draw_line(Vector2(x - 6, y + 4), Vector2(x + 4, y + 3), MOSS, 1.6, true)
	for i in range(11):
		var a := PI + PI * i / 11.0
		var b := PI + PI * (i + 1) / 11.0
		var wedge := PackedVector2Array([center + Vector2.from_angle(a) * 50, center + Vector2.from_angle(a + 0.012) * 68, center + Vector2.from_angle(b - 0.012) * 68, center + Vector2.from_angle(b) * 50])
		c.draw_colored_polygon(wedge, ROCK_LIGHT if i % 3 else MOSS)
	c.draw_arc(center, 49, PI, TAU, 44, BRASS, 2, true)
	for i in range(5):
		var x := 1112.0 + i * 19.0
		c.draw_line(Vector2(x, 427), Vector2(x, 595), Color("#455d60"), 2, true)
		for j in range(3):
			var p := Vector2(x, 454 + j * 51)
			c.draw_polyline(PackedVector2Array([p + Vector2(-4, 0), p + Vector2(0, -6), p + Vector2(4, 0), p + Vector2(0, 6), p + Vector2(-4, 0)]), glow, 1.3, true)
	c.draw_arc(Vector2(1150, 504), 22, 0, TAU, 32, glow, 2, true)


func draw_arena_background(c: CanvasItem, time: float) -> void:
	for i in range(32):
		var color := Color("#181c30").lerp(Color("#493848"), float(i) / 31.0)
		c.draw_rect(Rect2(-25, i * 23, 1330, 24), color)
	var window := Vector2(640, 255)
	for i in range(7, 0, -1):
		c.draw_circle(window, 68 + i * 11, Color(0.73, 0.47, 0.48, 0.025), true, -1, true)
	c.draw_circle(window, 65, Color("#a2797d"), true, -1, true)
	c.draw_arc(window, 74, 0, TAU, 80, Color("#594452"), 5, true)
	for i in range(16):
		var a := TAU * i / 16.0
		c.draw_line(window + Vector2.from_angle(a) * 67, window + Vector2.from_angle(a) * 81, BRASS, 1.6, true)
	for x in [50.0, 245.0, 1035.0, 1230.0]:
		var base := Vector2(x, 610)
		plate_arena(c, base)
	for i in range(18):
		var x := fposmod(i * 91.7 + time * 3.0, 1280.0)
		var y := 130.0 + fposmod(i * 49.3 + sin(time * 0.5 + i) * 6.0, 380.0)
		c.draw_circle(Vector2(x, y), 1.3, Color(0.83, 0.65, 0.54, 0.35), true, -1, true)


func plate_arena(c: CanvasItem, base: Vector2) -> void:
	var p := PackedVector2Array([base + Vector2(-24, 0), base + Vector2(-19, -300), base + Vector2(-28, -330), base + Vector2(23, -341), base + Vector2(17, -302), base + Vector2(25, 0)])
	c.draw_colored_polygon(p, Color("#302a3d"))
	c.draw_polyline(p, Color("#49364a"), 3, true)
	for i in range(7):
		var y := base.y - 23 - i * 43
		c.draw_line(Vector2(base.x - 17, y), Vector2(base.x + 16, y - 5), Color("#554255"), 2, true)
		c.draw_line(Vector2(base.x - 9, y + 5), Vector2(base.x - 4, y + 16), Color("#44394a"), 1.5, true)


func draw_arena_floor(c: CanvasItem, time: float) -> void:
	c.draw_rect(Rect2(0, 610, 1280, 110), Color("#292536"))
	c.draw_line(Vector2(0, 610), Vector2(1280, 610), Color("#987c83"), 4, true)
	for i in range(24):
		var x := i * 57.0
		c.draw_polyline(PackedVector2Array([Vector2(x, 614), Vector2(x + 8, 641), Vector2(x + 2, 668), Vector2(x + 17, 720)]), Color("#45394b"), 1.5, true)
	for i in range(4):
		var y := 631.0 + i * 24
		c.draw_line(Vector2(0, y), Vector2(1280, y - 4), Color("#392f42"), 1.5, true)
	c.draw_arc(Vector2(640, 606), 165, PI, TAU, 64, Color(0.63, 0.44, 0.49, 0.25 + sin(time) * 0.04), 2, true)
