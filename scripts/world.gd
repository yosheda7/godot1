extends Node2D

# ============================================================
# THE HOLLOW TIDE
# WORLD & ENCOUNTER COORDINATOR
# GODOT 4.4
# ============================================================

const SAVE_PATH := "user://hollow_tide_progress_v1.json"

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const TIDEKEEPER_SCENE: PackedScene = preload("res://scenes/tidekeeper.tscn")

const PlayerScript = preload("res://scripts/player.gd")
const TidekeeperScript = preload("res://scripts/tidekeeper.gd")
const InheritanceCodex = preload("res://scripts/inheritance_codex.gd")

const SCREEN_WIDTH := 1280.0
const SCREEN_HEIGHT := 720.0

const GROUND_Y := 610.0

const REQUIRED_MEMORIES := 3

const SHORE_SPAWN := Vector2(110, 610)
const ARENA_SPAWN := Vector2(250, 610)
const ENEMY_SPAWN := Vector2(960, 610)

const GATE_POSITION := Vector2(1150, 610)

const MEMORY_POSITIONS := [
    Vector2(255, 565),
    Vector2(555, 435),
    Vector2(910, 335)
]

const SHORE_PLATFORMS := [
    Rect2(0, 610, 670, 110),
    Rect2(780, 610, 500, 110),
    Rect2(420, 480, 260, 22),
    Rect2(800, 380, 220, 22)
]

enum Room {
    SHORE,
    ARENA
}

enum GameState {
    PLAYING,
    DEAD,
    VICTORY,
    PAUSED
}

@onready var game_camera: Camera2D = (
    get_node_or_null("Camera2D") as Camera2D
)

var player: PlayerScript
var tidekeeper: TidekeeperScript

var shore_body: StaticBody2D
var arena_body: StaticBody2D
var overlay: Node2D

var room: int = Room.SHORE
var game_state: int = GameState.PLAYING

var memories: Array[bool] = [
    false,
    false,
    false
]

var perfect_parry_count := 0

var hitstop_timer := 0.0
var camera_shake := 0.0
var perfect_flash := 0.0

var message := ""
var message_timer := 0.0

var panel_title := ""
var panel_message := ""
var hud_prompt := ""

var elapsed_time := 0.0

var fx_particles: Array[Dictionary] = []

var safe_position: Vector2 = SHORE_SPAWN


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:
    randomize()

    build_level_colliders()
    ensure_entities()
    create_overlay()

    if is_instance_valid(game_camera):
        game_camera.enabled = true
        game_camera.make_current()

    load_progress()
    apply_inheritance_unlocks()

    update_room_colliders()
    tidekeeper.deactivate()
    relocate(SHORE_SPAWN)

    update_hud()

    notify_player(
        "Find the three lost memories.",
        3.0
    )

    redraw_world()


func build_level_colliders() -> void:
    shore_body = StaticBody2D.new()
    shore_body.name = "ShorePlatforms"
    shore_body.collision_layer = 1
    shore_body.collision_mask = 0
    add_child(shore_body)

    for platform in SHORE_PLATFORMS:
        var rect: Rect2 = platform
        var collider := CollisionShape2D.new()
        var shape := RectangleShape2D.new()
        shape.size = rect.size
        collider.shape = shape
        collider.position = rect.get_center()
        collider.one_way_collision = true
        collider.one_way_collision_margin = 8.0
        shore_body.add_child(collider)

    arena_body = StaticBody2D.new()
    arena_body.name = "ArenaFloor"
    arena_body.collision_layer = 0
    arena_body.collision_mask = 0
    add_child(arena_body)

    var arena_collider := CollisionShape2D.new()
    var arena_shape := RectangleShape2D.new()
    arena_shape.size = Vector2(SCREEN_WIDTH, 110.0)
    arena_collider.shape = arena_shape
    arena_collider.position = Vector2(SCREEN_WIDTH * 0.5, GROUND_Y + 55.0)
    arena_collider.one_way_collision = true
    arena_collider.one_way_collision_margin = 8.0
    arena_body.add_child(arena_collider)


func update_room_colliders() -> void:
    if is_instance_valid(shore_body):
        shore_body.collision_layer = 1 if room == Room.SHORE else 0

    if is_instance_valid(arena_body):
        arena_body.collision_layer = 1 if room == Room.ARENA else 0


