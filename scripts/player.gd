extends CharacterBody2D

# ============================================================
# THE HOLLOW TIDE
# PLAYER SCENE CONTROLLER
# ============================================================

signal jumped(origin: Vector2)
signal dashed(origin: Vector2)
signal fell_out_of_bounds
signal slammed(origin: Vector2)
signal echo_cast(origin: Vector2, direction: float)
signal skill_notice(message: String)

enum Attack { NONE, QUICK_1, QUICK_2, QUICK_3, HEAVY, AIR, DOWN, COUNTER, ECHO }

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

# "box" is relative to the feet while facing right (mirrored when facing left).
# "gain" is the Echo energy earned once per attack that connects.
const ATTACKS := {
    Attack.QUICK_1: {"startup": 0.05, "active": 0.08, "recovery": 0.13, "damage": 12, "gain": 8, "box": Rect2(-6, -60, 78, 50)},
    Attack.QUICK_2: {"startup": 0.05, "active": 0.08, "recovery": 0.13, "damage": 14, "gain": 8, "box": Rect2(-6, -66, 82, 56)},
    Attack.QUICK_3: {"startup": 0.09, "active": 0.10, "recovery": 0.28, "damage": 22, "gain": 12, "box": Rect2(-6, -74, 96, 70)},
    Attack.HEAVY: {"startup": 0.28, "active": 0.10, "recovery": 0.42, "damage": 38, "gain": 18, "box": Rect2(-10, -96, 115, 96)},
    Attack.AIR: {"startup": 0.04, "active": 0.16, "recovery": 0.16, "damage": 16, "gain": 10, "box": Rect2(-34, -84, 116, 92)},
    Attack.DOWN: {"startup": 0.10, "active": 10.0, "recovery": 0.30, "damage": 24, "gain": 12, "box": Rect2(-26, -14, 52, 56)},
    Attack.COUNTER: {"startup": 0.03, "active": 0.12, "recovery": 0.20, "damage": 30, "gain": 20, "box": Rect2(-10, -82, 140, 82)},
    Attack.ECHO: {"startup": 0.18, "active": 0.25, "recovery": 0.32, "damage": 40, "gain": 0, "box": Rect2(10, -110, 340, 110)},
}
const COMBO_GRACE := 0.25
const COUNTER_WINDOW := 0.55
const PERFECT_COUNTER_WINDOW := 0.90
const PERFECT_COUNTER_BONUS := 15
const STAGGER_BONUS := 10
const DOWN_SPEED := 900.0
const POGO_FORCE := -430.0
const HEAVY_MOVE_FACTOR := 0.35
const MAX_ENERGY := 100
const ECHO_COST := 50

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

var attack: int = Attack.NONE
var attack_time: float = 0.0
var hit_targets: Dictionary = {}
var combo_queued: bool = false
var combo_next: int = Attack.QUICK_1
var combo_grace: float = 0.0
var down_used: bool = false
var counter_timer: float = 0.0
var counter_damage_bonus: int = 0
var energy: int = 0

# Inherited abilities are unlocked by restoring their matching Shore memories.
var horizontal_limit: float = 1280.0
var exploring: bool = true

