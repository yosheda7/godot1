extends CharacterBody2D

# ============================================================
# THE HOLLOW TIDE
# THE TIDEKEEPER BOSS CONTROLLER
# ============================================================

signal attack_landed(damage: int, heavy: bool, pattern: int)
signal defeated
signal phase_shifted

enum State {
    IDLE,
    CHASE,
    TELEGRAPH,
    ATTACK,
    RECOVERY,
    STAGGER,
    DEAD
}

const MAX_HP := 180

const CHASE_SPEED := 145.0
const CHASE_STOP_DISTANCE := 115.0

const MIN_X := 40.0
const MAX_X := 1240.0

const IDLE_DURATION := 1.0
const NORMAL_TELEGRAPH_TIME := 0.60
const HEAVY_TELEGRAPH_TIME := 0.95
const ATTACK_ACTIVE_TIME := 0.18
const NORMAL_RECOVERY_TIME := 0.55
const HEAVY_RECOVERY_TIME := 0.90
const PARRY_RECOVERY_TIME := 0.45
const HEAVY_INTERRUPT_TIME := 0.50
const ECHO_STUN_TIME := 0.70
const ECHO_KNOCKBACK := 90.0
const STAGGER_DURATION := 1.45

const NORMAL_ATTACK_RANGE := 145.0
const HEAVY_ATTACK_RANGE := 175.0
const ATTACK_VERTICAL_TOLERANCE := 85.0

const NORMAL_DAMAGE := 16
const HEAVY_DAMAGE := 28

var hp: int = MAX_HP
var state: int = State.IDLE
var state_timer: float = IDLE_DURATION
var facing: float = -1.0

var hit_done: bool = false
var flash_timer: float = 0.0

var heavy_attack: bool = false
var attack_index: int = 0
var phase_two := false
var pattern_id := 0
var telegraph_duration := NORMAL_TELEGRAPH_TIME

var combat_memory: Array[int] = [0, 0]
var active: bool = false


func _ready() -> void:
    collision_layer = 4
    collision_mask = 0


func reset_for_encounter(spawn_position: Vector2) -> void:
    global_position = spawn_position
    velocity = Vector2.ZERO
    hp = MAX_HP
    state = State.IDLE
    state_timer = IDLE_DURATION
    facing = -1.0
    hit_done = false
    flash_timer = 0.0
    heavy_attack = false
    attack_index = 0
    phase_two = false
    pattern_id = 0
    telegraph_duration = NORMAL_TELEGRAPH_TIME
    active = true
    visible = true
    queue_redraw()


func deactivate() -> void:
    active = false
    state = State.IDLE
    visible = false
    queue_redraw()


func tick(delta: float, player_position: Vector2) -> void:
    if not active or state == State.DEAD:
        return

    flash_timer = maxf(0.0, flash_timer - delta)
    state_timer = maxf(0.0, state_timer - delta)

    var distance_x := player_position.x - global_position.x

    match state:
        State.IDLE:
            if state_timer <= 0.0:
                state = State.CHASE

        State.CHASE:
            if absf(distance_x) > 1.0:
                facing = signf(distance_x)

            if absf(distance_x) > CHASE_STOP_DISTANCE:
                global_position.x += facing * CHASE_SPEED * delta
                global_position.x = clampf(global_position.x, MIN_X, MAX_X)
            else:
                begin_telegraph()

        State.TELEGRAPH:
            if state_timer <= 0.0:
                state = State.ATTACK
                state_timer = ATTACK_ACTIVE_TIME
                hit_done = false
                if pattern_id == 2:
                    global_position.x = clampf(global_position.x + facing * 35.0, MIN_X, MAX_X)

        State.ATTACK:
            check_attack(player_position)

            if state != State.ATTACK:
                queue_redraw()
                return

            if state_timer <= 0.0:
                state = State.RECOVERY
                state_timer = HEAVY_RECOVERY_TIME if heavy_attack else NORMAL_RECOVERY_TIME

        State.RECOVERY:
            if state_timer <= 0.0:
                state = State.CHASE

        State.STAGGER:
            if state_timer <= 0.0:
                state = State.CHASE

    queue_redraw()


func begin_telegraph() -> void:
    state = State.TELEGRAPH
    if phase_two:
        var cycle: Array[int] = [0, 2, 1]
        pattern_id = cycle[attack_index % cycle.size()]
    else:
        pattern_id = 1 if attack_index % 3 == 2 else 0
    heavy_attack = pattern_id != 0
    attack_index += 1
    telegraph_duration = 0.72 if pattern_id == 2 else (HEAVY_TELEGRAPH_TIME if heavy_attack else NORMAL_TELEGRAPH_TIME)
    state_timer = telegraph_duration


func get_attack_range() -> float:
    if pattern_id == 2:
        return HEAVY_ATTACK_RANGE + 25.0
    return HEAVY_ATTACK_RANGE if heavy_attack else NORMAL_ATTACK_RANGE


func get_attack_damage() -> int:
    return HEAVY_DAMAGE if heavy_attack else NORMAL_DAMAGE


func get_current_attack_pattern() -> int:
    return 1 if heavy_attack else 0


func has_combat_memory() -> bool:
    return combat_memory[get_current_attack_pattern()] > 0


func check_attack(player_position: Vector2) -> void:
    if hit_done:
        return

    var difference := player_position - global_position

    if absf(difference.x) > get_attack_range():
        return

    if absf(difference.y) > ATTACK_VERTICAL_TOLERANCE:
        return

    if difference.x * facing < -12.0:
        return

    hit_done = true
    attack_landed.emit(get_attack_damage(), heavy_attack, get_current_attack_pattern())


func is_staggered() -> bool:
    return state == State.STAGGER


func is_dead() -> bool:
    return state == State.DEAD


func take_damage(amount: int) -> bool:
    if state == State.DEAD:
        return false
    hp = maxi(0, hp - amount)
    flash_timer = 0.12
    if hp <= 0:
        die()
        return true
    if not phase_two and hp <= MAX_HP / 2:
        phase_two = true
        phase_shifted.emit()
    queue_redraw()
    return false


func get_hurtbox() -> Rect2:
    return Rect2(global_position + Vector2(-32, -100), Vector2(64, 100))


# A heavy blow breaks a light wind-up. The boss's own heavy attack cannot be broken.
func apply_heavy_hit() -> void:
    if state == State.TELEGRAPH and not heavy_attack:
        state = State.RECOVERY
        state_timer = HEAVY_INTERRUPT_TIME
        queue_redraw()


func apply_echo_hit(direction: float) -> void:
    global_position.x = clampf(global_position.x + direction * ECHO_KNOCKBACK, MIN_X, MAX_X)
    # Keep a longer stagger from a perfect parry intact.
    if state != State.STAGGER:
        state = State.RECOVERY
        state_timer = ECHO_STUN_TIME
    queue_redraw()


func apply_normal_parry() -> void:
    state = State.RECOVERY
    state_timer = PARRY_RECOVERY_TIME
    queue_redraw()


func apply_perfect_parry(pattern: int) -> void:
    state = State.STAGGER
    state_timer = STAGGER_DURATION
    if pattern >= 0 and pattern < combat_memory.size():
        combat_memory[pattern] += 1
    queue_redraw()


func die() -> void:
    state = State.DEAD
    hit_done = true
    queue_redraw()
    defeated.emit()


const CreatureArt = preload("res://scripts/procedural_creatures.gd")


func _draw() -> void:
    if active and state != State.DEAD:
        var warning := state_timer / maxf(telegraph_duration, 0.01)
        CreatureArt.keeper(self, facing, phase_two, state, warning, flash_timer)