func ensure_entities() -> void:
    player = get_node_or_null("Player") as PlayerScript
    if not is_instance_valid(player):
        player = PLAYER_SCENE.instantiate() as PlayerScript
        player.name = "Player"
        add_child(player)

    player.external_tick = true
    player.controls_enabled = true

    if not player.slammed.is_connected(_on_player_slammed):
        player.slammed.connect(_on_player_slammed)
    if not player.jumped.is_connected(_on_player_jumped):
        player.jumped.connect(_on_player_jumped)
    if not player.dashed.is_connected(_on_player_dashed):
        player.dashed.connect(_on_player_dashed)
    if not player.fell_out_of_bounds.is_connected(recover_from_fall):
        player.fell_out_of_bounds.connect(recover_from_fall)

    tidekeeper = get_node_or_null("Tidekeeper") as TidekeeperScript
    if not is_instance_valid(tidekeeper):
        tidekeeper = TIDEKEEPER_SCENE.instantiate() as TidekeeperScript
        tidekeeper.name = "Tidekeeper"
        add_child(tidekeeper)

    if not tidekeeper.attack_landed.is_connected(_on_tidekeeper_attack_landed):
        tidekeeper.attack_landed.connect(_on_tidekeeper_attack_landed)
    if not tidekeeper.defeated.is_connected(_on_tidekeeper_defeated):
        tidekeeper.defeated.connect(_on_tidekeeper_defeated)


func create_overlay() -> void:
    overlay = Node2D.new()
    overlay.name = "Overlay"
    overlay.z_index = 50
    add_child(overlay)
    overlay.draw.connect(_draw_overlay)


func redraw_world() -> void:
    queue_redraw()
    if is_instance_valid(overlay):
        overlay.queue_redraw()


# ============================================================
# INPUT
# ============================================================

func _input(event: InputEvent) -> void:
    if not (event is InputEventKey):
        return

    var key_event := event as InputEventKey

    if not key_event.pressed or key_event.echo:
        return

    var key := key_event.physical_keycode

    if key == KEY_NONE:
        key = key_event.keycode

    if key == KEY_ESCAPE:
        toggle_pause()
        return

    if game_state == GameState.PAUSED:
        return

    if game_state == GameState.DEAD:
        if key == KEY_R:
            respawn()
        elif key == KEY_Q:
            leave_arena()
        return

    if game_state == GameState.VICTORY:
        if key == KEY_R:
            start_arena()
        elif key == KEY_Q:
            leave_arena()
        return

    match key:
        KEY_E:
            interact_nearby()

        KEY_Q:
            if room == Room.ARENA:
                leave_arena()


func toggle_pause() -> void:
    if game_state == GameState.PLAYING:
        game_state = GameState.PAUSED
        show_panel(
            "PAUSED",
            "ESC  Resume"
        )

    elif game_state == GameState.PAUSED:
        game_state = GameState.PLAYING

    if is_instance_valid(player):
        player.controls_enabled = (game_state == GameState.PLAYING)
        player.clear_input_requests()

    redraw_world()


# ============================================================
# MAIN GAME LOOP
# ============================================================

func _physics_process(delta: float) -> void:
    if game_state == GameState.PAUSED:
        return

    elapsed_time += delta

    update_visual_effects(delta)

    if game_state != GameState.PLAYING:
        redraw_world()
        return

    if hitstop_timer > 0.0:
        hitstop_timer = maxf(0.0, hitstop_timer - delta)
        redraw_world()
        return

    message_timer = maxf(0.0, message_timer - delta)

    player.tick(delta)

    if player.is_attack_active():
        resolve_player_attack()

    if room == Room.ARENA and game_state == GameState.PLAYING:
        tidekeeper.tick(delta, player.global_position)

    update_hud()
    redraw_world()


# ============================================================
# CAMERA AND RELOCATION
# ============================================================

func relocate(destination: Vector2) -> void:
    if not destination.is_finite():
        push_warning("Invalid relocation destination.")
        return

    if is_instance_valid(player):
        player.relocate(destination)

    synchronize_camera()


func synchronize_camera() -> void:
    if not is_instance_valid(game_camera):
        game_camera = get_node_or_null("Camera2D") as Camera2D

    if not is_instance_valid(game_camera):
        return

    if not game_camera.is_inside_tree():
        return

    if game_camera.is_queued_for_deletion():
        return

    game_camera.position = Vector2(
        SCREEN_WIDTH * 0.5,
        SCREEN_HEIGHT * 0.5
    )

    game_camera.offset = Vector2.ZERO
    game_camera.enabled = true
    game_camera.make_current()
    game_camera.reset_smoothing()
    game_camera.force_update_scroll()