var legacy_flow_unlocked: bool = false
var legacy_break_unlocked: bool = false
var legacy_echo_unlocked: bool = false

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
var heavy_requested: bool = false
var echo_requested: bool = false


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
            heavy_requested = true
        KEY_I:
            parry_requested = true
        KEY_L:
            echo_requested = true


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

    if direction != 0.0 and dash_timer <= 0.0 and attack == Attack.NONE:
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

    if heavy_requested:
        try_heavy()

    if echo_requested:
        try_echo()

    if dash_timer > 0.0:
        velocity.x = dash_direction * DASH_SPEED
        velocity.y = 0.0
    else:
        var target_speed := direction * MOVE_SPEED
        if attack == Attack.HEAVY:
            target_speed *= HEAVY_MOVE_FACTOR
        var acceleration := DECELERATION if direction == 0.0 else ACCELERATION

        velocity.x = move_toward(
            velocity.x,
            target_speed,
            acceleration * delta
        )

        if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
            perform_jump()

        velocity.y += GRAVITY * delta

        if attack == Attack.COUNTER and not is_attack_recovering():
            velocity.x = facing * 520.0
        elif attack == Attack.DOWN and not is_attack_recovering():
            velocity.x = 0.0
            velocity.y = DOWN_SPEED if attack_time >= ATTACKS[Attack.DOWN].startup else 0.0

    if not Input.is_key_pressed(KEY_SPACE):
        if velocity.y < -300.0:
            velocity.y = -300.0

    move_and_slide()

    global_position.x = clampf(global_position.x, MIN_X, horizontal_limit - 25.0)

    if is_on_floor():
        down_used = false
        if attack == Attack.DOWN and not is_attack_recovering() and attack_time >= ATTACKS[Attack.DOWN].startup:
            end_active_phase()
            slammed.emit(global_position)

    if global_position.y > FALL_LIMIT_Y:
        fell_out_of_bounds.emit()

    clear_input_requests()
    queue_redraw()


func update_timers(delta: float) -> void:
    dash_timer = maxf(0.0, dash_timer - delta)
    dash_cooldown = maxf(0.0, dash_cooldown - delta)

    update_attack(delta)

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
    heavy_requested = false
    echo_requested = false


func perform_jump() -> void:
    velocity.y = JUMP_FORCE
    coyote_timer = 0.0
    jump_buffer_timer = 0.0
    jumped.emit(global_position)


func try_dash() -> void:
    if not legacy_flow_unlocked:
        skill_notice.emit("Tide Step — restore the first memory.")
        return
    if dash_cooldown > 0.0 or dash_timer > 0.0:
        return

    cancel_attack()
    dash_direction = facing
    dash_timer = DASH_DURATION
    dash_cooldown = DASH_COOLDOWN
    invulnerability = maxf(invulnerability, DASH_DURATION)
    parry_timer = 0.0
    dashed.emit(global_position + Vector2(0, -25))


# J: counter after a parry, air attack while airborne, otherwise the 3-hit chain.
func try_attack() -> void:
    if dash_timer > 0.0 or parry_timer > 0.0:
        return

    if attack != Attack.NONE:
        # One press is remembered for the next link of the chain.
        if attack == Attack.QUICK_1 or attack == Attack.QUICK_2:
            combo_queued = true
        return

    if counter_timer > 0.0:
        counter_timer = 0.0
        start_attack(Attack.COUNTER)
    elif not is_on_floor():
        start_attack(Attack.AIR)
    else:
        start_attack(combo_next if combo_grace > 0.0 else Attack.QUICK_1)


# K: heavy on the ground, down strike (once per airtime) in the air.
func try_heavy() -> void:
    if not legacy_break_unlocked:
        skill_notice.emit("Bellbreaker — restore the second memory.")
        return
    if dash_timer > 0.0 or parry_timer > 0.0 or attack != Attack.NONE:
        return

    if is_on_floor():
        start_attack(Attack.HEAVY)
    elif not down_used:
        down_used = true
        start_attack(Attack.DOWN)


# L: spends energy on a forward wave.
func try_echo() -> void:
    if not legacy_echo_unlocked:
        skill_notice.emit("Echo Wave — restore the third memory.")
        return
    if dash_timer > 0.0 or parry_timer > 0.0 or attack != Attack.NONE:
        return
    if energy < ECHO_COST:
        skill_notice.emit("Echo Wave needs %d energy." % ECHO_COST)
        return
    energy -= ECHO_COST
    echo_cast.emit(global_position + Vector2(0, -35), facing)
    if not exploring:
        start_attack(Attack.ECHO)


func start_attack(kind: int) -> void:
    attack = kind
    attack_time = 0.0
    hit_targets.clear()
    combo_queued = false
    combo_grace = 0.0


