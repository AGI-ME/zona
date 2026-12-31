extends Node
# Бот-перевіряльник: --walk (увесь сюжет звичайною грою), --walk=death (смерть у кожному моменті), --walk=chaos (40 стрибків), --walk=rails
var sc := 6.0
var on := true
var god := true
var bad := 0
var P
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	P = G.player
	seed(7)
	match str(G.game.args.get("walk", "")):
		"death", "storm": await _deaths()
		"chaos": await _chaos()
		"rails": await _rails()
		"m0": await _m0()
		_: await _story()
	print("== БОТ: негараздів ", bad)
	get_tree().quit()
func _scale(s: float):
	sc = s; Engine.physics_ticks_per_second = int(60*s); Engine.max_physics_steps_per_frame = 32
func _process(_d):
	if on and P and not P.rewinding: Engine.time_scale = sc
	if god and P and not P.dead: P.hp = maxf(P.hp, 90.0)
func say(s: String): print("[%6.1f] М%d %s | мета: %s" % [G.t, G.moment, s, G.hud.obj_l.text])
func ok(c: bool, s: String):
	if not c: bad += 1; print("  !! ", s, "  (М%d t=%.1f)" % [G.moment, G.t])
func w(s: float):
	var e: float = G.t+s
	while G.t < e: await get_tree().process_frame
func until(f: Callable, lim: float) -> bool:
	var e: float = G.t+lim
	while G.t < e:
		if f.call(): return true
		await get_tree().process_frame
	return false
func key(k: int, d: bool):
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = d; Input.parse_input_event(e); Input.flush_buffered_events()
func tap(k: int): key(k, true); await get_tree().process_frame; key(k, false)
func aim(p: Vector3):
	var v: Vector3 = p-P.cam.global_position
	P.rotation.y = atan2(-v.x, -v.z); P.pitch = atan2(v.y, Vector2(v.x, v.z).length())
func go(to: Vector3, direct := false, tol := 0.6, lim := 60.0) -> bool:
	var pts: PackedVector3Array = PackedVector3Array([to]) if direct else G.path(P.global_position, to)
	var i := 0; var e: float = G.t+lim; var lp: Vector3 = P.global_position; var lt: float = G.t
	key(KEY_W, true); key(KEY_SHIFT, true)
	while G.t < e and i < pts.size():
		var v: Vector3 = pts[i]-P.global_position; v.y = 0
		if v.length() < (tol if i == pts.size()-1 else 0.5): i += 1; continue
		P.rotation.y = atan2(-v.x, -v.z)
		if G.t-lt > 1.2:
			if P.global_position.distance_to(lp) < 0.5:
				if P.frozen: ok(false, "заморожено в дорозі %s" % P.global_position); break
				print("  застряг біля ", P.global_position, " -> ", pts[i])
				var dk: int = [KEY_A, KEY_D].pick_random()
				key(dk, true); await tap(KEY_SPACE); await w(0.7); key(dk, false)
				if not direct: pts = G.path(P.global_position, to); i = 0
			lp = P.global_position; lt = G.t
		await get_tree().process_frame
	key(KEY_W, false); key(KEY_SHIFT, false)
	var r: bool = i >= pts.size()
	if not r: ok(false, "не дійшов до %s, стою %s" % [to, P.global_position])
	return r
func use(p: Vector3): aim(p); await w(0.4); aim(p); print("  підказка: ", G.hud.hint_l.text); await tap(KEY_E); await w(0.2)

func _m0():
	_scale(float(G.game.args.get("sc", "2")))
	await w(2.0); await tap(KEY_SPACE); await w(1.0); ok(not G.story._cut, "вступ не пропустився"); print(P.global_position, " fade=", G.hud.fade_r.color.a)
	for i in 14:
		var v: Vector3 = Vector3(0, 0, 60)-P.global_position
		P.rotation.y = atan2(-v.x, -v.z); key(KEY_W, true); key(KEY_SHIFT, true)
		await w(0.4); print("%.1f " % G.t, P.global_position, " v=", P.velocity, " yaw=%.2f fps=%d" % [P.rotation.y, Engine.get_frames_per_second()])

