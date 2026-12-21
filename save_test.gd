extends SceneTree

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(label: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func run() -> void:
	var id := str(Time.get_ticks_usec())
	var save_path := "user://save_test_" + id + ".json"
	var settings_path := "user://save_test_" + id + ".cfg"
	var w = load("res://main.tscn").instantiate()
	w.save_path = save_path
	w.settings_path = settings_path
	root.add_child(w)
	await physics_frame
	w.memories[0] = true
	check("first save", w.save_progress())
	w.memories[1] = true
	check("second save", w.save_progress())
	var corrupt := FileAccess.open(save_path, FileAccess.WRITE)
	if corrupt != null:
		corrupt.store_string("{broken")
		corrupt.close()
	w.memories.fill(false)
	check("backup recovery", w.load_progress() and w.memories[0] and not w.memories[1])
	check("save after recovery", w.save_progress())
	w.memories.fill(false)
	check("reload after recovery", w.load_progress() and w.memories[0])
	w.memories[1] = true
	check("rotate an existing backup", w.save_progress())
	var invalid := FileAccess.open(save_path, FileAccess.WRITE)
	if invalid != null:
		invalid.store_string('{"version":2,"memories":"invalid"}')
		invalid.close()
	w.memories.fill(false)
	check("recover from invalid schema", w.load_progress() and w.memories[0] and not w.memories[1])
	check("preserve backup after invalid schema", w.save_progress())
	var before: float = w.shake_scale
	var event := InputEventKey.new()
	event.keycode = KEY_F6
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await physics_frame
	check("F6 changes shake", w.shake_scale != before)
	check("shake setting persisted", is_equal_approx(w.SaveStore.load_shake(settings_path), w.shake_scale))
	w.queue_free()
	await process_frame
	for path in [save_path, save_path + ".bak", save_path + ".tmp", settings_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("SAVE_FAILURES=", failures)
	quit(1 if failures else 0)
