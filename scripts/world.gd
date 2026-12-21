extends Node2D

# ============================================================
# THE HOLLOW TIDE
# COMPLETE PLAYABLE PROTOTYPE
# GODOT 4.4
# ============================================================

const SAVE_PATH := "user://hollow_tide_progress_v1.json"

const SCREEN_WIDTH := 1280.0
const SCREEN_HEIGHT := 720.0

const GROUND_Y := 610.0

const PLAYER_MAX_HP := 100
const ENEMY_MAX_HP := 180

const MOVE_SPEED := 310.0
const ACCELERATION := 2300.0
const DECELERATION := 2700.0

const GRAVITY := 1800.0
const JUMP_FORCE := -680.0

const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.13

const DASH_SPEED := 920.0
const DASH_DURATION := 0.15
const DASH_COOLDOWN := 0.65

const ATTACK_DAMAGE := 18
const ATTACK_RANGE := 100.0
const ATTACK_DURATION := 0.24
const ATTACK_COOLDOWN := 0.38

const PARRY_WINDOW := 0.28
const PERFECT_WINDOW := 0.085
const PARRY_COOLDOWN := 0.48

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

enum EnemyState {
    IDLE,
    CHASE,
    TELEGRAPH,
    ATTACK,
    RECOVERY,
    STAGGER,
    DEAD
}

@onready var game_camera: Camera2D = (
    get_node_or_null("Camera2D") as Camera2D
)

var room: int = Room.SHORE
var game_state: int = GameState.PLAYING

var player_position: Vector2 = SHORE_SPAWN
var player_velocity := Vector2.ZERO

var player_hp: int = PLAYER_MAX_HP
var player_facing: float = 1.0

var grounded := true

var coyote_timer := 0.0
var jump_buffer_timer := 0.0

var dash_timer := 0.0
var dash_cooldown := 0.0
var dash_direction := 1.0

var attack_timer := 0.0
var attack_cooldown := 0.0
var attack_connected := false

var parry_timer := 0.0
var parry_cooldown := 0.0
var parry_age := 0.0

var invulnerability := 0.0
var damage_flash := 0.0

var enemy_position: Vector2 = ENEMY_SPAWN
var enemy_hp: int = ENEMY_MAX_HP

var enemy_state: int = EnemyState.IDLE
var enemy_timer := 0.0
var enemy_facing := -1.0
var enemy_hit_done := false
var enemy_flash := 0.0

var heavy_attack := false
var enemy_attack_index := 0

var memories: Array[bool] = [
    false,
    false,
    false
]

var combat_memory: Array[int] = [0, 0]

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

var jump_requested := false
var dash_requested := false
var attack_requested := false
var parry_requested := false
# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:
    randomize()

    if is_instance_valid(game_camera):
        game_camera.enabled = true
        game_camera.make_current()

    load_progress()

    relocate(SHORE_SPAWN)

    update_hud()

    notify_player(
        "Find the three lost memories.",
        3.0
    )

    queue_redraw()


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
        KEY_SPACE:
            jump_requested = true

        KEY_SHIFT:
            dash_requested = true

        KEY_J:
            attack_requested = true

        KEY_K:
            parry_requested = true

        KEY_E:
            interact_nearby()

        KEY_Q:
            if room == Room.ARENA:
                leave_arena()


func get_movement_input() -> float:
    var direction := 0.0

    if Input.is_physical_key_pressed(KEY_A):
        direction -= 1.0

    if Input.is_physical_key_pressed(KEY_D):
        direction += 1.0

    if Input.is_key_pressed(KEY_LEFT):
        direction -= 1.0

    if Input.is_key_pressed(KEY_RIGHT):
        direction += 1.0

    return clampf(direction, -1.0, 1.0)


func clear_input_requests() -> void:
    jump_requested = false
    dash_requested = false
    attack_requested = false
    parry_requested = false


func toggle_pause() -> void:
    if game_state == GameState.PLAYING:
        game_state = GameState.PAUSED

        show_panel(
            "PAUSED",
            "ESC  Resume"
        )

    elif game_state == GameState.PAUSED:
        game_state = GameState.PLAYING

    clear_input_requests()

    queue_redraw()
# ============================================================
# MAIN GAME LOOP
# ============================================================