func _story():
	_scale(6.0)
	var S = G.story
	ok(S._cut, "вступ не почався"); say("вступ")
	ok(await until(func(): return not S._cut, 60.0), "вступ не скінчився"); say("вступ скінчився, зброя=%s frozen=%s" % [P.weapon_name, P.frozen])
	await go(Vector3(0, 0, 72), true); await go(Vector3(0, 0, 63), true); await w(0.3)
	ok(G.moment == 1, "М1 не почався"); say("перед завмертями")
	for m in G.beasts.moks: if m.has_method("hit"): m.hit(500.0, m.global_position+Vector3.UP, Vector3.FORWARD, "")
	for q in [Vector3(-2.6, 0, 52.5), Vector3(-2.4, 0, 48.0), Vector3(-0.2, 0, 46.3), Vector3(-0.15, 0, 42.4), Vector3(-2.3, 0, 39.5), Vector3(-2.3, 0, 35.0)]: await go(q, true, 0.35, 14.0)
	await w(0.5); say("за завмертями")
	await go(Vector3(-10.9, 0, 23.0), false, 0.7); await w(1.0); say("біля вогню")
	await use(S.loza.global_position+Vector3.UP*0.1)
	ok(S._loza_taken, "«Лозу» не взято"); say("взяв Лозу")
	ok(await until(func(): return G.moment == 2, 60.0), "М2 не почався після розмови"); say("М2, зброя=%s find=%s" % [P.weapon_name, G.trap.find_pos])
	await w(1.0); say("М2 за секунду, зброя=%s" % P.weapon_name)
	var fp: Vector3 = G.trap.find_pos
	await go(fp, false, 1.7); await w(2.0); await use(G.trap.find.global_position+Vector3.UP*0.5)
	ok(S._found and P.has_find, "знахідки не взято"); await w(9.0); say("знахідка, зброя=%s" % P.weapon_name)
	await go(Vector3(11, 0, 0), false, 1.0, 90.0); await w(0.5)
	ok(G.moment == 3, "М3 не почався"); say("М3 зброя=%s ворогів=%d" % [P.weapon_name, G.squad.alive_count()])
	await w(6.0)
	for m in G.squad.men: m.h.hit(400.0, m.h.chest_pos(), Vector3.RIGHT, "torso"); await w(1.5)
	ok(await until(func(): return S._cleared, 6.0), "ватага вбита, а подія не прийшла"); await w(1.0); say("ватагу вбито")
	await go(Vector3(-22.5, 0, -50), false, 1.0, 90.0); await w(0.4)
	ok(G.moment == 4, "М4 не почався"); say("М4 ліхтар=%s" % P.light_on)
	var kp: Vector3 = G.interior.key_node.global_position
	await go(kp, false, 1.5); await use(kp)
	ok(S._has_key, "ключа не взято"); say("ключ")
	await go(Vector3(-22.5, 0, -50), false, 1.0); await w(0.4)
	ok(G.moment == 5, "М5 не почався"); say("М5 таймер=%s" % G.hud.timer_l.text)
	var t0: float = G.t
	await go(Vector3(41.5, 0, 58), false, 1.0, 80.0); await go(Vector3(49, 0, 58), true, 0.8, 10.0); say("у сховищі за %.1f с" % (G.t-t0))
	ok(G.interior.is_inside(P.global_position), "не всередині")
	await w(3.0); ok(G.interior.door_closed, "двері не зачинились")
	ok(await until(func(): return G.moment == 6, 60.0), "фінал не почався"); t0 = G.t; say("фінал")
	ok(await until(func(): return is_instance_valid(G.hud.credits_c), 90.0), "титрів нема"); say("титри через %.1f с" % (G.t-t0))
	ok(await until(func(): return G.moment == 0, 60.0), "після титрів нема повернення"); await w(1.0); say("знову початок, cut=%s has_find=%s" % [S._cut, P.has_find])

func check(m: int, tag: String):
	ok(G.moment == m, "%s: момент %d замість %d" % [tag, G.moment, m])
	ok(not get_tree().paused, tag+": пауза лишилась")
	ok(Engine.time_scale == 1.0, "%s: time_scale %.2f" % [tag, Engine.time_scale])
	ok(not P.dead and not P.rewinding and P.hp > 50.0, "%s: мертвий/відмотка hp=%.0f" % [tag, P.hp])
	ok(not is_instance_valid(G.hud.credits_c) or G.hud.credits_c.is_queued_for_deletion(), tag+": титри лишились")
	ok(not G.hud.menu.visible, tag+": меню")
	ok(not P._rw_layer.visible, tag+": шар відмотки")
	if m == 0: ok(G.story._cut, tag+": вступу нема"); return
	ok(not P.frozen, tag+": frozen"); ok(P.visible, tag+": гравця не видно")
	ok(G.hud.cine_to == 0.0 and not G.story._cut, tag+": чорні смуги")
	ok(get_viewport().get_camera_3d() == P.cam, tag+": не та камера")
	ok(G.hud.title_l.modulate.a < 0.05, tag+": титул висить")
func voices() -> int:
	var n := 0
	for a in G.story._live: if is_instance_valid(a[0]) and a[0].playing and a[0].stream == a[1]: n += 1
	return n

