extends Node2D

signal struck(damage: int)

enum State { PATROL, WARNING, STRIKE, REST, STUN, DEAD }

var kind := 0
var hp := 36
var state: int = State.PATROL
var timer := 0.0
var home_x := 0.0
var facing := -1.0
var travel := 1.0
var hit_sent := false
var flash := 0.0


func configure(enemy_kind: int) -> void:
    kind = enemy_kind
    hp = 48 if kind == 1 else 36
    home_x = position.x


func is_dead() -> bool:
    return state == State.DEAD


func get_hurtbox() -> Rect2:
    return Rect2(global_position + Vector2(-24, -78), Vector2(48, 78))


func stun(duration: float) -> void:
    if is_dead():
        return
    state = State.STUN
    timer = duration


func receive_hit(amount: int, heavy: bool, echo: bool) -> void:
    if is_dead():
        return
    var armored := kind == 1 and state == State.WARNING
    var actual := maxi(1, amount / 3) if armored and not heavy and not echo else amount
    hp = maxi(0, hp - actual)
    flash = 0.12
    if hp == 0:
        state = State.DEAD
        visible = false
        return
    if echo or (heavy and (kind == 0 or state == State.WARNING)):
        stun(0.9)
    elif not armored and state != State.STRIKE:
        state = State.REST
        timer = 0.22
    queue_redraw()


func tick(delta: float, target: Vector2) -> void:
    if is_dead():
        return
    flash = maxf(0.0, flash - delta)
    timer = maxf(0.0, timer - delta)
    var dx := target.x - global_position.x
    match state:
        State.PATROL:
            if absf(dx) < (150.0 if kind == 1 else 120.0) and absf(target.y - global_position.y) < 65.0:
                facing = signf(dx) if absf(dx) > 1 else facing
                state = State.WARNING
                timer = 0.95 if kind == 1 else 0.52
            elif kind == 0:
                position.x += travel * 62.0 * delta
                if absf(position.x - home_x) > 60.0:
                    travel *= -1.0
                facing = travel
        State.WARNING:
            if timer <= 0.0:
                state = State.STRIKE
                timer = 0.16
                hit_sent = false
        State.STRIKE:
            if kind == 0:
                position.x = clampf(position.x + facing * 135.0 * delta, home_x - 75, home_x + 75)
            var reach := 145.0 if kind == 1 else 95.0
            if not hit_sent and dx * facing >= -12.0 and absf(dx) <= reach and absf(target.y - global_position.y) < 65.0:
                hit_sent = true
                struck.emit(19 if kind == 1 else 12)
            if timer <= 0.0:
                state = State.REST
                timer = 1.05 if kind == 1 else 0.6
        State.REST, State.STUN:
            if timer <= 0.0:
                state = State.PATROL
    queue_redraw()


func _draw() -> void:
    if is_dead():
        return
    var shell := Color("#657977") if kind == 1 else Color("#46616c")
    if flash > 0.0:
        shell = Color("#e0d8ae")
    draw_ground_shadow()
    draw_colored_polygon(PackedVector2Array([Vector2(-21, -5), Vector2(-25, -48), Vector2(-13, -71), Vector2(13, -71), Vector2(24, -44), Vector2(21, -5)]), shell)
    draw_circle(Vector2(0, -56), 12, Color("#22363f"))
    draw_circle(Vector2(facing * 5, -57), 4, Color("#b9d7bc"))
    if kind == 1:
        draw_arc(Vector2(0, -48), 29, PI, TAU, 24, Color("#a99570"), 5.0)
    if state == State.WARNING:
        draw_arc(Vector2(0, -43), 35 if kind == 0 else 44, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - timer / (0.95 if kind == 1 else 0.52)), 32, Color("#f2ad70"), 3.0)
    if state == State.STRIKE:
        draw_arc(Vector2(facing * 30, -34), 55, -0.7 if facing > 0 else PI - 0.7, 0.7 if facing > 0 else PI + 0.7, 24, Color("#efaa77"), 4.0)


func draw_ground_shadow() -> void:
    draw_set_transform(Vector2(0, -1), 0.0, Vector2(1, 0.22))
    draw_circle(Vector2.ZERO, 28, Color(0.02, 0.07, 0.09, 0.55))
    draw_set_transform(Vector2.ZERO)
