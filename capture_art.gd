extends SceneTree
## Run with a graphical renderer and -- --out=<absolute directory>.

var output := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
	run.call_deferred()


func shot(name: String) -> void:
	for i in range(5):
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var err := image.save_png(output.path_join(name + ".png"))
	print("CAPTURE ", name, " ", error_string(err))


func run() -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		printerr("A graphical display and --out directory are required.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	var world = load("res://main.tscn").instantiate()
	var save_path := "user://capture_%s.json" % Time.get_ticks_usec()
	world.save_path = save_path
	root.add_child(world)
	await create_timer(3.3).timeout
	world.relocate(Vector2(190, 610))
	await shot("01-forgotten-shore")
	world.memories.assign([true, false, false])
	world.apply_inheritance_unlocks()
	world.relocate(Vector2(1525, 480))
	world.notify_player("", 0.0)
	await create_timer(0.5).timeout
	await shot("02-bellwright-terraces")
	world.memories.assign([true, true, false])
	world.apply_inheritance_unlocks()
	world.relocate(Vector2(2730, 380))
	await create_timer(0.5).timeout
	await shot("03-witness-ridge")
	world.memories.assign([true, true, true])
	world.apply_inheritance_unlocks()
	world.relocate(Vector2(3600, 610))
	await create_timer(0.2).timeout
	world.player.energy = 100
	world.player.try_echo()
	await create_timer(0.16).timeout
	await shot("04-echo-wave")
	world.player.try_parry()
	await shot("05-parry-stance")
	world.start_arena()
	await create_timer(2.4).timeout
	await shot("06-tidekeeper-hall")
	world.queue_free()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	await process_frame
	quit()