func update_attack(delta: float) -> void:
    counter_timer = maxf(0.0, counter_timer - delta)

    if attack == Attack.NONE:
        combo_grace = maxf(0.0, combo_grace - delta)
        return

    attack_time += delta
    var data: Dictionary = ATTACKS[attack]
    var active_end: float = data.startup + data.active
    var chains := attack == Attack.QUICK_1 or attack == Attack.QUICK_2

    # A queued hit may skip the second half of the recovery.
    if chains and combo_queued and attack_time >= active_end + data.recovery * 0.5:
        start_attack(attack + 1)
    elif attack_time >= active_end + data.recovery:
        var next := attack + 1 if chains else Attack.QUICK_1
        cancel_attack()
        if next != Attack.QUICK_1:
            combo_next = next
            combo_grace = COMBO_GRACE


func cancel_attack() -> void:
    attack = Attack.NONE
    attack_time = 0.0
    combo_queued = false
    combo_grace = 0.0


func is_attack_active() -> bool:
    if attack == Attack.NONE:
        return false

    var data: Dictionary = ATTACKS[attack]
    return attack_time >= data.startup and attack_time < data.startup + data.active


func is_attack_recovering() -> bool:
    return attack != Attack.NONE and attack_time >= ATTACKS[attack].startup + ATTACKS[attack].active


func end_active_phase() -> void:
    attack_time = ATTACKS[attack].startup + ATTACKS[attack].active


func get_attack_box() -> Rect2:
    var box: Rect2 = ATTACKS[attack].box

    # The echo wave travels outward during its active time.
    if attack == Attack.ECHO:
        var data: Dictionary = ATTACKS[attack]
        box.size.x *= clampf((attack_time - data.startup) / data.active + 0.2, 0.0, 1.0)

    if facing < 0.0:
        box.position.x = -box.end.x

    box.position += global_position
    return box


# True only once per target per attack. Records the hit.
func try_register_hit(target: Object, hurtbox: Rect2) -> bool:
    if not is_attack_active() or hit_targets.has(target.get_instance_id()):
        return false

    if not get_attack_box().intersects(hurtbox):
        return false

    if hit_targets.is_empty():
        energy = mini(MAX_ENERGY, energy + ATTACKS[attack].gain)

    hit_targets[target.get_instance_id()] = true
    return true


func get_attack_damage(target_staggered: bool) -> int:
    var damage: int = ATTACKS[attack].damage

    if attack == Attack.COUNTER:
        damage += counter_damage_bonus

    if target_staggered:
        damage += STAGGER_BONUS

    return damage


func pogo() -> void:
    end_active_phase()
    cancel_attack()
    velocity.y = POGO_FORCE


func try_parry() -> void:
    if parry_cooldown > 0.0 or dash_timer > 0.0 or attack != Attack.NONE:
        return

    parry_timer = PARRY_WINDOW
    parry_cooldown = PARRY_COOLDOWN
    parry_age = 0.0


func is_parrying() -> bool:
    return parry_timer > 0.0


func is_perfect_parry() -> bool:
    return parry_timer > 0.0 and parry_age <= PERFECT_WINDOW


func consume_normal_parry() -> void:
    parry_timer = 0.0
    invulnerability = 0.20
    open_counter(COUNTER_WINDOW, 0, 12)


func consume_perfect_parry() -> void:
    parry_timer = 0.0
    parry_cooldown = 0.0
    invulnerability = 0.35
    open_counter(PERFECT_COUNTER_WINDOW, PERFECT_COUNTER_BONUS, 30)


func open_counter(window: float, bonus: int, gain: int) -> void:
    counter_timer = window
    counter_damage_bonus = bonus
    energy = mini(MAX_ENERGY, energy + gain)


func is_invulnerable() -> bool:
    return dash_timer > 0.0 or invulnerability > 0.0


func take_damage(amount: int, source_position: Vector2, source_facing: float) -> void:
    if dead or is_invulnerable():
        return

    cancel_attack()
    counter_timer = 0.0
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
    cancel_attack()
    counter_timer = 0.0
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
    cancel_attack()
    jump_buffer_timer = 0.0
    coyote_timer = COYOTE_TIME
    queue_redraw()


func set_inheritance_unlocks(flow: bool, break_legacy: bool, echo: bool) -> void:
    legacy_flow_unlocked = flow
    legacy_break_unlocked = break_legacy
    legacy_echo_unlocked = echo