func _physics_process(delta: float) -> void:
    if game_state == GameState.PAUSED:
        return

    elapsed_time += delta

    update_visual_effects(delta)

    if game_state != GameState.PLAYING:
        queue_redraw()
        return

    if hitstop_timer > 0.0:
        hitstop_timer = maxf(
            0.0,
            hitstop_timer - delta
        )

        queue_redraw()
        return

    update_timers(delta)

    update_player(delta)

    if room == Room.ARENA:
        if game_state == GameState.PLAYING:
            update_enemy(delta)

    update_hud()

    clear_input_requests()

    queue_redraw()


func update_timers(delta: float) -> void:
    dash_timer = maxf(
        0.0,
        dash_timer - delta
    )

    dash_cooldown = maxf(
        0.0,
        dash_cooldown - delta
    )

    attack_timer = maxf(
        0.0,
        attack_timer - delta
    )

    attack_cooldown = maxf(
        0.0,
        attack_cooldown - delta
    )

    parry_timer = maxf(
        0.0,
        parry_timer - delta
    )

    parry_cooldown = maxf(
        0.0,
        parry_cooldown - delta
    )

    if parry_timer > 0.0:
        parry_age += delta

    invulnerability = maxf(
        0.0,
        invulnerability - delta
    )

    damage_flash = maxf(
        0.0,
        damage_flash - delta
    )

    enemy_flash = maxf(
        0.0,
        enemy_flash - delta
    )

    message_timer = maxf(
        0.0,
        message_timer - delta
    )

    jump_buffer_timer = maxf(
        0.0,
        jump_buffer_timer - delta
    )
# ============================================================
# PLAYER MOVEMENT
# ============================================================

func update_player(delta: float) -> void:
    var direction := get_movement_input()

    if direction != 0.0 and dash_timer <= 0.0:
        player_facing = signf(direction)

    if grounded:
        coyote_timer = COYOTE_TIME
    else:
        coyote_timer = maxf(
            0.0,
            coyote_timer - delta
        )

    if jump_requested:
        jump_buffer_timer = JUMP_BUFFER

    if dash_requested:
        try_dash()

    if parry_requested:
        try_parry()

    if attack_requested:
        try_attack()

    if dash_timer > 0.0:
        player_velocity.x = (
            dash_direction * DASH_SPEED
        )

        player_velocity.y = 0.0

    else:
        var target_speed := direction * MOVE_SPEED

        var acceleration := ACCELERATION

        if direction == 0.0:
            acceleration = DECELERATION

        player_velocity.x = move_toward(
            player_velocity.x,
            target_speed,
            acceleration * delta
        )

        if jump_buffer_timer > 0.0:
            if coyote_timer > 0.0:
                perform_jump()

        player_velocity.y += GRAVITY * delta

    if not Input.is_key_pressed(KEY_SPACE):
        if player_velocity.y < -300.0:
            player_velocity.y = -300.0

    var previous_position := player_position

    player_position += player_velocity * delta

    player_position.x = clampf(
        player_position.x,
        25.0,
        SCREEN_WIDTH - 25.0
    )

    resolve_ground(previous_position)

    if player_position.y > SCREEN_HEIGHT + 100.0:
        recover_from_fall()

    if attack_timer > 0.0:
        check_player_attack()


func perform_jump() -> void:
    player_velocity.y = JUMP_FORCE

    grounded = false
    coyote_timer = 0.0
    jump_buffer_timer = 0.0

    spawn_particles(
        player_position,
        Color("#82b9bc"),
        5
    )


func try_dash() -> void:
    if dash_cooldown > 0.0:
        return

    if dash_timer > 0.0:
        return

    dash_direction = player_facing

    dash_timer = DASH_DURATION
    dash_cooldown = DASH_COOLDOWN

    invulnerability = maxf(
        invulnerability,
        DASH_DURATION
    )

    parry_timer = 0.0

    spawn_particles(
        player_position + Vector2(0, -25),
        Color("#6be8e1"),
        10
    )


func resolve_ground(
    previous_position: Vector2
) -> void:

    grounded = false

    if player_velocity.y < 0.0:
        return

    if room == Room.ARENA:
        if player_position.y >= GROUND_Y:
            if previous_position.y <= GROUND_Y:
                player_position.y = GROUND_Y
                player_velocity.y = 0.0
                grounded = true

        return

    for platform in SHORE_PLATFORMS:
        var surface: Rect2 = platform

        if player_position.x < surface.position.x:
            continue

        if player_position.x > surface.end.x:
            continue

        if previous_position.y <= surface.position.y:
            if player_position.y >= surface.position.y:
                player_position.y = surface.position.y
                player_velocity.y = 0.0
                grounded = true

                break