func recover_from_fall() -> void:
    relocate(safe_position)

    if is_instance_valid(player):
        player.invulnerability = 0.65

    notify_player(
        "The tide returns you.",
        1.5
    )


# ============================================================
# EXPLORATION MEMORIES
# ============================================================

func apply_inheritance_unlocks() -> void:
    if not is_instance_valid(player):
        return

    player.set_inheritance_unlocks(
        memories.size() > 0 and memories[0],
        memories.size() > 1 and memories[1],
        memories.size() > 2 and memories[2]
    )


func get_collected_memory_count() -> int:
    var count := 0

    for collected in memories:
        if collected:
            count += 1

    return count


func can_enter_arena() -> bool:
    if memories.size() != REQUIRED_MEMORIES:
        return false

    return get_collected_memory_count() == REQUIRED_MEMORIES


func collect_memory(index: int) -> void:
    if index < 0 or index >= memories.size():
        return

    if memories[index]:
        return

    memories[index] = true
    apply_inheritance_unlocks()

    var memory_position: Vector2 = MEMORY_POSITIONS[index]

    spawn_particles(
        memory_position,
        Color("#ffdf8a"),
        26
    )

    save_progress()

    var legacy: Dictionary = InheritanceCodex.get_legacy(index)
    if can_enter_arena():
        notify_player(
            "All three legacies restored. The gate opens.",
            3.0
        )
        camera_shake = 4.0
    else:
        notify_player(
            str(legacy.get("discovery_message", "A lost memory returns.")),
            3.0
        )

    update_hud()
    redraw_world()


func near_gate() -> bool:
    if not is_instance_valid(player):
        return false

    return (
        room == Room.SHORE
        and player.global_position.distance_to(GATE_POSITION) < 95.0
    )


func nearby_memory_index() -> int:
    if room != Room.SHORE or not is_instance_valid(player):
        return -1

    var player_center := player.global_position + Vector2(0, -30)

    for index in range(memories.size()):
        if memories[index]:
            continue

        var memory_position: Vector2 = MEMORY_POSITIONS[index]

        if player_center.distance_to(memory_position) < 72.0:
            return index

    return -1


func interact_nearby() -> void:
    if game_state != GameState.PLAYING:
        return

    if room != Room.SHORE:
        return

    var index := nearby_memory_index()

    if index >= 0:
        collect_memory(index)
        return

    if near_gate():
        if not can_enter_arena():
            notify_player(
                "Gate locked. Find all three memories.",
                2.0
            )
            return

        start_arena()


# ============================================================
# ARENA MANAGEMENT
# ============================================================

func start_arena() -> void:
    # Internal security condition.
    # No alternate call may bypass the memory requirement.

    if not can_enter_arena():
        notify_player(
            "Three memories are required.",
            2.0
        )
        return

    room = Room.ARENA
    game_state = GameState.PLAYING
    update_room_colliders()

    player.reset_combat_state()
    player.controls_enabled = true

    safe_position = ARENA_SPAWN
    relocate(ARENA_SPAWN)

    tidekeeper.reset_for_encounter(ENEMY_SPAWN)

    hitstop_timer = 0.0
    camera_shake = 0.0
    perfect_flash = 0.0
    perfect_parry_count = 0

    fx_particles.clear()

    notify_player(
        "THE TIDEKEEPER",
        2.0
    )

    update_hud()
    redraw_world()


func leave_arena() -> void:
    room = Room.SHORE
    game_state = GameState.PLAYING
    update_room_colliders()

    player.reset_combat_state()
    player.controls_enabled = true

    tidekeeper.deactivate()

    safe_position = Vector2(1050, GROUND_Y)
    relocate(safe_position)

    hitstop_timer = 0.0
    camera_shake = 0.0
    perfect_flash = 0.0

    fx_particles.clear()

    save_progress()

    notify_player(
        "The Forgotten Shore",
        2.0
    )

    update_hud()
    redraw_world()


