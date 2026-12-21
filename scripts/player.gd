extends CharacterBody2D

# ============================================================
# THE HOLLOW TIDE
# PLAYER SCENE CONTROLLER
# ============================================================

signal jumped(origin: Vector2)
signal dashed(origin: Vector2)
signal fell_out_of_bounds

const MAX_HP := 100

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
const ATTACK_STAGGER_BONUS := 10
const ATTACK_RANGE := 100.0
const ATTACK_VERTICAL_TOLERANCE := 85.0
const ATTACK_DURATION := 0.24
const ATTACK_COOLDOWN := 0.38

const PARRY_WINDOW := 0.28
const PERFECT_WINDOW := 0.085
const PARRY_COOLDOWN := 0.48

const MIN_X := 25.0
const MAX_X := 1255.0
const FALL_LIMIT_Y := 820.0

var hp: int = MAX_HP
var facing: float = 1.0

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0

var dash_timer: float = 0.0
var dash_cooldown: float = 0.0
var dash_direction: float = 1.0

var attack_timer: float = 0.0
var attack_cooldown: float = 0.0
var attack_connected: bool = false

var parry_timer: float = 0.0
var parry_cooldown: float = 0.0
var parry_age: float = 0.0

var invulnerability: float = 0.0
var damage_flash: float = 0.0

var dead: bool = false
var controls_enabled: bool = true
var external_tick: bool = false

var jump_requested: bool = false
var dash_requested: bool = false
var attack_requested: bool = false
var parry_requested: bool = false


func _ready() -> void:
    collision_layer = 2
    collision_mask = 1
    floor_snap_length = 4.0


func _input(event: InputEvent) -> void:
    if not controls_enabled or dead:
        return

    if not (event is InputEventKey):
        return

    var key_event := event as InputEventKey

    if not key_event.pressed or key_event.echo:
        return

    var key := key_event.physical_keycode
    if key == KEY_NONE:
        key = key_event.keycode

    match key:
        KEY_SPACE:
            jump_requested = true
        KEY_SHIFT:
            dash_requested = true
        KEY_J:
            attack_requested = true
        KEY_K:
            parry_requested = true


func _physics_process(delta: float) -> void:
    if external_tick:
        return

    tick(delta)


func tick(delta: float) -> void:
    if dead:
        queue_redraw()
        return

    update_timers(delta)

    var direction := get_movement_input()

    if direction != 0.0 and dash_timer <= 0.0:
        facing = signf(direction)

    if is_on_floor():
        coyote_timer = COYOTE_TIME
    else:
        coyote_timer = maxf(0.0, coyote_timer - delta)

    if jump_requested:
        jump_buffer_timer = JUMP_BUFFER

    if dash_requested:
        try_dash()

    if parry_requested:
        try_parry()

    if attack_requested:
        try_attack()

    if dash_timer > 0.0:
        velocity.x = dash_direction * DASH_SPEED
        velocity.y = 0.0
    else:
        var target_speed := direction * MOVE_SPEED
        var acceleration := DECELERATION if direction == 0.0 else ACCELERATION

        velocity.x = move_toward(
            velocity.x,
            target_speed,
            acceleration * delta
        )

        if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
            perform_jump()

        velocity.y += GRAVITY * delta

    if not Input.is_key_pressed(KEY_SPACE):
        if velocity.y < -300.0:
            velocity.y = -300.0

    move_and_slide()

    global_position.x = clampf(global_position.x, MIN_X, MAX_X)

    if global_position.y > FALL_LIMIT_Y:
        fell_out_of_bounds.emit()

    clear_input_requests()
    queue_redraw()


func update_timers(delta: float) -> void:
    dash_timer = maxf(0.0, dash_timer - delta)
    dash_cooldown = maxf(0.0, dash_cooldown - delta)

    attack_timer = maxf(0.0, attack_timer - delta)
    attack_cooldown = maxf(0.0, attack_cooldown - delta)

    parry_timer = maxf(0.0, parry_timer - delta)
    parry_cooldown = maxf(0.0, parry_cooldown - delta)

    if parry_timer > 0.0:
        parry_age += delta

    invulnerability = maxf(0.0, invulnerability - delta)
    damage_flash = maxf(0.0, damage_flash - delta)
    jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)


func update_visual_timers(delta: float) -> void:
    damage_flash = maxf(0.0, damage_flash - delta)
    invulnerability = maxf(0.0, invulnerability - delta)
    queue_redraw()


func get_movement_input() -> float:
    if not controls_enabled:
        return 0.0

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


func perform_jump() -> void:
    velocity.y = JUMP_FORCE
    coyote_timer = 0.0
    jump_buffer_timer = 0.0
    jumped.emit(global_position)


