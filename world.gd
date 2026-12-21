extends Node2D
var platforms: Array[Rect2] = [
    Rect2(0,560,680,160),Rect2(820,560,660,160),
    Rect2(1600,560,680,160),Rect2(2380,560,620,160),
    Rect2(410,440,170,20),Rect2(700,470,110,20),
    Rect2(1090,400,190,20),Rect2(1480,460,110,20),
    Rect2(1860,420,160,20),Rect2(2290,460,110,20)
]
var sites: Array[Vector2] = [Vector2(340,525),Vector2(1010,525),Vector2(1790,525)]
var lines: Array[String] = [
    "The well remembers water. You remember a voice calling someone else's name.",
    "A ledger records the Returning. Each restored life cost a living person's memories.",
    "A letter signed Lyra: I will draw the sea away before they take another life."
]
var collected: Array[bool] = [false,false,false]
var anchor := Vector2(140,530)
var in_arena := false
var phase := "idle"
var phase_time := 0.0
var parry_time := 0.0
var parry_cd := 0.0
var action_cd := 0.0
var invuln := 0.0
var player_hp := 6
var target_hp := 60
var energy := 0
var memory_ready := false
var counter_ready := false
var memory_time := 0.0
var result := ""
var notice := ""
var notice_time := 0.0
var elapsed := 0.0
var panel_open := false
var finished := false
var title: Label
var status: Label
var prompt: Label
var panel: ColorRect
var text_label: Label
@onready var player = $Player

func _ready() -> void:
    platforms.append(Rect2(3100,560,1800,160))
    platforms.append(Rect2(-35,-500,35,1400))
    platforms.append(Rect2(4800,-500,35,1400))
    platforms.append(Rect2(3000,-500,35,1400))
    platforms.append(Rect2(3090,-500,25,1400))
    for rect in platforms:
        var body := StaticBody2D.new()
        body.position = rect.get_center()
        var collider := CollisionShape2D.new()
        var shape := RectangleShape2D.new()
        shape.size = rect.size
        collider.shape = shape
        body.add_child(collider)
        add_child(body)
    var layer := CanvasLayer.new()
    add_child(layer)
    title = make_label(layer,Vector2(28,16),22,"THE HOLLOW TIDE")
    status = make_label(layer,Vector2(28,47),16,"")
    prompt = make_label(layer,Vector2(28,678),17,"")
    panel = ColorRect.new()
    panel.color = Color("#102637")
    panel.position = Vector2(120,490)
    panel.size = Vector2(1040,150)
    panel.visible = false
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(panel)
    text_label = make_label(panel,Vector2(24,18),20,"")
    text_label.size = Vector2(990,115)
    text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    load_progress()
    update_hud()

func make_label(parent: Node, at: Vector2, font_size: int, value: String) -> Label:
    var label := Label.new()
    label.position = at
    label.text = value
    label.add_theme_font_size_override("font_size",font_size)
    label.add_theme_color_override("font_color",Color("#e2ded1"))
    label.add_theme_color_override("font_shadow_color",Color("#080e16"))
    label.add_theme_constant_override("shadow_offset_x",2)
    label.add_theme_constant_override("shadow_offset_y",2)
    parent.add_child(label)
    return label

func _physics_process(dt: float) -> void:
    elapsed += dt
    notice_time = maxf(0,notice_time-dt)
    if Input.is_action_just_pressed("interact"):
        if panel_open:
            panel_open = false
        elif in_arena and result != "":
            if result == "dead":
                start_arena()
            else:
                leave_arena()
        else:
            interact_nearby()
        player.locked = panel_open or result != ""
    if Input.is_action_just_pressed("reset") and not panel_open:
        if in_arena:
            start_arena()
        else:
            respawn()
    if in_arena and result == "" and not panel_open:
        tick_encounter(dt)
    update_hud()
    queue_redraw()

func relocate(p: Vector2) -> void:
    if not is_instance_valid(player):
        push_error("Cannot relocate: player is unavailable.")
        return
    if not player.is_inside_tree() or player.is_queued_for_deletion():
        push_error("Cannot relocate: player is outside the active scene.")
        return
    if not p.is_finite():
        push_error("Cannot relocate: destination is invalid.")
        return
    player.global_position = p
    player.velocity = Vector2.ZERO
    player.dash_time = 0
    player.air_dash = true
    player.locked = false
    player.snap_camera()