func respawn() -> void:
    if room == Room.ARENA:
        if can_enter_arena():
            start_arena()
        else:
            leave_arena()
        return

    game_state = GameState.PLAYING

    player.reset_combat_state()
    player.controls_enabled = true
    relocate(safe_position)

    update_hud()
    redraw_world()


# ============================================================
# COMBAT COORDINATION
# ============================================================

func resolve_player_attack() -> void:
    if room != Room.ARENA:
        return

    if not is_instance_valid(tidekeeper) or tidekeeper.is_dead():
        return

    if not player.try_register_hit(tidekeeper, tidekeeper.get_hurtbox()):
        return

    var kind: int = player.attack
    var damage: int = player.get_attack_damage(tidekeeper.is_staggered())
    var color := Color("#ff916e")
    var amount := 10
    hitstop_timer = 0.04
    camera_shake = maxf(camera_shake, 3.0)

    match kind:
        PlayerScript.Attack.QUICK_3:
            amount = 18
            hitstop_timer = 0.07
            camera_shake = maxf(camera_shake, 5.0)
        PlayerScript.Attack.HEAVY:
            color = Color("#ffb45e")
            amount = 32
            hitstop_timer = 0.11
            camera_shake = maxf(camera_shake, 9.0)
            tidekeeper.apply_heavy_hit()
        PlayerScript.Attack.AIR:
            color = Color("#79b8ff")
        PlayerScript.Attack.DOWN:
            color = Color("#d7b4ff")
            amount = 20
            player.pogo()
        PlayerScript.Attack.COUNTER:
            color = Color("#ffdd79")
            amount = 28
            hitstop_timer = 0.10
            camera_shake = maxf(camera_shake, 7.0)
        PlayerScript.Attack.ECHO:
            color = Color("#77ffed")
            amount = 30
            tidekeeper.apply_echo_hit(player.facing)

    spawn_particles(tidekeeper.global_position + Vector2(0, -45), color, amount)
    tidekeeper.take_damage(damage)


func _on_player_slammed(origin: Vector2) -> void:
    spawn_particles(origin, Color("#d7b4ff"), 16)
    camera_shake = maxf(camera_shake, 5.0)


func _on_player_jumped(origin: Vector2) -> void:
    spawn_particles(origin, Color("#82b9bc"), 5)


func _on_player_dashed(origin: Vector2) -> void:
    spawn_particles(origin, Color("#6be8e1"), 10)


func _on_tidekeeper_attack_landed(
    damage: int,
    _heavy: bool,
    pattern: int
) -> void:
    if game_state != GameState.PLAYING:
        return

    if player.is_invulnerable():
        return

    if player.is_parrying():
        if player.is_perfect_parry():
            perform_perfect_parry(pattern)
        else:
            perform_normal_parry()
        return

    player.take_damage(
        damage,
        tidekeeper.global_position,
        tidekeeper.facing
    )

    camera_shake = 7.0
    hitstop_timer = 0.065

    spawn_particles(
        player.global_position + Vector2(0, -30),
        Color("#ff5c62"),
        18
    )

    notify_player(
        "-%d HP" % damage,
        0.65
    )

    if player.dead:
        player_death()


func perform_normal_parry() -> void:
    player.consume_normal_parry()
    tidekeeper.apply_normal_parry()

    hitstop_timer = 0.055
    camera_shake = 3.0

    spawn_particles(
        player.global_position + Vector2(0, -35),
        Color("#97ccdc"),
        14
    )

    notify_player(
        "PARRY",
        0.6
    )


func perform_perfect_parry(pattern: int) -> void:
    player.consume_perfect_parry()
    tidekeeper.apply_perfect_parry(pattern)

    perfect_parry_count += 1

    hitstop_timer = 0.13
    camera_shake = 10.0
    perfect_flash = 0.20

    spawn_particles(
        player.global_position + Vector2(0, -35),
        Color("#ffd978"),
        34
    )

    spawn_particles(
        tidekeeper.global_position + Vector2(0, -40),
        Color("#76fff1"),
        22
    )

    notify_player(
        "PERFECT PARRY",
        1.0
    )


func _on_tidekeeper_defeated() -> void:
    defeat_enemy()


# ============================================================
# GAMEPLAY RESULTS
# ============================================================

func player_death() -> void:
    game_state = GameState.DEAD
    player.controls_enabled = false
    player.set_dead_state()
    hitstop_timer = 0.0

    show_panel(
        "YOU FELL",
        "R  Retry     |     Q  Leave"
    )