# ============================================================
# CAMERA AND RELOCATION
# ============================================================

func relocate(destination: Vector2) -> void:
    if not destination.is_finite():
        push_warning(
            "Invalid relocation destination."
        )
        return

    player_position = destination

    player_velocity = Vector2.ZERO

    grounded = true

    dash_timer = 0.0
    jump_buffer_timer = 0.0
    coyote_timer = COYOTE_TIME

    synchronize_camera()


func synchronize_camera() -> void:
    if not is_instance_valid(game_camera):
        game_camera = (
            get_node_or_null("Camera2D") as Camera2D
        )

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

    invulnerability = 0.65

    notify_player(
        "The tide returns you.",
        1.5
    )
# ============================================================
# EXPLORATION MEMORIES
# ============================================================

func get_collected_memory_count() -> int:
    var count := 0

    for collected in memories:
        if collected:
            count += 1

    return count


func can_enter_arena() -> bool:
    if memories.size() != REQUIRED_MEMORIES:
        return false

    return (
        get_collected_memory_count()
        == REQUIRED_MEMORIES
    )


func collect_memory(index: int) -> void:
    if index < 0 or index >= memories.size():
        return

    if memories[index]:
        return

    memories[index] = true

    var memory_position: Vector2 = (
        MEMORY_POSITIONS[index]
    )

    spawn_particles(
        memory_position,
        Color("#ffdf8a"),
        26
    )

    save_progress()

    if can_enter_arena():
        notify_player(
            "All memories restored. The gate opens.",
            3.0
        )

        camera_shake = 4.0

    else:
        notify_player(
            "Memory restored  %d / %d" % [
                get_collected_memory_count(),
                REQUIRED_MEMORIES
            ],
            2.0
        )

    update_hud()


func near_gate() -> bool:
    return (
        room == Room.SHORE
        and player_position.distance_to(
            GATE_POSITION
        ) < 95.0
    )


func nearby_memory_index() -> int:
    if room != Room.SHORE:
        return -1

    var player_center := (
        player_position + Vector2(0, -30)
    )

    for index in range(memories.size()):
        if memories[index]:
            continue

        var memory_position: Vector2 = (
            MEMORY_POSITIONS[index]
        )

        if player_center.distance_to(
            memory_position
        ) < 72.0:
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

    reset_player_combat()

    safe_position = ARENA_SPAWN

    relocate(ARENA_SPAWN)

    enemy_position = ENEMY_SPAWN

    enemy_hp = ENEMY_MAX_HP

    enemy_state = EnemyState.IDLE

    enemy_timer = 1.0

    enemy_attack_index = 0

    enemy_hit_done = false

    enemy_flash = 0.0

    enemy_facing = -1.0

    heavy_attack = false

    hitstop_timer = 0.0

    camera_shake = 0.0

    perfect_flash = 0.0

    perfect_parry_count = 0

    fx_particles.clear()

    clear_input_requests()

    notify_player(
        "THE TIDEKEEPER",
        2.0
    )

    update_hud()


func leave_arena() -> void:
    room = Room.SHORE

    game_state = GameState.PLAYING

    reset_player_combat()

    enemy_state = EnemyState.IDLE

    safe_position = Vector2(1050, GROUND_Y)

    relocate(safe_position)

    hitstop_timer = 0.0
    camera_shake = 0.0
    perfect_flash = 0.0

    fx_particles.clear()

    clear_input_requests()

    save_progress()

    notify_player(
        "The Forgotten Shore",
        2.0
    )

    update_hud()


func reset_player_combat() -> void:
    player_hp = PLAYER_MAX_HP

    player_velocity = Vector2.ZERO

    player_facing = 1.0

    dash_timer = 0.0
    dash_cooldown = 0.0

    attack_timer = 0.0
    attack_cooldown = 0.0

    attack_connected = false

    parry_timer = 0.0
    parry_cooldown = 0.0
    parry_age = 0.0

    invulnerability = 0.0
    damage_flash = 0.0


func respawn() -> void:
    if room == Room.ARENA:
        if can_enter_arena():
            start_arena()
        else:
            leave_arena()

        return

    game_state = GameState.PLAYING

    reset_player_combat()

    relocate(safe_position)

    clear_input_requests()

    update_hud()
# ============================================================
# PLAYER ATTACK
# ============================================================