func start_arena() -> void:
    in_arena = true
    panel_open = false
    result = ""
    phase = "idle"
    phase_time = 1.0
    parry_time = 0
    parry_cd = 0
    action_cd = 0
    invuln = 0
    player_hp = 6
    target_hp = 60
    energy = 0
    memory_ready = false
    counter_ready = false
    memory_time = 0
    notice = "Observe the sentinel's warning."
    notice_time = 2
    relocate(Vector2(3340,530))

func leave_arena() -> void:
    in_arena = false
    result = ""
    panel_open = false
    relocate(Vector2(2700,530))

func tick_encounter(dt: float) -> void:
    parry_time = maxf(0,parry_time-dt)
    parry_cd = maxf(0,parry_cd-dt)
    action_cd = maxf(0,action_cd-dt)
    invuln = maxf(0,invuln-dt)
    memory_time = maxf(0,memory_time-dt)
    if Input.is_action_just_pressed("parry") and parry_cd <= 0:
        parry_time = 0.12
        parry_cd = 0.4
    if Input.is_action_just_pressed("action") and action_cd <= 0:
        action_cd = 0.35
        if absf(player.global_position.x-4050) < 105 and absf(player.global_position.y-530) < 65:
            target_hp = maxi(0,target_hp-(21 if counter_ready else 12))
            if counter_ready:
                memory_time = 0.25
                counter_ready = false
            if target_hp == 0:
                result = "won"
                player.locked = true
                return
    if memory_time > 0 and memory_time <= dt:
        if absf(player.global_position.x-4050) > 105:
            target_hp = maxi(0,target_hp-18)
            notify_event("Memory echo")
            if target_hp == 0:
                result = "won"
                player.locked = true
                return
    phase_time -= dt
    if phase_time > 0:
        return
    match phase:
        "idle":
            phase = "warning"
            phase_time = 0.8
        "warning":
            phase = "active"
            phase_time = 0.14
            var in_range: bool = absf(player.global_position.x-4050) < 150 and absf(player.global_position.y-530) < 60
            var facing_target: bool = (4050-player.global_position.x)*player.facing > 0
            if in_range:
                if parry_time > 0 and facing_target:
                    energy = mini(100,energy+25)
                    counter_ready = true
                    memory_ready = true
                    notify_event("PERFECT PARRY")
                    phase = "recovery"
                    phase_time = 0.65
                elif player.dash_time <= 0 and invuln <= 0:
                    player_hp -= 1
                    invuln = 0.8
                    notify_event("Hit  /  move away or parry")
                    if player_hp <= 0:
                        result = "dead"
                        player.locked = true
        "active":
            phase = "recovery"
            phase_time = 0.65
        "recovery":
            phase = "idle"
            phase_time = 1.0

func notify_event(value: String) -> void:
    notice = value
    notice_time = 1.2

func interact_nearby() -> void:
    if not in_arena and player.global_position.distance_to(Vector2(2820,530)) < 80:
        start_arena()
        return
    for i in range(sites.size()):
        if player.global_position.distance_to(sites[i]) < 75:
            collected[i] = true
            show_panel("MEMORY " + str(i+1) + " / 3\n" + lines[i])
            save_progress()
            return
    if player.global_position.distance_to(Vector2(2120,525)) < 80:
        anchor = Vector2(2120,525)
        save_progress()
        show_panel("MEMORY ANCHOR\nYour place in the world has been saved.")
    elif player.global_position.distance_to(Vector2(2820,525)) < 80:
        if collected[0] and collected[1] and collected[2]:
            finished = true
            save_progress()
            show_panel("THE DRY SHORE — COMPLETE\nYou are a new life made from borrowed memories. What you become is still yours to decide.")
        else:
            show_panel("THE SEALED GATE\nFind the three memories along the shore to open the gate.")

func show_panel(value: String) -> void:
    text_label.text = value + "\n[E] Close"
    panel_open = true

func update_hud() -> void:
    if in_arena:
        status.text = "SALT HUSK    /    Vitality " + str(player_hp) + "    /    Sentinel " + str(target_hp) + "    /    Echo " + str(energy)
        prompt.text = "A/D Move   Space Jump   Shift Dash   J Action   K Parry   R Retry"
        if result == "dead":
            prompt.text = "Defeated    /    E Retry"
        elif result == "won":
            prompt.text = "Victory    /    R Rematch    E Leave"
        elif notice_time > 0:
            prompt.text += "    |    " + notice
        panel.visible = false
        return
    var count := 0
    for found in collected:
        if found:
            count += 1
    status.text = "THE DRY SHORE     /     Memories  " + str(count) + " / 3"
    prompt.text = "A / D Move     Space Jump     Shift Dash     E Interact     R Return to anchor"
    if player.global_position.distance_to(Vector2(2820,530)) < 80:
        prompt.text = "E Enter arena"
    if panel_open:
        prompt.text = "E Close memory"
    panel.visible = panel_open

