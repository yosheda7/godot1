extends Node2D
## Render-only effects. Events capture their origin; no gameplay state is changed.

const ECHO_SHADER := preload("res://shaders/echo_ripple.gdshader")
const DURATIONS := {"dash": 0.34, "impact": 0.52, "echo": 0.7, "parry": 0.34, "memory": 1.15}
var events: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 90317
	z_index = 5


func emit_at(kind: String, world_origin: Vector2, direction: float = 1.0) -> void:
	if not DURATIONS.has(kind):
		return
	if events.size() >= 40:
		remove_event(0)
	var origin := to_local(world_origin)
	var shards: Array[Vector2] = []
	for i in range(18 if kind == "impact" or kind == "parry" else 10):
		var angle := rng.randf_range(-PI, 0.0) if kind == "impact" else rng.randf_range(0.0, TAU)
		shards.append(Vector2.from_angle(angle) * rng.randf_range(35, 145))
	var ripple: Polygon2D = null
	if kind == "echo":
		ripple = Polygon2D.new()
		ripple.polygon = PackedVector2Array([Vector2(-256, -256), Vector2(256, -256), Vector2(256, 256), Vector2(-256, 256)])
		var mat := ShaderMaterial.new()
		mat.shader = ECHO_SHADER
		ripple.material = mat
		ripple.position = origin
		add_child(ripple)
	events.append({"kind": kind, "origin": origin, "direction": direction, "age": 0.0, "shards": shards, "ripple": ripple})
	queue_redraw()


func remove_event(index: int) -> void:
	var ripple: Polygon2D = events[index].ripple
	if is_instance_valid(ripple):
		ripple.queue_free()
	events.remove_at(index)


func _process(delta: float) -> void:
	var had_events := not events.is_empty()
	for i in range(events.size() - 1, -1, -1):
		var e: Dictionary = events[i]
		e.age = float(e.age) + delta
		var t := float(e.age) / float(DURATIONS[e.kind])
		if t >= 1.0:
			remove_event(i)
			continue
		var ripple: Polygon2D = e.ripple
		if is_instance_valid(ripple):
			ripple.scale = Vector2.ONE * maxf(0.02, t * 1.45)
			ripple.modulate.a = 1.0 - t
	if had_events:
		queue_redraw()


func _draw() -> void:
	for e in events:
		var t := clampf(float(e.age) / float(DURATIONS[e.kind]), 0.0, 1.0)
		var origin: Vector2 = e.origin
		var alpha := 1.0 - t
		match e.kind:
			"dash":
				for i in range(4):
					var y := float(i - 2) * 7.0
					var dx := -float(e.direction) * (15.0 + t * 58.0 + i * 9.0)
					draw_line(origin + Vector2(dx, y), origin + Vector2(dx * 0.25, y - 2), Color(0.48, 0.88, 0.78, alpha * 0.7), 2.5 - i * 0.35, true)
			"impact":
				draw_set_transform(origin, 0.0, Vector2(1, 0.25))
				draw_arc(Vector2.ZERO, 10 + t * 115, 0, TAU, 48, Color(0.93, 0.67, 0.37, alpha), 4.0 * alpha + 1, true)
				draw_set_transform(Vector2.ZERO)
			"echo":
				for i in range(3):
					var r := maxf(4, t * 340 - i * 22)
					draw_arc(origin, r, -0.72 if e.direction > 0 else PI - 0.72, 0.72 if e.direction > 0 else PI + 0.72, 42, Color(0.46, 0.91, 0.79, alpha * (1.0 - i * 0.23)), 3.0 - i * 0.6, true)
			"parry":
				draw_arc(origin, 8 + t * 55, 0, TAU, 40, Color(1.0, 0.80, 0.43, alpha), 4 * alpha + 1, true)
				draw_circle(origin, 10 * alpha, Color(1, 0.93, 0.72, alpha), true, -1, true)
			"memory":
				for i in range(3):
					draw_arc(origin, 12 + t * 75 + i * 9, 0.3 + t + i * 2, 2.0 + t + i * 2, 24, Color(0.90, 0.73, 0.40, alpha * 0.8), 2, true)
		if e.kind in ["impact", "parry", "memory"]:
			for v in e.shards:
				var p: Vector2 = origin + v * t + Vector2(0, 35 * t * t)
				var col := Color(0.94, 0.74, 0.42, alpha) if e.kind != "parry" else Color(0.65, 0.96, 0.83, alpha)
				draw_line(p, p - v.normalized() * (4 + alpha * 5), col, 1.7, true)
