extends SceneTree

var failures := 0
var world


func _initialize() -> void:
    run_tests.call_deferred()


func check(label: String, condition: bool) -> void:
    print("PASS " if condition else "FAIL ", label)
    if not condition:
        failures += 1


func frames(count: int) -> void:
    for index in range(count):
        await physics_frame


func run_tests() -> void:
    var path := "user://vertical_slice_test_%s.json" % Time.get_ticks_usec()
    var scene := load("res://main.tscn") as PackedScene
    check("main scene loads", scene != null)
    if scene == null:
        quit(1)
        return
    world = scene.instantiate()
    world.save_path = path
    root.add_child(world)
    await frames(3)
    var player = world.player
    check("world and entities start", is_instance_valid(player) and is_instance_valid(world.tidekeeper))
    check("shore enemies exist", world.shore_enemies.size() == 3)
    player.energy = 80
    player.try_dash()
    player.try_heavy()
    player.try_echo()
    check("locked skills cannot run", player.dash_timer == 0.0 and player.attack == 0 and player.energy == 80)
    world.collect_memory(2)
    world.collect_memory(1)
    check("memories require order", world.get_collected_memory_count() == 0)
    world.collect_memory(0)
    player.try_dash()
    check("first memory enables dash only", player.dash_timer > 0.0 and player.legacy_flow_unlocked and not player.legacy_break_unlocked and not player.legacy_echo_unlocked)
    player.dash_timer = 0.0
    player.try_heavy()
    check("heavy remains locked", player.attack == 0)
    world.collect_memory(1)
    player.try_heavy()
    check("second memory enables heavy", player.attack == 4)
    player.cancel_attack()
    world.relocate(Vector2(1850, world.GROUND_Y))
    player.facing = 1.0
    await frames(2)
    player.start_attack(4)
    await frames(30)
    check("Bellbreaker opens barrier", world.bell_broken)
    player.cancel_attack()
    player.energy = 80
    player.try_echo()
    check("echo remains locked", player.energy == 80 and player.attack == 0)
    world.collect_memory(2)
    player.energy = 80
    player.try_echo()
    check("third memory enables echo and spends energy", player.energy == 30)
    player.relocate(Vector2(world.SEAL_X - 100, world.GROUND_Y))
    player.energy = 80
    player.try_echo()
    check("echo reveals passage", world.secret_revealed)
    await frames(60)
    check("shore restores energy", player.energy > 30)
    check("progress saves", world.save_progress())
    world.queue_free()
    await frames(2)
    world = scene.instantiate()
    world.save_path = path
    root.add_child(world)
    await frames(3)
    check("progress reloads", world.get_collected_memory_count() == 3 and world.secret_revealed and world.bell_broken)
    world.start_arena()
    check("arena starts with introduction", world.room == world.Room.ARENA and world.intro_timer > 0.0)
    await frames(150)
    check("intro ends", world.intro_timer == 0.0 and world.player.controls_enabled)
    world.tidekeeper.take_damage(91)
    check("keeper changes phase", world.tidekeeper.phase_two)
    world.leave_arena()
    check("return restores shore", world.room == world.Room.SHORE)
    world.queue_free()
    await frames(2)
    var legacy := FileAccess.open(path, FileAccess.WRITE)
    if legacy != null:
        legacy.store_string('{"version":1,"memories":[true,true,false]}')
        legacy.close()
        world = scene.instantiate()
        world.save_path = path
        root.add_child(world)
        await frames(2)
        check("version 1 save migrates", world.get_collected_memory_count() == 2 and not world.secret_revealed)
        world.queue_free()
        await frames(2)
    else:
        check("legacy test file opens", false)
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    print("FAILURES=", failures)
    quit(1 if failures > 0 else 0)