func respawn() -> void:
    if in_arena:
        start_arena()
        return
    panel_open = false
    relocate(anchor)

func save_progress() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("progress","memories",collected)
    cfg.set_value("progress","anchor",anchor)
    cfg.set_value("progress","finished",finished)
    cfg.save("user://tide.cfg")

func load_progress() -> void:
    var cfg := ConfigFile.new()
    if cfg.load("user://tide.cfg") != OK:
        return
    var saved = cfg.get_value("progress","memories",[])
    if saved.size() == 3:
        for i in range(3):
            collected[i] = bool(saved[i])
    var saved_anchor = cfg.get_value("progress","anchor",Vector2(140,530))
    anchor = Vector2(2120,525) if saved_anchor == Vector2(2120,525) else Vector2(140,530)
    finished = cfg.get_value("progress","finished",false)
    player.global_position = anchor

func _draw() -> void:
    draw_rect(Rect2(-1000,-500,6000,1800),Color("#080e16"))
    for i in range(30):
        draw_rect(Rect2(-1000,i*24,6000,25),Color("#080e16").lerp(Color("#174958"),float(i)/30))
    for x in range(170,3200,850):
        for j in range(7,0,-1):
            draw_circle(Vector2(x,155),55+j*12,Color(0.52,0.75,0.73,0.025))
        draw_circle(Vector2(x,155),52,Color("#769d9d"))
    for layer in range(3):
        for x in range(-100,3200,60):
            var h := 85+sin(x*0.014+layer)*45
            var base := 405.0+layer*48
            var col: Color = [Color("#1a3947"),Color("#15303e"),Color("#102734")][layer]
            draw_colored_polygon(PackedVector2Array([Vector2(x,base+50),Vector2(x+24,base-h),Vector2(x+65,base+50)]),col)
    for x in range(70,3000,180):
        var h := 90+sin(x*0.1)*36
        draw_rect(Rect2(x,560-h,23,h),Color("#0d202b"))
        draw_rect(Rect2(x-6,560-h,35,9),Color("#19313c"))
        draw_line(Vector2(x+8,568-h),Vector2(x+8,550),Color("#203a44"),2)
    for rect in platforms:
        draw_rect(rect,Color("#10212d"))
        draw_rect(Rect2(rect.position,Vector2(rect.size.x,5)),Color("#789693"))
        for x in range(int(rect.position.x)+9,int(rect.end.x)-8,22):
            draw_line(Vector2(x,rect.position.y+9),Vector2(x+7,rect.position.y+16),Color("#37505a"),2)
    for i in range(sites.size()):
        var p := sites[i]-Vector2(0,14)
        var col := Color("#856da8") if collected[i] else Color("#63e6d3")
        var y := sin(elapsed*2+i)*4
        draw_arc(p,22,0,TAU,32,Color(col,0.35),2)
        draw_colored_polygon(PackedVector2Array([p+Vector2(0,-16+y),p+Vector2(10,y),p+Vector2(0,16+y),p+Vector2(-10,y)]),col)
    if in_arena:
        var center := Vector2(4050,530)
        var hue := Color("#d7b778")
        if phase == "warning":
            hue = Color("#e86158")
            draw_arc(center-Vector2(0,35),40,0,TAU*(1-phase_time/0.8),32,hue,3)
        elif phase == "active":
            hue = Color("#e86158")
            draw_arc(center,150,PI,TAU,48,Color(hue,0.5),5)
        draw_circle(center-Vector2(0,32),30,hue)
        draw_rect(Rect2(4024,508,52,50),Color("#174958"))
        draw_circle(center-Vector2(0,32),9,Color("#63e6d3"))
    draw_circle(Vector2(2120,505),19,Color("#d7b778"))
    draw_arc(Vector2(2120,505),27,0,TAU,32,Color("#d7b778"),2)
    draw_rect(Rect2(2795,478,50,82),Color("#d7b778"),false,4)
    for i in range(100):
        var x := fposmod(i*113.7+elapsed*9,3000)
        var y := 85+fposmod(i*77.1,435)+sin(elapsed+i)*5
        draw_circle(Vector2(x,y),1.4,Color(0.56,0.85,0.81,0.4))



