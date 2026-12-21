extends CharacterBody2D
var facing := 1.0
var coyote := 0.0
var buffer := 0.0
var dash_time := 0.0
var dash_cd := 0.0
var air_dash := true
var age := 0.0
var trail: Array[Vector2] = []
var locked := false
var follow_camera: Camera2D

func _ready() -> void:
    var shape := CollisionShape2D.new()
    var capsule := CapsuleShape2D.new()
    capsule.radius = 13
    capsule.height = 58
    shape.shape = capsule
    add_child(shape)
    follow_camera = Camera2D.new()
    var camera := follow_camera
    camera.name = "FollowCamera"
    camera.position_smoothing_enabled = true
    camera.position_smoothing_speed = 9
    camera.limit_left = 0
    camera.limit_right = 4900
    camera.limit_top = 0
    camera.limit_bottom = 720
    add_child(camera)
    camera.make_current()
    bind_key("left_move", KEY_A)
    bind_key("right_move", KEY_D)
    bind_key("jump", KEY_SPACE)
    bind_key("dash", KEY_SHIFT)
    bind_key("interact", KEY_E)
    bind_key("reset", KEY_R)
    bind_key("action", KEY_J)
    bind_key("parry", KEY_K)

func snap_camera() -> void:
    if not is_inside_tree():
        return
    if not is_instance_valid(follow_camera):
        push_warning("Player follow camera is unavailable.")
        return
    if not follow_camera.is_inside_tree() or follow_camera.is_queued_for_deletion():
        return
    follow_camera.enabled = true
    follow_camera.make_current()
    follow_camera.reset_smoothing()
    follow_camera.force_update_scroll()

func bind_key(action: String, key: Key) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)
        var ev := InputEventKey.new()
        ev.keycode = key
        InputMap.action_add_event(action, ev)

func _physics_process(dt: float) -> void:
    age += dt
    if locked:
        queue_redraw()
        return
    var grounded := is_on_floor()
    coyote = 0.10 if grounded else maxf(0, coyote-dt)
    if grounded:
        air_dash = true
    buffer = 0.12 if Input.is_action_just_pressed("jump") else maxf(0,buffer-dt)
    dash_cd = maxf(0,dash_cd-dt)
    var axis := Input.get_axis("left_move","right_move")
    if axis != 0:
        facing = signf(axis)
    if Input.is_action_just_pressed("dash") and dash_cd <= 0 and (grounded or air_dash):
        dash_time = 0.14
        dash_cd = 0.32
        if not grounded:
            air_dash = false
    if dash_time > 0:
        dash_time = maxf(0,dash_time-dt)
        velocity = Vector2(facing*1050,0)
        trail.push_front(global_position)
    else:
        var accel := 2800.0 if grounded else 1900.0
        if axis == 0 and grounded:
            accel = 3200
        velocity.x = move_toward(velocity.x,axis*340,accel*dt)
        velocity.y = minf(velocity.y+1900*dt,1050)
        if buffer > 0 and coyote > 0:
            velocity.y = -680
            buffer = 0
            coyote = 0
        if Input.is_action_just_released("jump") and velocity.y < -250:
            velocity.y = -250
    if trail.size() > 7:
        trail.pop_back()
    if dash_time <= 0 and trail.size() > 0:
        trail.pop_back()
    move_and_slide()
    if global_position.y > 850:
        get_parent().call("respawn")
    queue_redraw()

func _draw() -> void:
    for p in trail:
        draw_circle(to_local(p),17,Color(0.39,0.90,0.83,0.18))
    draw_set_transform(Vector2.ZERO,0,Vector2(facing,1))
    var sway := sin(age*9)*5
    draw_colored_polygon(PackedVector2Array([Vector2(-8,-17),Vector2(-44,-8+sway),Vector2(-62,1+sway),Vector2(-32,-1),Vector2(-12,-8)]),Color("#d7b778"))
    draw_colored_polygon(PackedVector2Array([Vector2(-13,-15),Vector2(11,-15),Vector2(16,23),Vector2(-18,23)]),Color("#174958"))
    draw_circle(Vector2(0,-23),14,Color("#e2ded1"))
    draw_line(Vector2(3,-33),Vector2(1,-16),Color("#63e6d3"),3)
    draw_circle(Vector2(1,-4),5,Color("#63e6d3"))
    draw_line(Vector2(-8,17),Vector2(-11,28),Color("#e2ded1"),5)
    draw_line(Vector2(8,17),Vector2(11,28),Color("#e2ded1"),5)
    draw_set_transform(Vector2.ZERO)


