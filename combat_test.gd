extends SceneTree
var w; var p; var b; var fails := 0
const G := 610.0
func _initialize(): run()
func key(k, down):
	var e := InputEventKey.new(); e.physical_keycode=k; e.keycode=k; e.pressed=down
	Input.parse_input_event(e); Input.flush_buffered_events()
func tap(k): key(k,true); key(k,false)
func step(n=1):
	for i in n: await physics_frame
func check(name, ok, info=""):
	print(("PASS " if ok else "FAIL "), name, "  ", info)
	if not ok: fails+=1
func setup(dist=80.0, frozen=true):
	for k in [KEY_A,KEY_D,KEY_SPACE]: key(k,false)
	w.start_arena(); w.intro_timer=0.0; w.player.controls_enabled=true; p=w.player; b=w.tidekeeper
	p.relocate(Vector2(600,G)); b.global_position=Vector2(600+dist,G)
	if frozen: b.state=0; b.state_timer=999.0
	await step(8)
func dmg(): return 180-b.hp
func run():
	w=load("res://main.tscn").instantiate(); w.save_path="user://combat_test_%s.json" % Time.get_ticks_usec(); root.add_child(w); await step(3)
	p=w.player
	# Start from a deterministic empty inheritance state, even if a local save exists.
	w.memories.assign([false,false,false])
	w.apply_inheritance_unlocks()
	p.energy=60
	tap(KEY_SHIFT); tap(KEY_K); tap(KEY_L); await step(2)
	check("legacy abilities locked before memories", p.dash_timer==0 and p.attack==0 and p.energy==60)
	# Memories restore their matching inherited abilities in story order.
	for i in 3:
		p.relocate(w.MEMORY_POSITIONS[i]+Vector2(0,30)); tap(KEY_E); await step(2)
		if i==0:
			check("first memory unlocks Tide Step only", p.legacy_flow_unlocked and not p.legacy_break_unlocked and not p.legacy_echo_unlocked)
		elif i==1:
			check("second memory unlocks Bellbreaker", p.legacy_flow_unlocked and p.legacy_break_unlocked and not p.legacy_echo_unlocked)
		elif i==2:
			check("third memory unlocks Echo Wave", p.legacy_flow_unlocked and p.legacy_break_unlocked and p.legacy_echo_unlocked)
	check("memories collected with E", w.get_collected_memory_count()==3)
	p.relocate(w.GATE_POSITION); await step(3); tap(KEY_E); await step(3)
	check("gate opens arena", w.room==1)

	await setup(); tap(KEY_J); await step(30)
	check("single J = 12", dmg()==12, dmg())
	await setup(); var seen := []
	for i in 80:
		if i%4==0 and seen.size()<3: tap(KEY_J)
		await step()
		if p.attack!=0 and not seen.has(p.attack): seen.append(p.attack)
	await step(30)
	check("3-hit chain 12+14+22", dmg()==48 and seen==[1,2,3], str(dmg(),seen))
	await setup(); var starts := 0; var last := 0
	for i in 180:
		if i%2==0: tap(KEY_J)
		await step()
		if p.attack!=0 and p.attack_time==0.0: starts+=1
		last=p.attack
	check("mashing J for 3s is rate limited", starts<=12, str("attacks=",starts," dmg=",dmg()))

	await setup(); tap(KEY_K); await step(12)
	check("heavy has wind-up", dmg()==0)
	await step(16); check("heavy = 38", dmg()==38, dmg())
	tap(KEY_J); await step(2); check("heavy recovery blocks J", p.attack==4)
	await setup(); b.state=2; b.heavy_attack=false; b.state_timer=2.0; tap(KEY_K); await step(25)
	check("heavy breaks light wind-up", b.state==4)
	await setup(); b.state=2; b.heavy_attack=true; b.state_timer=2.0; tap(KEY_K); await step(25)
	check("heavy does not break boss heavy", b.state==2)

	await setup(); key(KEY_SPACE,true); await step(8); tap(KEY_J); await step(3)
	var kind=p.attack; await step(20); key(KEY_SPACE,false)
	check("J in air = air attack 16 once", kind==5 and dmg()==16, str(kind," ",dmg()))

	await setup(10); key(KEY_SPACE,true); await step(18); tap(KEY_K); await step(2)
	kind=p.attack; var min_vy := 0.0
	for i in 20:
		await step(); min_vy=min(min_vy,p.velocity.y)
	check("K in air above boss = down strike 24 + bounce", kind==6 and dmg()==24 and min_vy<-200, str(kind," ",dmg()," vy=",min_vy))
	tap(KEY_K); await step(3); check("no second down strike same airtime", p.attack!=6 and p.down_used)
	key(KEY_SPACE,false); await step(60); check("resets on landing", not p.down_used)
	await setup(400); key(KEY_SPACE,true); await step(18); tap(KEY_K); await step(40); key(KEY_SPACE,false)
	check("missed down strike lands, no damage, no stuck state", p.is_on_floor() and p.attack==0 and dmg()==0)

	await setup(80); tap(KEY_D) ; key(KEY_A,true); await step(1); key(KEY_A,false); await step(15)
	b.global_position=Vector2(p.global_position.x+80,G); tap(KEY_J); await step(25)
	check("facing away = no hit", dmg()==0, str("facing=",p.facing))
	await setup(130); tap(KEY_J); await step(25); check("out of range = no hit", dmg()==0)

	for perfect in [false,true]:
		await setup(100,false); b.state=1
		var limit: float = 0.05 if perfect else 0.16
		for i in 120:
			await step()
			if b.state==2 and b.state_timer<=limit: break
		tap(KEY_I); await step(20)
		var name_ = "perfect" if perfect else "normal"
		check(name_+" parry with I: no damage, counter opens", p.hp==100 and p.counter_timer>0, str("hp=",p.hp," energy=",p.energy))
		b.global_position.x=p.global_position.x+110
		tap(KEY_J); await step(2); kind=p.attack; await step(20)
		check(name_+" counter-attack", kind==7 and dmg()==(55 if perfect else 30), str(dmg()))
	await setup(80,false); b.state=1
	for i in 120:
		await step()
		if p.hp<100: break
	check("no parry = takes 16, no counter", p.hp==84 and p.counter_timer==0)

	await setup(250); tap(KEY_L); await step(40)
	check("echo without energy does nothing", dmg()==0 and p.energy==0)
	p.energy=60; var x0=b.global_position.x; tap(KEY_L); await step(50)
	check("echo: cost 50, 40 damage, knockback", p.energy==10 and dmg()==40 and b.global_position.x==x0+90, str(p.energy," ",dmg()))
	await setup(80); for i in 3:
		tap(KEY_K); await step(55)
	check("energy gained from hits", p.energy==54, p.energy)

	await setup(300); var x=p.global_position.x; key(KEY_D,true); await step(20); key(KEY_D,false)
	check("walk", p.global_position.x>x+70)
	x=p.global_position.x; tap(KEY_SHIFT); await step(12); check("dash", p.global_position.x>x+100)
	await step(40); tap(KEY_K); await step(3); tap(KEY_SHIFT); await step(3)
	check("dash cancels an attack", p.attack==0 and p.dash_timer>0)
	await step(40); tap(KEY_SPACE); key(KEY_SPACE,true); await step(10); check("jump", p.global_position.y<G-60); key(KEY_SPACE,false)
	await step(60); tap(KEY_ESCAPE); await step(2); tap(KEY_J); await step(5)
	check("pause blocks attacks", p.attack==0); tap(KEY_ESCAPE); await step(2)

	# full fight, keyboard only
	await setup(300,false); var frames := 0
	while w.game_state==0 and frames<5400:
		var d=b.global_position.x-p.global_position.x
		key(KEY_D, d>85); key(KEY_A, d< -85)
		if b.state==2 and b.state_timer<=0.06 and absf(d)<180: tap(KEY_I)
		elif p.counter_timer>0 and p.attack==0: tap(KEY_J)
		elif b.state!=2 and absf(d)<=100 and frames%8==0:
			if signf(d)!=p.facing and p.attack==0:
				key(KEY_D,d>0); key(KEY_A,d<0); await step()
			tap(KEY_L if p.energy>=50 else KEY_J)
		await step(); frames+=1
	check("boss can be beaten with keyboard input", w.game_state==2, str("state=",w.game_state," boss=",b.hp," player=",p.hp," sec=",frames/60.0," parries=",w.perfect_parry_count))
	tap(KEY_Q); await step(3); check("Q returns to shore, memories kept", w.room==0 and w.get_collected_memory_count()==3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.save_path)); print("FAILS=",fails); quit(1 if fails > 0 else 0)
