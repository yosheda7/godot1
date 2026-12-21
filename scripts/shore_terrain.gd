extends Node2D
## Static render layer. Collision is constructed separately by the world.

var art: RefCounted


func configure(shore_art: RefCounted, gaps: Array) -> void:
	art = shore_art
	var water_material := ShaderMaterial.new()
	water_material.shader = preload("res://shaders/shore_water.gdshader")
	for gap in gaps:
		var r: Rect2 = gap
		var water := Polygon2D.new()
		water.position = r.position
		water.polygon = PackedVector2Array([Vector2.ZERO, Vector2(r.size.x, 0), r.size, Vector2(0, r.size.y)])
		water.material = water_material
		add_child(water)
	queue_redraw()


func _draw() -> void:
	if art != null:
		art.draw_terrain(self, -1.0)
