extends SceneTree

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(label: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func run() -> void:
	var world = load("res://main.tscn").instantiate()
	world.save_path = "user://art_test_%s.json" % Time.get_ticks_usec()
	root.add_child(world)
	await process_frame
	for i in range(4):
		await physics_frame
	var hero = world.player.get_node_or_null("Visual")
	check("procedural hero attached", hero != null and hero.has_method("_draw"))
	check("terrain cache built", world.shore_art.built and world.shore_art.terrain.size() == world.SHORE_PLATFORMS.size())
	check("three parallax layers", world.shore_art.hills.size() == 3)
	check("water shader nodes", world.terrain_layer.get_child_count() == 3)
	check("terrain has no collision children", world.terrain_layer.get_child(0) is Polygon2D)
	world.player.velocity = Vector2.ZERO
	hero._process(0.1)
	check("idle responds to rest", hero.last_pose == "idle")
	world.player.velocity.x = 120.0
	hero._process(0.1)
	check("walk responds to speed", hero.last_pose == "walk")
	world.player.velocity.x = 310.0
	hero._process(0.2)
	check("run responds to velocity", hero.last_pose == "run")
	world.player.dash_timer = 0.1
	hero._process(0.1)
	check("dash responds to gameplay", hero.last_pose == "dash")
	world.player.dash_timer = 0.0
	world.player.parry_timer = 0.1
	hero._process(0.1)
	check("parry responds to gameplay", hero.last_pose == "parry")
	world.player.parry_timer = 0.0
	world.player.start_attack(4)
	hero._process(0.1)
	check("attack responds to gameplay", hero.last_pose == "attack")
	world.player.cancel_attack()
	world.relocate(Vector2(200, 400))
	await physics_frame
	await physics_frame
	world.player.velocity.y = -200.0
	hero._process(0.1)
	check("rise responds to vertical velocity", hero.last_pose == "rise")
	world.player.velocity.y = 200.0
	hero._process(0.1)
	check("fall responds to vertical velocity", hero.last_pose == "fall")
	world.relocate(Vector2(100, 610))
	for i in range(4):
		await physics_frame
	world.player.start_attack(4)
	for i in range(22):
		await physics_frame
	check("heavy emits ground impact", world.art_effects.events.any(func(e): return e.kind == "impact"))
	world.player.cancel_attack()
	world.art_effects._process(2.0)
	for kind in ["dash", "impact", "echo", "parry", "memory"]:
		world.art_effects.emit_at(kind, Vector2(200, 500))
	check("all effect events created", world.art_effects.events.size() == 5)
	world.art_effects._process(2.0)
	check("effects expire", world.art_effects.events.is_empty())
	world.queue_free()
	await process_frame
	print("ART_FAILURES=", failures)
	quit(1 if failures else 0)