func defeat_enemy() -> void:
    game_state = GameState.VICTORY
    player.controls_enabled = false
    player.clear_input_requests()

    hitstop_timer = 0.0
    camera_shake = 8.0

    spawn_particles(
        tidekeeper.global_position + Vector2(0, -45),
        Color("#ffdf86"),
        45
    )

    show_panel(
        "VICTORY",
        "R  Rematch     |     Q  Leave"
    )

    save_progress()


func show_panel(
    title: String,
    description: String
) -> void:
    panel_title = title
    panel_message = description
    redraw_world()


func notify_player(
    text: String,
    duration: float = 2.0
) -> void:
    message = text
    message_timer = duration


# ============================================================
# SAVE SYSTEM
# ============================================================

func save_progress() -> bool:
    var file := FileAccess.open(
        SAVE_PATH,
        FileAccess.WRITE
    )

    if file == null:
        push_warning("Unable to open progress save file.")
        return false

    var data := {
        "version": 1,
        "memories": memories
    }

    file.store_string(JSON.stringify(data))
    file.flush()

    var success := file.get_error() == OK
    file.close()

    if not success:
        push_warning("Progress could not be saved.")

    return success


func validate_saved_memories(saved: Variant) -> bool:
    if typeof(saved) != TYPE_ARRAY:
        return false

    if saved.size() != REQUIRED_MEMORIES:
        return false

    for value in saved:
        if typeof(value) != TYPE_BOOL:
            return false

    return true


func load_progress() -> bool:
    if not FileAccess.file_exists(SAVE_PATH):
        return false

    var file := FileAccess.open(
        SAVE_PATH,
        FileAccess.READ
    )

    if file == null:
        push_warning("Unable to open save file.")
        return false

    if file.get_length() > 65536:
        file.close()
        push_warning("Unexpected save file size.")
        return false

    var content := file.get_as_text()
    file.close()

    if content.strip_edges().is_empty():
        return false

    var json := JSON.new()
    var parse_result := json.parse(content)

    if parse_result != OK:
        push_warning("Invalid save JSON.")
        return false

    var data: Variant = json.data

    if typeof(data) != TYPE_DICTIONARY:
        return false

    if not data.has("version"):
        return false

    var version: Variant = data["version"]

    if typeof(version) != TYPE_INT:
        if typeof(version) != TYPE_FLOAT:
            return false

    if version != 1:
        return false

    if not data.has("memories"):
        return false

    var saved: Variant = data["memories"]

    if not validate_saved_memories(saved):
        push_warning("Invalid memory save data.")
        return false

    for index in range(REQUIRED_MEMORIES):
        memories[index] = saved[index]

    return true


# ============================================================
# HUD LOGIC
# ============================================================

func update_hud() -> void:
    hud_prompt = ""

    if game_state != GameState.PLAYING:
        return

    if room == Room.SHORE:
        var index := nearby_memory_index()

        if index >= 0:
            hud_prompt = "E   Restore memory"
            return

        if near_gate():
            if can_enter_arena():
                hud_prompt = "E   Enter arena"
            else:
                hud_prompt = (
                    "Gate locked   |   Memories %d / %d"
                    % [
                        get_collected_memory_count(),
                        REQUIRED_MEMORIES
                    ]
                )
            return

    if room == Room.ARENA:
        hud_prompt = "J  Attack     K  Heavy / Down     I  Parry     L  Echo     Q  Leave"


# ============================================================
# VISUAL EFFECTS
# ============================================================

func spawn_particles(
    origin: Vector2,
    particle_color: Color,
    amount: int
) -> void:
    for index in range(amount):
        if fx_particles.size() >= 180:
            break

        var particle := {
            "position": origin,
            "velocity": Vector2(
                randf_range(-210.0, 210.0),
                randf_range(-260.0, 30.0)
            ),
            "life": randf_range(0.22, 0.65),
            "color": particle_color,
            "size": randf_range(2.0, 5.0)
        }

        fx_particles.append(particle)