func reset_combat_state() -> void:
    hp = MAX_HP
    dead = false
    velocity = Vector2.ZERO
    facing = 1.0

    dash_timer = 0.0
    dash_cooldown = 0.0

    cancel_attack()
    combo_next = Attack.QUICK_1
    hit_targets.clear()
    down_used = false
    counter_timer = 0.0
    energy = 0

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

    draw_weapon()

    if counter_timer > 0.0:
        draw_string(ThemeDB.fallback_font, Vector2(-24, -72), "J  !", HORIZONTAL_ALIGNMENT_CENTER, 48, 18, Color("#ffdd79"))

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


func draw_arc_facing(center: Vector2, radius: float, from: float, to: float, color: Color, width: float) -> void:
    if facing < 0.0:
        draw_arc(center, radius, PI - to, PI - from, 24, color, width)
    else:
        draw_arc(center, radius, from, to, 24, color, width)


func draw_weapon() -> void:
    var side := Vector2(facing, 1.0)
    var hand := Vector2(13, -30) * side
    var tip := hand + Vector2(25, -32) * side
    var blade := Color("#caf6f2")
    var width := 4.0
    var active := is_attack_active()
    var winding: bool = attack != Attack.NONE and attack_time < ATTACKS[attack].startup

    match attack:
        Attack.QUICK_1, Attack.QUICK_2, Attack.QUICK_3:
            tip = hand + Vector2(62, -4) * side
            if active and attack == Attack.QUICK_1:
                draw_arc_facing(hand, 58.0, -1.1, 0.6, Color("#d0fff6"), 4.0)
            elif active and attack == Attack.QUICK_2:
                draw_arc_facing(hand, 66.0, -0.6, 1.1, Color("#8fe8ff"), 5.0)
            elif active:
                draw_arc_facing(hand, 80.0, -1.4, 1.2, Color("#ffffff"), 10.0)
        Attack.HEAVY:
            width = 9.0
            blade = Color("#ffb45e")
            if winding:
                tip = hand + Vector2(-40, -58) * side
                draw_circle(tip, 4.0 + attack_time * 30.0, Color(1.0, 0.6, 0.2, 0.55))
            else:
                tip = hand + Vector2(70, 22) * side
                if active:
                    draw_arc_facing(hand, 90.0, -1.9, 0.7, Color("#ff9a3c"), 16.0)
        Attack.AIR:
            tip = hand + Vector2(48, 8) * side
            if active:
                draw_arc(Vector2(0, -32), 54.0, attack_time * 30.0, attack_time * 30.0 + 4.6, 28, Color("#79b8ff"), 6.0)
        Attack.DOWN:
            hand = Vector2(0, -22)
            tip = Vector2(0, 30)
            width = 8.0
            blade = Color("#d7b4ff")
            if not winding and not is_attack_recovering():
                for x in [-20.0, 20.0]:
                    draw_line(Vector2(x, -75), Vector2(x, -10), Color(0.75, 0.55, 1.0, 0.7), 3.0)
        Attack.COUNTER:
            tip = hand + Vector2(112, -2) * side
            blade = Color("#ffdd79")
            width = 8.0
            if active:
                draw_line(hand + Vector2(0, -9), tip + Vector2(-12, -9) * side, Color(1, 0.9, 0.5, 0.6), 3.0)
                draw_line(hand + Vector2(0, 9), tip + Vector2(-12, 9) * side, Color(1, 0.9, 0.5, 0.6), 3.0)
        Attack.ECHO:
            tip = hand + Vector2(30, 0) * side
            blade = Color("#77ffed")
            if winding:
                draw_arc(Vector2(0, -35), 60.0 - attack_time * 180.0, 0.0, TAU, 32, blade, 3.0)
            elif active:
                var reach := get_attack_box().size.x
                for i in 3:
                    draw_arc_facing(Vector2(0, -48), maxf(12.0, reach - i * 34.0), -0.3, 0.3, Color(0.47, 1.0, 0.93, 1.0 - i * 0.3), 9.0 - i * 2.0)

    draw_line(hand, tip, blade, width)