func _deaths():
	on = false; god = false
	for m in ([] if G.game.args.walk == "storm" else [1, 2, 3, 4, 5]):
		for q in 2:
			G.game.jump(m); await w(0.7); P.hurt(500.0, P.global_position+Vector3.FORWARD, "bullet")
			await w(1.0); ok(P.dead, "не помер у %d" % m)
			await w(2.6); check(m, "смерть %d" % m); ok(G.hud.fade_r.color.a < 0.05, "темрява після смерті %d a=%.2f" % [m, G.hud.fade_r.color.a])
	# буря наздогнала, а він відмотав
	G.game.jump(5); await w(6.0); G.weather.storm_t = G.weather.HIT_T-0.8; await w(1.5); ok(P.dead, "буря не вбила hp=%.0f t=%.1f" % [P.hp, G.weather.storm_t]); await tap(KEY_Q); await w(2.5)
	print("  після відмоту в бурі: dead=%s hit=%s storm_t=%.1f таймер=%s" % [P.dead, G.weather._hit_done, G.weather.storm_t, G.hud.timer_l.text])
	ok(not P.dead and not G.weather._hit_done, "буря минула, а гравець застряг назовні")
	# радіація у фіналі
	G.game.jump(5); await w(0.5); P.teleport(Vector3(48, 0, 58), 90.0); P.rad = 95.0; P.hp = 3.0; G.game.finish(); await w(4.0); ok(not P.dead, "помер у фіналі від радіації")
	G.game.jump(1); await w(0.6); check(1, "з фіналу")

func _chaos():
	on = false; god = false
	for i in 40:
		var st: String = ["", "dead", "rewind", "pause", "finish", "voice", "frame", "wonder"][i % 8]
		match st:
			"dead": P.hurt(500.0, P.global_position, "bullet"); await w([0.1, 0.9, 1.9].pick_random())
			"rewind": P.has_find = true; await w(0.9); P.rewind(); await get_tree().create_timer(0.3, true, false, true).timeout
			"pause": G.hud.open_menu()
			"finish": G.game.finish(); await w(randf_range(0.0, 2.5))
			"voice": G.story.say("a4_1"); G.story.say("find_radio")
			"wonder": for k in G.story.TUNE: G.story._rail_hit(k-1); await w(0.25)
		if st == "wonder": await w([0.5, 1.8, 3.5].pick_random())
		var m := randi_range(0, 5)
		G.game.jump(m)
		ok(voices() == 0, "після %s->%d голоси лишились: %d" % [st, m, voices()])
		await get_tree().process_frame; await get_tree().process_frame
		check(m, "%d %s->%d" % [i, st, m])
		if i % 3 == 0: await w(0.6); check(m, "%d %s->%d за 0.6с" % [i, st, m]); if m > 0: ok(G.hud.fade_r.color.a < 0.05, "%s: темрява %.2f" % [st, G.hud.fade_r.color.a])
		else: await w(randf_range(0.02, 0.4))
	ok(not G.story._hush, "тиша лишилась")

func _rails():
	on = false
	G.game.jump(1); P.teleport(Vector3(-7.6, 0, 20.5), 20.0); await w(0.5)
	var S = G.story
	for mode in ["rifle", "cone"]:
		S._reset_rails(); S._hist.clear(); S._done.erase("note")
		if mode == "rifle": P.w.select("rifle", true); P.w.refill()
		await w(0.8)
		for k in S.TUNE:
			var r = S.rails[k-1]; var c: Vector3 = r.n.global_position+Vector3(0, -0.26-r.l*0.5, 0)
			var n0: int = S._hist.size(); var h0 = S._hist.duplicate(true)
			if mode == "rifle": aim(c); await w(0.35); aim(c); P.w.trigger(); await w(1.9)
			else:
				P.cones = 12; aim(c+Vector3(0, -0.28, 0)+(c-P.cam.global_position).cross(Vector3.UP).normalized()*0.12); await w(0.5); P.w.throw_cone(); await w(0.05)
				var md := 9.0; var mp := Vector3.ZERO; var e1: float = G.t+1.7
				while G.t < e1:
					await get_tree().physics_frame
					for q in P._thrown: if is_instance_valid(q) and q.age < 1.0 and q.global_position.distance_to(c) < md: md = q.global_position.distance_to(c); mp = q.global_position
				print("   найближче %.2f %s ціль %s кут рейки %.2f" % [md, mp, c, r.a])
			print("  %s рейка %d -> історія %s" % [mode, k, S._hist.map(func(x): return x[0])])
		await w(1.0); print("  розв'язано=", S._solved); ok(S._solved, mode+": загадка не розв'язалась")
		await w(9.0); ok(S._note_body.collision_layer == 16, "записки нема")
		var np: Vector3 = S._note.global_position
		P.teleport(np+Vector3(0.6, 0, 1.5), 0.0); await w(0.4); await use(np); ok(S.find_free, mode+": записку не прочитано"); await w(3.0); ok(not S._hush, "тиша не минула")
		if mode == "rifle": P.teleport(Vector3(-7.6, 0, 20.5), 20.0)