func try_attack() -> void:
    if attack_cooldown > 0.0:
        return

    if dash_timer > 0.0:
        return

    if parry_timer > 0.0:
        return

    attack_timer = ATTACK_DURATION

    attack_cooldown = ATTACK_COOLDOWN

    attack_connected = false


func check_player_attack() -> void:
    if room != Room.ARENA:
        return

    if attack_connected:
        return

    if enemy_state == EnemyState.DEAD:
        return

    var difference := (
        enemy_position - player_position
    )

    if absf(difference.x) > ATTACK_RANGE:
        return

    if absf(difference.y) > 85.0:
        return

    if difference.x * player_facing < -10.0:
        return

    attack_connected = true

    var damage := ATTACK_DAMAGE

    if enemy_state == EnemyState.STAGGER:
        damage += 10

    damage_enemy(damage)

    hitstop_timer = 0.045

    camera_shake = maxf(
        camera_shake,
        3.0
    )


func damage_enemy(amount: int) -> void:
    if enemy_state == EnemyState.DEAD:
        return

    enemy_hp = maxi(
        0,
        enemy_hp - amount
    )

    enemy_flash = 0.12

    spawn_particles(
        enemy_position + Vector2(0, -45),
        Color("#ff916e"),
        10
    )

    if enemy_hp <= 0:
        defeat_enemy()


func damage_player(amount: int) -> void:
    if game_state != GameState.PLAYING:
        return

    if invulnerability > 0.0:
        return

    player_hp = maxi(
        0,
        player_hp - amount
    )

    damage_flash = 0.22

    invulnerability = 0.65

    camera_shake = 7.0

    hitstop_timer = 0.065

    var knockback_direction := signf(
        player_position.x - enemy_position.x
    )

    if knockback_direction == 0.0:
        knockback_direction = -enemy_facing

    player_velocity.x = (
        knockback_direction * 330.0
    )

    player_velocity.y = -180.0

    spawn_particles(
        player_position + Vector2(0, -30),
        Color("#ff5c62"),
        18
    )

    notify_player(
        "-%d HP" % amount,
        0.65
    )

    if player_hp <= 0:
        player_death()
# ============================================================
# ENEMY AI
# ============================================================

func update_enemy(delta: float) -> void:
    if enemy_state == EnemyState.DEAD:
        return

    enemy_timer = maxf(
        0.0,
        enemy_timer - delta
    )

    var distance_x := (
        player_position.x - enemy_position.x
    )

    match enemy_state:
        EnemyState.IDLE:
            if enemy_timer <= 0.0:
                enemy_state = EnemyState.CHASE

        EnemyState.CHASE:
            if absf(distance_x) > 1.0:
                enemy_facing = signf(distance_x)

            if absf(distance_x) > 115.0:
                enemy_position.x += (
                    enemy_facing * 145.0 * delta
                )

                enemy_position.x = clampf(
                    enemy_position.x,
                    40.0,
                    SCREEN_WIDTH - 40.0
                )

            else:
                begin_enemy_telegraph()

        EnemyState.TELEGRAPH:
            if enemy_timer <= 0.0:
                enemy_state = EnemyState.ATTACK

                enemy_timer = 0.18

                enemy_hit_done = false

        EnemyState.ATTACK:
            check_enemy_attack()

            if enemy_state != EnemyState.ATTACK:
                return

            if enemy_timer <= 0.0:
                enemy_state = EnemyState.RECOVERY

                if heavy_attack:
                    enemy_timer = 0.90
                else:
                    enemy_timer = 0.55

        EnemyState.RECOVERY:
            if enemy_timer <= 0.0:
                enemy_state = EnemyState.CHASE

        EnemyState.STAGGER:
            if enemy_timer <= 0.0:
                enemy_state = EnemyState.CHASE


func begin_enemy_telegraph() -> void:
    enemy_state = EnemyState.TELEGRAPH

    heavy_attack = (
        enemy_attack_index % 3 == 2
    )

    enemy_attack_index += 1

    if heavy_attack:
        enemy_timer = 0.95
    else:
        enemy_timer = 0.60


func get_enemy_attack_range() -> float:
    if heavy_attack:
        return 175.0

    return 145.0