func update_visual_effects(delta: float) -> void:
    camera_shake = move_toward(
        camera_shake,
        0.0,
        45.0 * delta
    )

    perfect_flash = maxf(
        0.0,
        perfect_flash - delta
    )

    if is_instance_valid(game_camera):
        if camera_shake > 0.0:
            game_camera.offset = Vector2(
                randf_range(-camera_shake, camera_shake),
                randf_range(-camera_shake, camera_shake)
            )
        else:
            game_camera.offset = Vector2.ZERO

    for index in range(fx_particles.size() - 1, -1, -1):
        var particle: Dictionary = fx_particles[index]
        var particle_position: Vector2 = particle["position"]
        var velocity: Vector2 = particle["velocity"]

        velocity.y += 440.0 * delta
        particle_position += velocity * delta

        particle["position"] = particle_position
        particle["velocity"] = velocity
        particle["life"] -= delta

        if particle["life"] <= 0.0:
            fx_particles.remove_at(index)


# ============================================================
# PROCEDURAL ENVIRONMENT & OVERLAY ART
# ============================================================

func _draw() -> void:
    draw_environment()

    if room == Room.SHORE:
        draw_shore()
    else:
        draw_arena()


func _draw_overlay() -> void:
    draw_particles_effect(overlay)

    if perfect_flash > 0.0:
        overlay.draw_rect(
            Rect2(-20, -20, 1320, 760),
            Color(0.5, 1.0, 0.9, perfect_flash * 0.9)
        )

    draw_game_hud(overlay)

    if game_state != GameState.PLAYING:
        draw_result_panel(overlay)


func draw_environment() -> void:
    var background := Color("#0c1e2a")

    if room == Room.ARENA:
        background = Color("#180f24")

    draw_rect(
        Rect2(-30, -30, 1340, 780),
        background
    )

    for index in range(24):
        var y := float(index) * 30.0
        var alpha := float(index) / 110.0

        draw_rect(
            Rect2(0, y, 1280, 31),
            Color(0.04, 0.36, 0.40, alpha)
        )

    var moon_color := Color("#a2dfdb")

    if room == Room.ARENA:
        moon_color = Color("#ce8caf")

    draw_circle(
        Vector2(960, 160),
        105.0,
        Color(moon_color.r, moon_color.g, moon_color.b, 0.06)
    )

    draw_circle(
        Vector2(960, 160),
        72.0,
        moon_color
    )

    for index in range(38):
        var star_position := Vector2(
            float((index * 137) % 1280),
            float((index * 71) % 330)
        )

        var shimmer := 0.4 + sin(elapsed_time * 1.6 + float(index)) * 0.25

        draw_circle(
            star_position,
            1.5,
            Color(0.62, 0.91, 0.95, shimmer)
        )

    for index in range(10):
        var x := float(index) * 150.0 - 60.0
        var height := 150.0 + float((index * 57) % 130)

        draw_rect(
            Rect2(x, 610.0 - height, 65.0, height),
            Color("#122c38")
        )

    for index in range(7):
        var water_y := 530.0 + float(index) * 17.0
        var offset := sin(elapsed_time * 0.7 + float(index)) * 25.0

        draw_line(
            Vector2(0, water_y),
            Vector2(1280, water_y + offset),
            Color(0.19, 0.55, 0.63, 0.16),
            3.0
        )


# ============================================================
# THE FORGOTTEN SHORE
# ============================================================

func draw_shore() -> void:
    for platform in SHORE_PLATFORMS:
        var surface: Rect2 = platform

        draw_rect(surface, Color("#11242b"))

        draw_rect(
            Rect2(surface.position, Vector2(surface.size.x, 6)),
            Color("#568685")
        )

        draw_line(
            surface.position + Vector2(0, 8),
            Vector2(surface.end.x, surface.position.y + 8),
            Color("#203e45"),
            3.0
        )

    draw_gate()

    for index in range(memories.size()):
        if memories[index]:
            continue

        var memory_position: Vector2 = MEMORY_POSITIONS[index]
        memory_position.y += sin(elapsed_time * 2.5 + float(index)) * 7.0
        draw_memory_crystal(memory_position)


func draw_memory_crystal(crystal_position: Vector2) -> void:
    draw_circle(
        crystal_position,
        35.0,
        Color(1.0, 0.83, 0.45, 0.08)
    )

    draw_circle(
        crystal_position,
        23.0,
        Color(1.0, 0.86, 0.5, 0.15)
    )

    var points := PackedVector2Array([
        crystal_position + Vector2(0, -17),
        crystal_position + Vector2(11, 0),
        crystal_position + Vector2(0, 17),
        crystal_position + Vector2(-11, 0)
    ])

    draw_colored_polygon(points, Color("#ffdc83"))

    draw_line(
        crystal_position + Vector2(0, -14),
        crystal_position + Vector2(0, 13),
        Color("#fff4cc"),
        3.0
    )


