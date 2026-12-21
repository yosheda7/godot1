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
const ShoreSentinel = preload("res://scripts/shore_sentinel.gd")
const InheritanceCodex = preload("res://scripts/inheritance_codex.gd")

const SCREEN_WIDTH := 1280.0
const SCREEN_HEIGHT := 720.0
const SHORE_WIDTH := 4500.0
const BELL_BARRIER_X := 1920.0
const SEAL_X := 3840.0
const CACHE_POSITION := Vector2(4090, 575)

const GROUND_Y := 610.0

const REQUIRED_MEMORIES := 3

const SHORE_SPAWN := Vector2(110, 610)
const ARENA_SPAWN := Vector2(250, 610)
const ENEMY_SPAWN := Vector2(960, 610)

const GATE_POSITION := Vector2(4350, 610)
const MEMORY_POSITIONS := [Vector2(300, 575), Vector2(1570, 435), Vector2(2780, 335)]
const SHORE_PLATFORMS := [
    Rect2(0, 610, 820, 110),
    Rect2(1110, 610, 940, 110),
    Rect2(2340, 610, 860, 110),
    Rect2(3490, 610, 1010, 110),
    Rect2(1370, 510, 180, 22),
    Rect2(1500, 480, 210, 22),
    Rect2(2500, 520, 180, 22),
    Rect2(2610, 450, 180, 22),
    Rect2(2700, 380, 210, 22),
    Rect2(3600, 525, 170, 22),
    Rect2(3980, 520, 220, 22)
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
var bell_shape: CollisionShape2D
var bell_broken := false
var seal_shape: CollisionShape2D
var secret_revealed := false
var story_index := -1
var story_timer := 0.0
var intro_timer := 0.0
var pulse_timer := 0.0
var pulse_origin := Vector2.ZERO
var pulse_direction := 1.0
var shore_energy_accum := 0.0
var save_path: String = SAVE_PATH
var shore_enemies: Array[ShoreSentinel] = []
var shore_enemy_layer: Node2D


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:
    randomize()

    build_level_colliders()
    ensure_entities()
    create_shore_enemies()
    create_overlay()
    player.echo_cast.connect(_on_echo_cast)
    player.skill_notice.connect(_on_skill_notice)
    tidekeeper.phase_shifted.connect(_on_phase_shifted)

    if is_instance_valid(game_camera):
        game_camera.enabled = true
        game_camera.make_current()

    load_progress()
    apply_inheritance_unlocks()
    if bell_broken:
        bell_shape.set_deferred("disabled", true)
    if secret_revealed:
        seal_shape.set_deferred("disabled", true)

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

    bell_shape = CollisionShape2D.new()
    var bell_box := RectangleShape2D.new()
    bell_box.size = Vector2(28, 120)
    bell_shape.shape = bell_box
    bell_shape.position = Vector2(BELL_BARRIER_X, GROUND_Y - 60)
    shore_body.add_child(bell_shape)

    seal_shape = CollisionShape2D.new()
    var seal_box := RectangleShape2D.new()
    seal_box.size = Vector2(22, 220)
    seal_shape.shape = seal_box
    seal_shape.position = Vector2(SEAL_X, GROUND_Y - 110)
    shore_body.add_child(seal_shape)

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
    if is_instance_valid(shore_enemy_layer):
        shore_enemy_layer.visible = room == Room.SHORE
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
    var layer := CanvasLayer.new()
    layer.layer = 10
    add_child(layer)
    overlay = Node2D.new()
    overlay.name = "Overlay"
    layer.add_child(overlay)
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
        player.controls_enabled = (game_state == GameState.PLAYING and intro_timer <= 0.0)
        player.clear_input_requests()

    redraw_world()


# ============================================================
# MAIN GAME LOOP
# ============================================================

func _physics_process(delta: float) -> void:
    if game_state == GameState.PAUSED:
        return
    elapsed_time += delta
    story_timer = maxf(0.0, story_timer - delta)
    pulse_timer = maxf(0.0, pulse_timer - delta)
    update_visual_effects(delta)
    if game_state != GameState.PLAYING:
        redraw_world()
        return
    if intro_timer > 0.0:
        intro_timer = maxf(0.0, intro_timer - delta)
        if intro_timer == 0.0:
            player.controls_enabled = true
            player.clear_input_requests()
        redraw_world()
        return
    if hitstop_timer > 0.0:
        hitstop_timer = maxf(0.0, hitstop_timer - delta)
        redraw_world()
        return
    message_timer = maxf(0.0, message_timer - delta)
    player.tick(delta)
    if room == Room.SHORE:
        check_bell_barrier()
        for enemy in shore_enemies:
            if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
                enemy.tick(delta, player.global_position)
                if player.is_attack_active():
                    resolve_shore_attack(enemy)
        if player.is_on_floor() and player.global_position.y < GROUND_Y + 2.0:
            safe_position = player.global_position
        if player.legacy_echo_unlocked:
            shore_energy_accum += delta * 12.0
            var gain := int(shore_energy_accum)
            if gain > 0:
                player.energy = mini(PlayerScript.MAX_ENERGY, player.energy + gain)
                shore_energy_accum -= float(gain)
    if player.is_attack_active():
        resolve_player_attack()
    if room == Room.ARENA and game_state == GameState.PLAYING:
        tidekeeper.tick(delta, player.global_position)
    update_camera_tracking()
    update_hud()
    redraw_world()


func relocate(destination: Vector2) -> void:
    if not destination.is_finite():
        push_warning("Invalid relocation destination.")
        return

    if is_instance_valid(player):
        player.relocate(destination)

    synchronize_camera()


func synchronize_camera() -> void:
    if not is_instance_valid(game_camera) or not game_camera.is_inside_tree():
        return
    game_camera.enabled = true
    game_camera.make_current()
    update_camera_tracking()
    game_camera.offset = Vector2.ZERO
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
    player.set_inheritance_unlocks(memories[0], memories[1], memories[2])
    player.exploring = room == Room.SHORE
    player.horizontal_limit = SHORE_WIDTH if room == Room.SHORE else SCREEN_WIDTH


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
    if index < 0 or index >= memories.size() or memories[index]:
        return
    for earlier in range(index):
        if not memories[earlier]:
            notify_player("Restore the earlier memory first.", 2.0)
            return
    memories[index] = true
    apply_inheritance_unlocks()
    if index == 2:
        player.energy = maxi(player.energy, PlayerScript.ECHO_COST)
    story_index = index
    story_timer = 4.5
    spawn_particles(MEMORY_POSITIONS[index], Color("#ffdf8a"), 26)
    save_progress()
    var legacy: Dictionary = InheritanceCodex.get_legacy(index)
    notify_player(str(legacy.get("discovery_message", "Memory restored.")), 3.0)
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
    if game_state != GameState.PLAYING or room != Room.SHORE:
        return
    var index := nearby_memory_index()
    if index >= 0:
        collect_memory(index)
        return
    if secret_revealed and player.global_position.distance_to(CACHE_POSITION) < 85.0:
        notify_player("A record of the shoreward bells. Their last keeper stayed behind.", 4.0)
        spawn_particles(CACHE_POSITION, Color("#8de6d0"), 18)
        return
    if near_gate():
        if not can_enter_arena():
            notify_player("Gate locked. Find all three memories.", 2.0)
            return
        start_arena()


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
    apply_inheritance_unlocks()
    intro_timer = 2.2
    game_state = GameState.PLAYING
    update_room_colliders()

    player.reset_combat_state()
    player.controls_enabled = false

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
    intro_timer = 0.0
    apply_inheritance_unlocks()
    game_state = GameState.PLAYING
    update_room_colliders()

    player.reset_combat_state()
    player.controls_enabled = true

    tidekeeper.deactivate()

    safe_position = Vector2(4200, GROUND_Y)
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
        "THE TIDE PASSES",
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
        save_path,
        FileAccess.WRITE
    )

    if file == null:
        push_warning("Unable to open progress save file.")
        return false

    var data := {
        "version": 2,
        "memories": memories,
        "secret_revealed": secret_revealed,
        "bell_broken": bell_broken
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
    if not FileAccess.file_exists(save_path):
        return false

    var file := FileAccess.open(
        save_path,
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

    if version != 1 and version != 2:
        return false

    if not data.has("memories"):
        return false

    var saved: Variant = data["memories"]

    if not validate_saved_memories(saved):
        push_warning("Invalid memory save data.")
        return false

    var saved_secret: Variant = data.get("secret_revealed", false)
    var saved_bell: Variant = data.get("bell_broken", false)
    if typeof(saved_secret) != TYPE_BOOL or typeof(saved_bell) != TYPE_BOOL:
        return false
    for index in range(REQUIRED_MEMORIES):
        memories[index] = saved[index]
    secret_revealed = bool(saved_secret) and memories[2]
    bell_broken = bool(saved_bell) and memories[1]
    apply_inheritance_unlocks()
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
            hud_prompt = "E   Restore memory" if index == 0 or memories[index - 1] else "Find the earlier memory first"
            return

        if secret_revealed and player.global_position.distance_to(CACHE_POSITION) < 85.0:
            hud_prompt = "E   Read the record"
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
    draw_particles_effects_world()


func _draw_overlay() -> void:
    if perfect_flash > 0.0:
        overlay.draw_rect(Rect2(-20, -20, 1320, 760), Color(0.5, 1.0, 0.9, perfect_flash * 0.9))
    draw_game_hud(overlay)
    if story_timer > 0.0 and story_index >= 0:
        draw_legacy_story(overlay)
    if intro_timer > 0.0:
        overlay.draw_rect(Rect2(0, 0, 1280, 66), Color("#080e16"))
        overlay.draw_rect(Rect2(0, 654, 1280, 66), Color("#080e16"))
        draw_centered_text(overlay, Vector2(640, 310), "THE DROWNED HALL", 20, Color("#d7b778"))
        draw_centered_text(overlay, Vector2(640, 365), "THE TIDEKEEPER", 44, Color("#e2ded1"))
        draw_centered_text(overlay, Vector2(640, 400), "The keeper still waits for an order.", 18, Color("#9fc9c6"))
    if game_state != GameState.PLAYING:
        draw_result_panel(overlay)


func draw_environment() -> void:
    if room == Room.SHORE:
        draw_shore_backdrop()
        return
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
        var r: Rect2 = platform
        draw_stone_shelf(r)
    draw_shore_landmarks()
    draw_bell_barrier()
    for index in range(memories.size()):
        if not memories[index]:
            var pos: Vector2 = MEMORY_POSITIONS[index]
            pos.y += sin(elapsed_time * 2.5 + float(index)) * 6.0
            draw_memory_crystal(pos)
    draw_seal()
    draw_set_transform(Vector2(GATE_POSITION.x - 1150.0, 0))
    draw_gate()
    draw_set_transform(Vector2.ZERO)
    if pulse_timer > 0.0:
        var radius := (1.0 - pulse_timer / 0.7) * 360.0 + 15.0
        var angle := 0.0 if pulse_direction > 0.0 else PI
        draw_arc(pulse_origin, radius, angle - 0.75, angle + 0.75, 48, Color(0.39, 0.9, 0.83, pulse_timer / 0.7), 4.0, true)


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
            "The keeper yields its oath.  |  Perfect parries: %d" % perfect_parry_count,
            15,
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

func update_camera_tracking() -> void:
    if not is_instance_valid(game_camera) or not is_instance_valid(player):
        return
    var center_x := SCREEN_WIDTH * 0.5
    if room == Room.SHORE:
        center_x = clampf(player.global_position.x + player.facing * 120.0, SCREEN_WIDTH * 0.5, SHORE_WIDTH - SCREEN_WIDTH * 0.5)
    game_camera.position = Vector2(center_x, SCREEN_HEIGHT * 0.5)


func _on_echo_cast(origin: Vector2, direction: float) -> void:
    if room != Room.SHORE:
        return
    pulse_origin = origin
    pulse_direction = direction
    pulse_timer = 0.7
    if not secret_revealed and absf(origin.x - SEAL_X) < 350.0 and origin.y > 350.0:
        secret_revealed = true
        seal_shape.set_deferred("disabled", true)
        save_progress()
        notify_player("The echo opens a passage in the stone.", 3.5)
        spawn_particles(Vector2(SEAL_X, 500), Color("#8de6d0"), 24)


func _on_skill_notice(text: String) -> void:
    notify_player(text, 2.0)


func _on_phase_shifted() -> void:
    notify_player("The keeper changes its rhythm.", 2.5)
    camera_shake = maxf(camera_shake, 7.0)
    spawn_particles(tidekeeper.global_position + Vector2(0, -65), Color("#f3a776"), 28)


func draw_particles_effects_world() -> void:
    draw_particles_effect(self)


func draw_legacy_story(canvas: CanvasItem) -> void:
    if story_timer <= 0.0 or story_index < 0 or story_index > 2:
        return
    var lines := [
        "The shore remembers a step that crossed the rising water.",
        "The bell broke before its keeper could sound the warning.",
        "A final echo carried the names beneath the tide."
    ]
    var titles := ["TIDE STEP", "BELLBREAKER", "ECHO WAVE"]
    var font := ThemeDB.fallback_font
    canvas.draw_rect(Rect2(250, 544, 780, 104), Color(0.025, 0.07, 0.10, 0.94))
    canvas.draw_rect(Rect2(250, 544, 4, 104), Color("#75ddc9"))
    canvas.draw_string(font, Vector2(274, 572), "MEMORY RESTORED  /  " + titles[story_index], HORIZONTAL_ALIGNMENT_LEFT, 730, 17, Color("#8de6d0"))
    canvas.draw_string(font, Vector2(274, 610), lines[story_index], HORIZONTAL_ALIGNMENT_LEFT, 730, 20, Color("#e1e8df"))


func draw_shore_backdrop() -> void:
    var left := 0.0
    var camera_shift := 0.0
    if is_instance_valid(game_camera):
        camera_shift = game_camera.position.x - SCREEN_WIDTH * 0.5
        left = camera_shift - 80.0
    draw_rect(Rect2(left, 0, 1520, 720), Color("#122d3b"))
    draw_circle(Vector2(left + 930, 130), 62, Color("#9baea6"))
    draw_circle(Vector2(left + 944, 120), 61, Color("#122d3b"))
    for layer in range(3):
        var shade: Color = [Color("#234655"), Color("#1b3948"), Color("#16313e")][layer]
        var baseline := 345.0 + float(layer) * 75.0
        var points := PackedVector2Array()
        points.append(Vector2(left - 100, 720))
        for i in range(20):
            var x := left - 100.0 + float(i) * 88.0
            var height := sin((x - camera_shift * 0.55) * 0.009 + float(layer) * 2.1) * 35.0 + cos((x - camera_shift * 0.55) * 0.017) * 19.0
            points.append(Vector2(x, baseline + height))
        points.append(Vector2(left + 1600, 720))
        draw_colored_polygon(points, shade)
    for i in range(20):
        var x := left + float(i) * 77.0
        var y := 488.0 + sin(x * 0.024) * 12.0
        draw_line(Vector2(x, y), Vector2(x + 32, y), Color(0.24, 0.43, 0.47, 0.45), 2.0)


func draw_stone_shelf(r: Rect2) -> void:
    draw_rect(r, Color("#263b46"))
    draw_rect(Rect2(r.position, Vector2(r.size.x, minf(7.0, r.size.y))), Color("#71847e"))
    for y in range(15, int(r.size.y), 19):
        draw_line(Vector2(r.position.x, r.position.y + y), Vector2(r.end.x, r.position.y + y - 3), Color("#3d5359"), 2.0)
    for x in range(18, int(r.size.x), 71):
        var p := r.position + Vector2(x, 8)
        draw_polyline(PackedVector2Array([p, p + Vector2(7, 12), p + Vector2(3, 26)]), Color("#172d38"), 2.0)
    draw_line(r.position, Vector2(r.end.x, r.position.y), Color("#a3a38b"), 2.0)


func draw_shore_landmarks() -> void:
    draw_wreck(2150.0)
    draw_wreck(3260.0)
    for x in [550.0, 1830.0, 3070.0, 4260.0]:
        var base := Vector2(x, GROUND_Y)
        var stone := Color("#40545b")
        draw_colored_polygon(PackedVector2Array([base + Vector2(-32, 0), base + Vector2(-24, -100), base + Vector2(-10, -145), base + Vector2(14, -138), base + Vector2(31, 0)]), stone)
        draw_line(base + Vector2(-12, -119), base + Vector2(12, -112), Color("#74877c"), 3.0)
        draw_circle(base + Vector2(0, -94), 6, Color("#74b3a4"))
    for x in [1250.0, 2470.0, 3630.0]:
        var base := Vector2(x, 610)
        draw_line(base + Vector2(-42, 0), base + Vector2(-30, -96), Color("#50636a"), 9.0)
        draw_line(base + Vector2(-30, -96), base + Vector2(36, -105), Color("#65736f"), 8.0)
        draw_line(base + Vector2(25, -104), base + Vector2(25, -72), Color("#7e8a7d"), 3.0)
        draw_colored_polygon(PackedVector2Array([base + Vector2(13, -72), base + Vector2(36, -72), base + Vector2(43, -51), base + Vector2(7, -51)]), Color("#9a8163"))


func draw_seal() -> void:
    var center := Vector2(SEAL_X, GROUND_Y - 110)
    if not secret_revealed:
        draw_rect(Rect2(SEAL_X - 11, GROUND_Y - 220, 22, 220), Color("#475d64"))
        for i in range(5):
            draw_arc(center, 20.0 + float(i) * 17.0, -PI * 0.5, PI * 0.5, 24, Color("#7da99f"), 2.0)
    else:
        draw_arc(center, 55, -PI * 0.5, PI * 0.5, 32, Color("#76d7bb"), 3.0)
        var p := CACHE_POSITION
        draw_rect(Rect2(p - Vector2(20, 8), Vector2(40, 22)), Color("#796850"))
        draw_line(p + Vector2(-16, 0), p + Vector2(16, 0), Color("#a9d5b0"), 3.0)

func create_shore_enemies() -> void:
    shore_enemy_layer = Node2D.new()
    shore_enemy_layer.name = "ShoreSentinels"
    add_child(shore_enemy_layer)
    var positions := [Vector2(650, 610), Vector2(1850, 610), Vector2(3040, 610)]
    for index in range(positions.size()):
        var enemy: ShoreSentinel = ShoreSentinel.new()
        enemy.position = positions[index]
        enemy.configure(index % 2)
        enemy.struck.connect(_on_shore_struck.bind(enemy))
        shore_enemy_layer.add_child(enemy)
        shore_enemies.append(enemy)


func resolve_shore_attack(enemy: ShoreSentinel) -> void:
    if enemy.is_dead():
        return
    if not player.try_register_hit(enemy, enemy.get_hurtbox()):
        return
    var damage := player.get_attack_damage(false)
    enemy.receive_hit(damage, player.attack == PlayerScript.Attack.HEAVY, player.attack == PlayerScript.Attack.ECHO)
    if player.attack == PlayerScript.Attack.DOWN:
        player.pogo()
    spawn_particles(enemy.global_position + Vector2(0, -40), Color("#8de6d0"), 12)
    hitstop_timer = 0.035


func _on_shore_struck(damage: int, enemy: ShoreSentinel) -> void:
    if game_state != GameState.PLAYING or room != Room.SHORE or player.is_invulnerable():
        return
    if player.is_parrying():
        if player.is_perfect_parry():
            player.consume_perfect_parry()
            enemy.stun(1.2)
            notify_player("PERFECT PARRY", 0.8)
        else:
            player.consume_normal_parry()
            enemy.stun(0.45)
            notify_player("PARRY", 0.6)
        return
    player.take_damage(damage, enemy.global_position, enemy.facing)
    camera_shake = maxf(camera_shake, 4.0)
    if player.dead:
        player_death()

func check_bell_barrier() -> void:
    if bell_broken or not player.legacy_break_unlocked or player.attack != PlayerScript.Attack.HEAVY or not player.is_attack_active():
        return
    var bounds := Rect2(BELL_BARRIER_X - 14, GROUND_Y - 120, 28, 120)
    if not player.get_attack_box().intersects(bounds):
        return
    bell_broken = true
    bell_shape.set_deferred("disabled", true)
    spawn_particles(Vector2(BELL_BARRIER_X, GROUND_Y - 65), Color("#d7b481"), 26)
    camera_shake = maxf(camera_shake, 6.0)
    notify_player("Bellbreaker opens the old bell barrier.", 2.5)
    save_progress()


func draw_bell_barrier() -> void:
    var base := Vector2(BELL_BARRIER_X, GROUND_Y)
    if bell_broken:
        draw_line(base + Vector2(-22, -3), base + Vector2(20, -7), Color("#a58b6c"), 5.0)
        return
    draw_rect(Rect2(base - Vector2(14, 120), Vector2(28, 120)), Color("#435760"))
    draw_colored_polygon(PackedVector2Array([base + Vector2(-15, -86), base + Vector2(14, -86), base + Vector2(21, -44), base + Vector2(-21, -44)]), Color("#ad9068"))
    draw_polyline(PackedVector2Array([base + Vector2(4, -84), base + Vector2(-5, -68), base + Vector2(3, -59), base + Vector2(-4, -46)]), Color("#51443e"), 3.0)
    draw_line(base + Vector2(-12, -106), base + Vector2(12, -106), Color("#80908a"), 3.0)


func draw_wreck(x: float) -> void:
    var base := Vector2(x, 535)
    var ink := Color("#29434b")
    draw_colored_polygon(PackedVector2Array([base + Vector2(-104, -15), base + Vector2(-62, 24), base + Vector2(67, 19), base + Vector2(104, -24), base + Vector2(12, -8)]), ink)
    draw_line(base + Vector2(-12, -10), base + Vector2(7, -115), ink, 7.0)
    draw_line(base + Vector2(7, -113), base + Vector2(77, -30), ink, 2.0)
    draw_line(base + Vector2(-67, -65), base + Vector2(31, -75), ink, 5.0)
    draw_line(base + Vector2(-54, 0), base + Vector2(65, -5), Color("#456067"), 2.0)