func check_enemy_attack() -> void:
    if enemy_hit_done:
        return

    var difference := (
        player_position - enemy_position
    )

    if absf(difference.x) > get_enemy_attack_range():
        return

    if absf(difference.y) > 85.0:
        return

    if difference.x * enemy_facing < -12.0:
        return

    enemy_hit_done = true

    if dash_timer > 0.0:
        return

    if invulnerability > 0.0:
        return

    if parry_timer > 0.0:
        if parry_age <= PERFECT_WINDOW:
            perform_perfect_parry()
        else:
            perform_normal_parry()

        return

    if heavy_attack:
        damage_player(28)
    else:
        damage_player(16)
# ============================================================
# PARRY SYSTEM
# ============================================================

func try_parry() -> void:
    if parry_cooldown > 0.0:
        return

    if dash_timer > 0.0:
        return

    if attack_timer > 0.0:
        return

    parry_timer = PARRY_WINDOW

    parry_cooldown = PARRY_COOLDOWN

    parry_age = 0.0


func perform_normal_parry() -> void:
    parry_timer = 0.0

    enemy_state = EnemyState.RECOVERY

    enemy_timer = 0.45

    hitstop_timer = 0.055

    camera_shake = 3.0

    invulnerability = 0.20

    spawn_particles(
        player_position + Vector2(0, -35),
        Color("#97ccdc"),
        14
    )

    notify_player(
        "PARRY",
        0.6
    )


func perform_perfect_parry() -> void:
    parry_timer = 0.0

    parry_cooldown = 0.0

    enemy_state = EnemyState.STAGGER

    enemy_timer = 1.45

    perfect_parry_count += 1

    hitstop_timer = 0.13

    camera_shake = 10.0

    perfect_flash = 0.20

    invulnerability = 0.35

    var pattern := get_current_attack_pattern()

    combat_memory[pattern] += 1

    spawn_particles(
        player_position + Vector2(0, -35),
        Color("#ffd978"),
        34
    )

    spawn_particles(
        enemy_position + Vector2(0, -40),
        Color("#76fff1"),
        22
    )

    notify_player(
        "PERFECT PARRY",
        1.0
    )


func get_current_attack_pattern() -> int:
    if heavy_attack:
        return 1

    return 0


func has_combat_memory() -> bool:
    var pattern := get_current_attack_pattern()

    return combat_memory[pattern] > 0
# ============================================================
# GAMEPLAY RESULTS
# ============================================================

func player_death() -> void:
    game_state = GameState.DEAD

    player_velocity = Vector2.ZERO

    attack_timer = 0.0
    parry_timer = 0.0
    dash_timer = 0.0

    hitstop_timer = 0.0

    clear_input_requests()

    show_panel(
        "YOU FELL",
        "R  Retry     |     Q  Leave"
    )


func defeat_enemy() -> void:
    enemy_state = EnemyState.DEAD

    game_state = GameState.VICTORY

    enemy_hit_done = true

    hitstop_timer = 0.0

    camera_shake = 8.0

    clear_input_requests()

    spawn_particles(
        enemy_position + Vector2(0, -45),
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

    queue_redraw()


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
        push_warning(
            "Unable to open progress save file."
        )
        return false

    var data := {
        "version": 1,
        "memories": memories
    }

    file.store_string(
        JSON.stringify(data)
    )

    file.flush()

    var success := file.get_error() == OK

    file.close()

    if not success:
        push_warning(
            "Progress could not be saved."
        )

    return success


func validate_saved_memories(
    saved: Variant
) -> bool:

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
        push_warning(
            "Unable to open save file."
        )
        return false

    if file.get_length() > 65536:
        file.close()

        push_warning(
            "Unexpected save file size."
        )

        return false

    var content := file.get_as_text()

    file.close()

    if content.strip_edges().is_empty():
        return false

    var json := JSON.new()

    var parse_result := json.parse(content)

    if parse_result != OK:
        push_warning(
            "Invalid save JSON."
        )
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
        push_warning(
            "Invalid memory save data."
        )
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
        hud_prompt = (
            "J  Attack     K  Parry     Q  Leave"
        )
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
                randf_range(
                    -camera_shake,
                    camera_shake
                ),

                randf_range(
                    -camera_shake,
                    camera_shake
                )
            )

        else:
            game_camera.offset = Vector2.ZERO

    for index in range(
        fx_particles.size() - 1,
        -1,
        -1
    ):
        var particle: Dictionary = (
            fx_particles[index]
        )

        var particle_position: Vector2 = (
            particle["position"]
        )

        var velocity: Vector2 = particle["velocity"]

        velocity.y += 440.0 * delta

        particle_position += velocity * delta

        particle["position"] = particle_position
        particle["velocity"] = velocity

        particle["life"] -= delta

        if particle["life"] <= 0.0:
            fx_particles.remove_at(index)