func draw_gate() -> void:
    var gate_color := Color("#78495a")

    if can_enter_arena():
        gate_color = Color("#65f0cf")

    var gate_rect := Rect2(1090, 390, 120, 220)

    draw_rect(gate_rect, Color("#09161d"))
    draw_rect(gate_rect, gate_color, false, 6.0)

    draw_arc(
        Vector2(1150, 390),
        60.0,
        PI,
        TAU,
        40,
        gate_color,
        6.0
    )

    for index in range(3):
        var crystal_color := Color("#39454d")
        if memories[index]:
            crystal_color = Color("#ffdb79")

        draw_circle(
            Vector2(1118 + index * 32, 420),
            8.0,
            crystal_color
        )

    if can_enter_arena():
        for index in range(9):
            var x := 1100.0 + float(index) * 12.0
            draw_line(
                Vector2(x, 448),
                Vector2(x, 605),
                Color(0.3, 1.0, 0.82, 0.19),
                3.0
            )
    else:
        draw_line(
            Vector2(1105, 460),
            Vector2(1195, 580),
            gate_color,
            5.0
        )

        draw_line(
            Vector2(1195, 460),
            Vector2(1105, 580),
            gate_color,
            5.0
        )


# ============================================================
# THE DROWNED HALL
# ============================================================

func draw_arena() -> void:
    draw_rect(
        Rect2(0, GROUND_Y, SCREEN_WIDTH, 110),
        Color("#191725")
    )

    draw_line(
        Vector2(0, GROUND_Y),
        Vector2(SCREEN_WIDTH, GROUND_Y),
        Color("#a66782"),
        5.0
    )

    for index in range(7):
        var pillar_x := 40.0 + float(index) * 200.0

        draw_rect(
            Rect2(pillar_x, 210, 38, 400),
            Color("#262135")
        )

        draw_rect(
            Rect2(pillar_x - 10, 195, 58, 18),
            Color("#42334a")
        )

    draw_arc(
        Vector2(640, 560),
        190.0,
        PI,
        TAU,
        60,
        Color(0.63, 0.36, 0.55, 0.25),
        4.0
    )


# ============================================================
# USER INTERFACE
# ============================================================

func draw_game_hud(canvas: CanvasItem) -> void:
    var font := ThemeDB.fallback_font
    var current_hp := player.hp if is_instance_valid(player) else 0
    var dash_ratio := player.get_dash_ready_ratio() if is_instance_valid(player) else 1.0

    canvas.draw_string(
        font,
        Vector2(38, 38),
        "THE HOLLOW TIDE",
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        19,
        Color("#e0e6de")
    )

    draw_health_bar(
        canvas,
        Vector2(38, 53),
        Vector2(260, 15),
        float(current_hp) / float(PlayerScript.MAX_HP),
        Color("#62d6ba")
    )

    canvas.draw_string(
        font,
        Vector2(38, 91),
        "HP  %d / %d" % [current_hp, PlayerScript.MAX_HP],
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        15,
        Color("#b7d9da")
    )

    draw_health_bar(
        canvas,
        Vector2(38, 105),
        Vector2(120, 5),
        dash_ratio,
        Color("#86bbff")
    )

    canvas.draw_string(
        font,
        Vector2(38, 131),
        "DASH",
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        12,
        Color("#87aebd")
    )

    draw_health_bar(
        canvas,
        Vector2(38, 141),
        Vector2(160, 8),
        float(player.energy) / float(PlayerScript.MAX_ENERGY),
        Color("#77ffed") if player.energy >= PlayerScript.ECHO_COST else Color("#3f8b86")
    )

    canvas.draw_string(
        font,
        Vector2(38, 167),
        "ECHO  %d / %d%s" % [player.energy, PlayerScript.MAX_ENERGY, "   [L]" if player.energy >= PlayerScript.ECHO_COST else ""],
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        12,
        Color("#9fe6dc")
    )

    var legacy_status := "LEGACIES  %s  %s  %s" % [
        "FLOW" if player.legacy_flow_unlocked else "FLOW -",
        "BREAK" if player.legacy_break_unlocked else "BREAK -",
        "ECHO" if player.legacy_echo_unlocked else "ECHO -"
    ]
    canvas.draw_string(
        font,
        Vector2(38, 190),
        legacy_status,
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        11,
        Color("#b6d5ce")
    )

    if room == Room.SHORE:
        draw_centered_text(
            canvas,
            Vector2(640, 47),
            "THE FORGOTTEN SHORE",
            22,
            Color("#c9e9df")
        )

        canvas.draw_string(
            font,
            Vector2(1040, 45),
            "MEMORIES   %d / %d" % [
                get_collected_memory_count(),
                REQUIRED_MEMORIES
            ],
            HORIZONTAL_ALIGNMENT_LEFT,
            -1,
            19,
            Color("#f5da96")
        )
    else:
        var boss_hp := tidekeeper.hp if is_instance_valid(tidekeeper) else 0

        draw_centered_text(
            canvas,
            Vector2(640, 42),
            "THE TIDEKEEPER",
            22,
            Color("#edbca6")
        )

        draw_health_bar(
            canvas,
            Vector2(420, 58),
            Vector2(440, 13),
            float(boss_hp) / float(TidekeeperScript.MAX_HP),
            Color("#d85d71")
        )

    if hud_prompt != "":
        draw_centered_text(
            canvas,
            Vector2(640, 665),
            hud_prompt,
            19,
            Color("#e2eee8")
        )

    if message_timer > 0.0:
        var message_color := Color("#d6e9e5")
        var message_size := 22

        if message == "PERFECT PARRY":
            message_color = Color("#ffdf83")
            message_size = 34

        draw_centered_text(
            canvas,
            Vector2(640, 165),
            message,
            message_size,
            message_color
        )

    draw_centered_text(
        canvas,
        Vector2(640, 701),
        "A D Move     SPACE Jump     SHIFT Dash     ESC Pause",
        14,
        Color("#8fa8ae")
    )