func try_dash() -> void:
    if dash_cooldown > 0.0 or dash_timer > 0.0:
        return

    dash_direction = facing
    dash_timer = DASH_DURATION
    dash_cooldown = DASH_COOLDOWN
    invulnerability = maxf(invulnerability, DASH_DURATION)
    parry_timer = 0.0
    dashed.emit(global_position + Vector2(0, -25))


func try_attack() -> void:
    if attack_cooldown > 0.0 or dash_timer > 0.0 or parry_timer > 0.0:
        return

    attack_timer = ATTACK_DURATION
    attack_cooldown = ATTACK_COOLDOWN
    attack_connected = false


func try_parry() -> void:
    if parry_cooldown > 0.0 or dash_timer > 0.0 or attack_timer > 0.0:
        return

    parry_timer = PARRY_WINDOW
    parry_cooldown = PARRY_COOLDOWN
    parry_age = 0.0


func is_attack_active() -> bool:
    return attack_timer > 0.0 and not attack_connected


func can_hit_position(target_position: Vector2) -> bool:
    if not is_attack_active():
        return false

    var difference := target_position - global_position

    if absf(difference.x) > ATTACK_RANGE:
        return false

    if absf(difference.y) > ATTACK_VERTICAL_TOLERANCE:
        return false

    if difference.x * facing < -10.0:
        return false

    return true


func mark_attack_connected() -> void:
    attack_connected = true


func is_parrying() -> bool:
    return parry_timer > 0.0


func is_perfect_parry() -> bool:
    return parry_timer > 0.0 and parry_age <= PERFECT_WINDOW


func consume_normal_parry() -> void:
    parry_timer = 0.0
    invulnerability = 0.20


func consume_perfect_parry() -> void:
    parry_timer = 0.0
    parry_cooldown = 0.0
    invulnerability = 0.35


func is_invulnerable() -> bool:
    return dash_timer > 0.0 or invulnerability > 0.0


func take_damage(amount: int, source_position: Vector2, source_facing: float) -> void:
    if dead or is_invulnerable():
        return

    hp = maxi(0, hp - amount)
    damage_flash = 0.22
    invulnerability = 0.65

    var knockback_direction := signf(global_position.x - source_position.x)
    if knockback_direction == 0.0:
        knockback_direction = -source_facing

    velocity.x = knockback_direction * 330.0
    velocity.y = -180.0

    if hp <= 0:
        set_dead_state()

    queue_redraw()


func set_dead_state() -> void:
    dead = true
    velocity = Vector2.ZERO
    attack_timer = 0.0
    parry_timer = 0.0
    dash_timer = 0.0
    clear_input_requests()
    queue_redraw()


func relocate(destination: Vector2) -> void:
    if not destination.is_finite():
        push_warning("Invalid relocation destination.")
        return

    global_position = destination
    velocity = Vector2.ZERO
    dash_timer = 0.0
    jump_buffer_timer = 0.0
    coyote_timer = COYOTE_TIME
    queue_redraw()


func reset_combat_state() -> void:
    hp = MAX_HP
    dead = false
    velocity = Vector2.ZERO
    facing = 1.0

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
    clear_input_requests()
    queue_redraw()


func get_dash_ready_ratio() -> float:
    return clampf(1.0 - dash_cooldown / DASH_COOLDOWN, 0.0, 1.0)


func _draw() -> void:
    var body_color := Color("#77dace")

    if damage_flash > 0.0:
        body_color = Color("#ff565c")
    elif invulnerability > 0.0:
        body_color = Color("#aaf3f2")

    if dash_timer > 0.0:
        for index in range(1, 5):
            var trail_position := Vector2(
                -dash_direction * float(index) * 17.0,
                -27.0
            )

            draw_circle(
                trail_position,
                16.0,
                Color(0.35, 0.94, 0.91, 0.22 / float(index))
            )

    draw_line(
        Vector2(-8, -18),
        Vector2(-10, 0),
        Color("#496c7e"),
        7.0
    )

    draw_line(
        Vector2(8, -18),
        Vector2(10, 0),
        Color("#496c7e"),
        7.0
    )

    var cloak := PackedVector2Array([
        Vector2(-12, -43),
        Vector2(12, -43),
        Vector2(19, -6),
        Vector2(-19, -6)
    ])

    draw_colored_polygon(
        cloak,
        Color("#244f5c")
    )

    draw_circle(
        Vector2(0, -48),
        13.0,
        body_color
    )

    draw_circle(
        Vector2(facing * 5.0, -49),
        2.8,
        Color("#f4fff9")
    )

    var hand := Vector2(facing * 13.0, -30.0)
    var sword_tip := hand + Vector2(facing * 25.0, -32.0)

    if attack_timer > 0.0:
        sword_tip = hand + Vector2(facing * 78.0, -4.0)

        var arc_start := -1.15
        var arc_end := 1.15

        if facing < 0.0:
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
            Vector2(0, -30),
            41.0,
            0.0,
            TAU,
            40,
            parry_color,
            5.0
        )