# ============================================================
# PROCEDURAL ART
# ============================================================

func _draw() -> void:
    draw_environment()

    if room == Room.SHORE:
        draw_shore()
    else:
        draw_arena()

    draw_player_character()

    if room == Room.ARENA:
        if enemy_state != EnemyState.DEAD:
            draw_enemy_character()

    draw_particles_effect()

    if perfect_flash > 0.0:
        draw_rect(
            Rect2(-20, -20, 1320, 760),
            Color(
                0.5,
                1.0,
                0.9,
                perfect_flash * 0.9
            )
        )

    draw_game_hud()

    if game_state != GameState.PLAYING:
        draw_result_panel()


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
        Color(
            moon_color.r,
            moon_color.g,
            moon_color.b,
            0.06
        )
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

        var shimmer := (
            0.4 + sin(
                elapsed_time * 1.6 + float(index)
            ) * 0.25
        )

        draw_circle(
            star_position,
            1.5,
            Color(0.62, 0.91, 0.95, shimmer)
        )

    for index in range(10):
        var x := float(index) * 150.0 - 60.0

        var height := (
            150.0 + float((index * 57) % 130)
        )

        draw_rect(
            Rect2(
                x,
                610.0 - height,
                65.0,
                height
            ),
            Color("#122c38")
        )

    for index in range(7):
        var water_y := (
            530.0 + float(index) * 17.0
        )

        var offset := sin(
            elapsed_time * 0.7 + float(index)
        ) * 25.0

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

        draw_rect(
            surface,
            Color("#11242b")
        )

        draw_rect(
            Rect2(
                surface.position,
                Vector2(surface.size.x, 6)
            ),
            Color("#568685")
        )

        draw_line(
            surface.position + Vector2(0, 8),
            Vector2(
                surface.end.x,
                surface.position.y + 8
            ),
            Color("#203e45"),
            3.0
        )

    draw_gate()

    for index in range(memories.size()):
        if memories[index]:
            continue

        var memory_position: Vector2 = (
            MEMORY_POSITIONS[index]
        )

        memory_position.y += sin(
            elapsed_time * 2.5 + float(index)
        ) * 7.0

        draw_memory_crystal(memory_position)