func draw_health_bar(
    canvas: CanvasItem,
    bar_position: Vector2,
    bar_size: Vector2,
    ratio: float,
    bar_color: Color
) -> void:
    var safe_ratio := clampf(ratio, 0.0, 1.0)

    canvas.draw_rect(
        Rect2(bar_position, bar_size),
        Color("#23313c")
    )

    canvas.draw_rect(
        Rect2(
            bar_position,
            Vector2(bar_size.x * safe_ratio, bar_size.y)
        ),
        bar_color
    )


func draw_centered_text(
    canvas: CanvasItem,
    center: Vector2,
    text: String,
    font_size: int,
    text_color: Color
) -> void:
    var font := ThemeDB.fallback_font
    var text_size := font.get_string_size(
        text,
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        font_size
    )

    canvas.draw_string(
        font,
        center - Vector2(text_size.x * 0.5, 0.0),
        text,
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        font_size,
        text_color
    )


func draw_result_panel(canvas: CanvasItem) -> void:
    canvas.draw_rect(
        Rect2(-20, -20, 1320, 760),
        Color(0.015, 0.025, 0.045, 0.80)
    )

    var panel_rect := Rect2(355, 225, 570, 270)

    canvas.draw_rect(panel_rect, Color("#11232e"))
    canvas.draw_rect(panel_rect, Color("#567d83"), false, 2.0)

    var title_color := Color("#dceae5")

    if game_state == GameState.VICTORY:
        title_color = Color("#ffdd86")

    if game_state == GameState.DEAD:
        title_color = Color("#e47477")

    draw_centered_text(
        canvas,
        Vector2(640, 325),
        panel_title,
        42,
        title_color
    )

    if game_state == GameState.VICTORY:
        draw_centered_text(
            canvas,
            Vector2(640, 375),
            "Perfect Parries: %d" % perfect_parry_count,
            18,
            Color("#9ebebd")
        )

    draw_centered_text(
        canvas,
        Vector2(640, 435),
        panel_message,
        22,
        Color("#e7efe9")
    )


func draw_particles_effect(canvas: CanvasItem) -> void:
    for particle in fx_particles:
        var particle_position: Vector2 = particle["position"]
        var particle_color: Color = particle["color"]
        var life: float = particle["life"]
        var particle_size: float = particle["size"]

        particle_color.a = clampf(life * 3.0, 0.0, 1.0)

        canvas.draw_circle(
            particle_position,
            particle_size,
            particle_color
        )