func draw_memory_crystal(
    crystal_position: Vector2
) -> void:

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

    draw_colored_polygon(
        points,
        Color("#ffdc83")
    )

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

    var gate_rect := Rect2(
        1090,
        390,
        120,
        220
    )

    draw_rect(
        gate_rect,
        Color("#09161d")
    )

    draw_rect(
        gate_rect,
        gate_color,
        false,
        6.0
    )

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
            Vector2(
                1118 + index * 32,
                420
            ),
            8.0,
            crystal_color
        )

    if can_enter_arena():
        for index in range(9):
            var x := (
                1100.0 + float(index) * 12.0
            )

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
        Rect2(
            0,
            GROUND_Y,
            SCREEN_WIDTH,
            110
        ),
        Color("#191725")
    )

    draw_line(
        Vector2(0, GROUND_Y),
        Vector2(SCREEN_WIDTH, GROUND_Y),
        Color("#a66782"),
        5.0
    )

    for index in range(7):
        var pillar_x := (
            40.0 + float(index) * 200.0
        )

        draw_rect(
            Rect2(
                pillar_x,
                210,
                38,
                400
            ),
            Color("#262135")
        )

        draw_rect(
            Rect2(
                pillar_x - 10,
                195,
                58,
                18
            ),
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
# PLAYER ART
# ============================================================

func draw_player_character() -> void:
    var p := player_position

    var body_color := Color("#77dace")

    if damage_flash > 0.0:
        body_color = Color("#ff565c")

    elif invulnerability > 0.0:
        body_color = Color("#aaf3f2")

    if dash_timer > 0.0:
        for index in range(1, 5):
            var trail_position := p + Vector2(
                -dash_direction * index * 17.0,
                -27.0
            )

            draw_circle(
                trail_position,
                16.0,
                Color(
                    0.35,
                    0.94,
                    0.91,
                    0.22 / float(index)
                )
            )

    draw_line(
        p + Vector2(-8, -18),
        p + Vector2(-10, 0),
        Color("#496c7e"),
        7.0
    )

    draw_line(
        p + Vector2(8, -18),
        p + Vector2(10, 0),
        Color("#496c7e"),
        7.0
    )

    var cloak := PackedVector2Array([
        p + Vector2(-12, -43),
        p + Vector2(12, -43),
        p + Vector2(19, -6),
        p + Vector2(-19, -6)
    ])

    draw_colored_polygon(
        cloak,
        Color("#244f5c")
    )

    draw_circle(
        p + Vector2(0, -48),
        13.0,
        body_color
    )

    draw_circle(
        p + Vector2(player_facing * 5.0, -49),
        2.8,
        Color("#f4fff9")
    )

    var hand := p + Vector2(
        player_facing * 13.0,
        -30.0
    )

    var sword_tip := hand + Vector2(
        player_facing * 25.0,
        -32.0
    )

    if attack_timer > 0.0:
        sword_tip = hand + Vector2(
            player_facing * 78.0,
            -4.0
        )

        var arc_start := -1.15
        var arc_end := 1.15

        if player_facing < 0.0:
            arc_start += PI
            arc_end += PI

        draw_arc(
            hand,
            76.0,
            arc_start,
            arc_end,
            20,
            Color("#d0fff6"),
            5.0
        )

    draw_line(
        hand,
        sword_tip,
        Color("#caf6f2"),
        4.0
    )

    if parry_timer > 0.0:
        var parry_color := Color("#7fcfff")

        if parry_age <= PERFECT_WINDOW:
            parry_color = Color("#ffdd79")

        draw_arc(
            p + Vector2(0, -30),
            41.0,
            0,
            TAU,
            40,
            parry_color,
            5.0
        )
# ============================================================
# THE TIDEKEEPER ART
# ============================================================

func draw_enemy_character() -> void:
    var p := enemy_position

    var body_color := Color("#9c4a62")

    var eye_color := Color("#ffad82")

    if enemy_flash > 0.0:
        body_color = Color("#fff0db")

    if enemy_state == EnemyState.STAGGER:
        body_color = Color("#aea2c4")

    if enemy_state == EnemyState.TELEGRAPH:
        var progress := 0.0

        if heavy_attack:
            progress = 1.0 - enemy_timer / 0.95
        else:
            progress = 1.0 - enemy_timer / 0.60

        progress = clampf(progress, 0.0, 1.0)

        var warning_color := Color("#ff775e")

        if heavy_attack:
            warning_color = Color("#ff425d")

        if enemy_timer <= 0.13:
            warning_color = Color("#fff3ce")

        draw_arc(
            p + Vector2(0, -48),
            63.0,
            -PI * 0.5,
            -PI * 0.5 + TAU * progress,
            48,
            warning_color,
            4.0
        )

        eye_color = warning_color

        if has_combat_memory():
            draw_arc(
                p + Vector2(0, -48),
                72.0,
                0.0,
                TAU,
                42,
                Color(0.35, 0.96, 0.91, 0.65),
                2.0
            )

            draw_circle(
                p + Vector2(0, -126),
                5.0,
                Color("#77ffed")
            )

    var body_points := PackedVector2Array([
        p + Vector2(-24, -70),
        p + Vector2(24, -70),
        p + Vector2(36, -4),
        p + Vector2(-36, -4)
    ])

    draw_colored_polygon(
        body_points,
        body_color
    )

    draw_circle(
        p + Vector2(0, -81),
        19.0,
        Color("#433448")
    )

    draw_line(
        p + Vector2(-10, -99),
        p + Vector2(-20, -120),
        Color("#ba8e78"),
        5.0
    )

    draw_line(
        p + Vector2(10, -99),
        p + Vector2(20, -120),
        Color("#ba8e78"),
        5.0
    )

    draw_circle(
        p + Vector2(enemy_facing * 8.0, -82),
        4.0,
        eye_color
    )

    var hand := p + Vector2(
        enemy_facing * 20.0,
        -48.0
    )

    var blade_end := hand + Vector2(
        enemy_facing * 56.0,
        -48.0
    )

    if enemy_state == EnemyState.TELEGRAPH:
        blade_end = hand + Vector2(
            -enemy_facing * 35.0,
            -95.0
        )

    if enemy_state == EnemyState.ATTACK:
        blade_end = hand + Vector2(
            enemy_facing * (
                get_enemy_attack_range() - 20.0
            ),
            0.0
        )

        draw_line(
            hand,
            blade_end,
            Color("#ff775a"),
            13.0
        )

    if enemy_state == EnemyState.STAGGER:
        blade_end = hand + Vector2(
            enemy_facing * 30.0,
            40.0
        )

        draw_centered_text(
            p + Vector2(0, -145),
            "STAGGER",
            16,
            Color("#ffdf86")
        )

    draw_line(
        hand,
        blade_end,
        Color("#e6c8b5"),
        6.0
    )
# ============================================================
# USER INTERFACE
# ============================================================

func draw_game_hud() -> void:
    var font := ThemeDB.fallback_font

    draw_string(
        font,
        Vector2(38, 38),
        "THE HOLLOW TIDE",
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        19,
        Color("#e0e6de")
    )

    draw_health_bar(
        Vector2(38, 53),
        Vector2(260, 15),
        float(player_hp) / PLAYER_MAX_HP,
        Color("#62d6ba")
    )

    draw_string(
        font,
        Vector2(38, 91),
        "HP  %d / %d" % [
            player_hp,
            PLAYER_MAX_HP
        ],
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        15,
        Color("#b7d9da")
    )

    var dash_ratio := (
        1.0 - dash_cooldown / DASH_COOLDOWN
    )

    draw_health_bar(
        Vector2(38, 105),
        Vector2(120, 5),
        dash_ratio,
        Color("#86bbff")
    )

    draw_string(
        font,
        Vector2(38, 131),
        "DASH",
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        12,
        Color("#87aebd")
    )

    if room == Room.SHORE:
        draw_centered_text(
            Vector2(640, 47),
            "THE FORGOTTEN SHORE",
            22,
            Color("#c9e9df")
        )

        draw_string(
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
        draw_centered_text(
            Vector2(640, 42),
            "THE TIDEKEEPER",
            22,
            Color("#edbca6")
        )

        draw_health_bar(
            Vector2(420, 58),
            Vector2(440, 13),
            float(enemy_hp) / ENEMY_MAX_HP,
            Color("#d85d71")
        )

    if hud_prompt != "":
        draw_centered_text(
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
            Vector2(640, 165),
            message,
            message_size,
            message_color
        )

    draw_centered_text(
        Vector2(640, 701),
        "A D Move     SPACE Jump     SHIFT Dash     ESC Pause",
        14,
        Color("#8fa8ae")
    )


func draw_health_bar(
    bar_position: Vector2,
    bar_size: Vector2,
    ratio: float,
    bar_color: Color
) -> void:

    var safe_ratio := clampf(ratio, 0.0, 1.0)

    draw_rect(
        Rect2(bar_position, bar_size),
        Color("#23313c")
    )

    draw_rect(
        Rect2(
            bar_position,
            Vector2(
                bar_size.x * safe_ratio,
                bar_size.y
            )
        ),
        bar_color
    )


func draw_centered_text(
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

    draw_string(
        font,
        center - Vector2(
            text_size.x * 0.5,
            0.0
        ),
        text,
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        font_size,
        text_color
    )


func draw_result_panel() -> void:
    draw_rect(
        Rect2(-20, -20, 1320, 760),
        Color(0.015, 0.025, 0.045, 0.80)
    )

    var panel_rect := Rect2(
        355,
        225,
        570,
        270
    )

    draw_rect(
        panel_rect,
        Color("#11232e")
    )

    draw_rect(
        panel_rect,
        Color("#567d83"),
        false,
        2.0
    )

    var title_color := Color("#dceae5")

    if game_state == GameState.VICTORY:
        title_color = Color("#ffdd86")

    if game_state == GameState.DEAD:
        title_color = Color("#e47477")

    draw_centered_text(
        Vector2(640, 325),
        panel_title,
        42,
        title_color
    )

    if game_state == GameState.VICTORY:
        draw_centered_text(
            Vector2(640, 375),
            "Perfect Parries: %d" % perfect_parry_count,
            18,
            Color("#9ebebd")
        )

    draw_centered_text(
        Vector2(640, 435),
        panel_message,
        22,
        Color("#e7efe9")
    )


func draw_particles_effect() -> void:
    for particle in fx_particles:
        var particle_position: Vector2 = (
            particle["position"]
        )

        var particle_color: Color = (
            particle["color"]
        )

        var life: float = particle["life"]

        var particle_size: float = particle["size"]

        particle_color.a = clampf(
            life * 3.0,
            0.0,
            1.0
        )

        draw_circle(
            particle_position,
            particle_size,
            particle_color
        )
