extends Node3D
# «Просіка»: п'ятеро мародерів у руїнах (момент 3)
signal cleared
const Human := preload("res://src/human.gd")
const DEF := [
	{"n":"Шпак","k":"heavy","g":"ak","hp":115.0,"p":Vector3(30.6,0,-9.7),"y":30.0},
	{"n":"Гвіздок","k":"plain","g":"ak","hp":80.0,"p":Vector3(28.9,0,-9.6),"y":-110.0},
	{"n":"Кабачок","k":"plain","g":"shotgun","hp":95.0,"p":Vector3(29.7,0,-8.4),"y":150.0},
	{"n":"Лінивий","k":"plain","g":"bolt","hp":80.0,"p":Vector3(33.0,0,-1.0),"y":60.0},
	{"n":"Тридцятий","k":"heavy","g":"ak","hp":115.0,"p":Vector3(27.6,0,11.0),"y":120.0},
]
const FALLBACK := [Vector3(27,0,-8),Vector3(27,0,6),Vector3(31,0,-14),Vector3(31,0,0),Vector3(32,0,12),Vector3(36,0,-6),Vector3(37,0,5),Vector3(40,0,-12),Vector3(41,0,0),Vector3(42,0,12),Vector3(46,0,-5),Vector3(47,0,6),Vector3(50,0,-14),Vector3(52,0,0),Vector3(51,0,13)]
class Man:
	var h; var id := 0; var name := ""; var gun := "ak"
	var st := "chat"; var t := 0.0; var path := PackedVector3Array(); var pi := 0
	var cover := Vector3.INF; var speed := 3.9; var shots := 0; var next_shot := 0.0
	var mag := 24; var cycles := 0; var los := false; var seen_t := 0.0; var sup := 0.0
	var flank := false; var stuck := 0.0; var lastp := Vector3.ZERO; var y := 0.0; var react := 0.0; var stand := true
	var expose := 0.0; var los_t := 0.0; var gy_t := 0.0; var side := 1.0; var hurt_t := 0.0
var men: Array = []
var points: Array = []
var active := false
var combat := false
var t := 0.0
var last_known := Vector3.ZERO
var last_seen_t := 0.0
var _say_t := 0.0
var _forced := 99.0
var _hit_cd := 0.0
var _chat_i := 0
var _chat_next := 0.0
var _done := false
var _pend := []
var _pend_t := 0.0
var _press := 0.0
var _flank_said := false
var _lost_said := false
var _ppos := Vector3.ZERO
var _pvel := Vector3.ZERO

func build():
	for i in DEF.size():
		var d: Dictionary = DEF[i]
		var h = Human.new(); h.name = "M%d" % i; add_child(h); h.setup(d.k); h.set_gun(d.g)
		var m := Man.new(); m.h = h; m.id = i; m.name = d.n; m.gun = d.g; m.side = -1.0 if d.p.z < -5.0 else 1.0   # фланг зі свого боку, не навперейми
		h.on_hit = _on_hit.bind(m)
		men.append(m)
		if i == 3: h.mask(true)
		_band(h)
	_sleep()
	G.noise.connect(_on_noise)
	if OS.get_environment("HUMAN_TEST") != "" and not _testing: _test()
	_fc_on = G.game and G.game.shot_mode and G.game.args.has("follow")

# жовтогарячі пов'язки «Просіки»: своїх видно здалеку, гравцеві теж
var _band_m: CylinderMesh
func _band(h):
	if _band_m == null:
		_band_m = CylinderMesh.new(); _band_m.top_radius = 0.077; _band_m.bottom_radius = 0.089; _band_m.height = 0.085; _band_m.radial_segments = 12; _band_m.rings = 1; _band_m.cap_top = false; _band_m.cap_bottom = false
		var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.95, 0.33, 0.06); mt.roughness = 0.8; mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.emission_enabled = true; mt.emission = Color(1.0, 0.3, 0.05); mt.emission_energy_multiplier = 0.55; _band_m.material = mt
	for b in ["LeftArm", "RightArm"]:
		var ba := BoneAttachment3D.new(); h.sk.add_child(ba); ba.bone_name = b
		var mi := MeshInstance3D.new(); mi.mesh = _band_m; mi.position = Vector3(0, 0.15, 0); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 70.0
		ba.add_child(mi)

func _sleep():
	active = false; visible = false; process_mode = Node.PROCESS_MODE_DISABLED

func alive_count() -> int:
	var n := 0
	for m in men: if m.h.alive: n += 1
	return n

func nearest_name(pos: Vector3) -> String:
	var b := ""; var bd := INF
	for m in men:
		var d: float = m.h.global_position.distance_to(pos)
		if m.h.alive and d < bd: bd = d; b = m.name
	return b

func enter(mo: int, jumped: bool):
	if _testing: return
	if mo != 3: _sleep(); return
	visible = true; process_mode = Node.PROCESS_MODE_INHERIT; active = true; combat = false; _done = false
	t = 0.0; _say_t = 0.0; _forced = 1.9 if jumped else 60.0; _hit_cd = 0.0; _chat_i = 0; _chat_next = 0.15; _flank_said = false; _lost_said = false; _pend = []; _press = 0.0
	points = []
	if G.world and "cover_points" in G.world:
		for p in G.world.cover_points: points.append(p)
	if points.size() < 6: points.append_array(FALLBACK)
	points.append_array([Vector3(17.5,0,-14), Vector3(18,0,-18.4), Vector3(23,0,11), Vector3(25,0,14)])   # фланги
	if G.player: last_known = G.player.global_position; _ppos = last_known
	for m in men:
		var d: Dictionary = DEF[m.id]
		m.h.reset(); m.h.hp = d.hp
		var p := _free(d.p); m.y = _ground(p); m.h.global_position = Vector3(p.x, m.y, p.z); m.h.rotation.y = deg_to_rad(d.y)
		m.h.reset(); m.h.hp = d.hp
		m.st = "chat"; m.t = 0.0; m.cover = Vector3.INF; m.path = PackedVector3Array(); m.shots = 0; m.mag = 24 if m.gun == "ak" else 5
		m.cycles = 0; m.los = false; m.seen_t = 0.0; m.sup = 0.0; m.expose = 0.0; m.react = randf_range(0.0, 0.5); m.flank = m.id in [1,4]; m.stuck = 0.0; m.hurt_t = 0.0
		m.lastp = m.h.global_position
		m.h.pose("talk" if m.id < 2 else "idle")
	if OS.get_environment("SQ_MAP") != "": _debug_map()
	# троє розмовляють колом
	men[0].h.look = men[1].h.head_pos(); men[1].h.look = men[0].h.head_pos(); men[2].h.look = men[0].h.head_pos()
	men[0].h.face(men[1].h.global_position, true); men[1].h.face(men[0].h.global_position, true); men[2].h.face((men[0].h.global_position+men[1].h.global_position)*0.5, true)

func _free(p: Vector3) -> Vector3:
	# відсунути точку зі стін
	var s := PhysicsShapeQueryParameters3D.new(); var sh := SphereShape3D.new(); sh.radius = 0.4; s.shape = sh; s.collision_mask = 1
	var ss := get_world_3d().direct_space_state
	for r in [0.0, 0.8, 1.5, 2.4, 3.4]:
		for a in (1 if r == 0.0 else 8):
			var q: Vector3 = p+Vector3(cos(a*TAU/8.0), 0, sin(a*TAU/8.0))*r
			s.transform = Transform3D(Basis.IDENTITY, Vector3(q.x, _ground(q)+0.95, q.z))
			if ss.intersect_shape(s, 1).is_empty(): return q
	return p

func _ground(p: Vector3) -> float:
	var g: float = G.h(p.x, p.z)
	var from := Vector3(p.x, maxf(p.y, g)+1.1, p.z)
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from+Vector3.DOWN*3.0, 1))
	return r.position.y if r else g

func _ray(a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask))

func _eye() -> Vector3:
	if G.player and G.player.get("cam"): return G.player.cam.global_position
	return _ppos+Vector3.UP*1.65

func _say(k: String, n: int, m = null, force := false):
	if not G.story or not G.story.has_method("say"): return
	if t < _say_t:
		if force: _pend = [k, n]; _pend_t = t+4.0
		return
	if m == null:
		var bd := INF
		for q in men:
			var d: float = q.h.global_position.distance_to(_ppos)
			if q.h.alive and d < bd: bd = d; m = q
	if m == null: return
	var id := k if n <= 0 else k+str(randi()%n+1)
	# репліку каже її власник, якщо він живий; інакше беремо ту, що пасує мовцеві
	if n > 0:
		var ok := []; var own := []
		for i in n:
			if k+str(i+1) == "combat_mandown1" and men[2].h.alive: continue   # «Кабачка поклали» — лише коли це правда
			var w := _who(k+str(i+1))
			if w == m.name: own.append(k+str(i+1))
			else:
				for q in men: if q.name == w and q.h.alive and k != "combat_reload" and k != "combat_hit": ok.append([k+str(i+1), q])
		if own.size() and (ok.is_empty() or randf() < 0.75): id = own.pick_random()
		elif ok.size(): var c = ok.pick_random(); id = c[0]; m = c[1]
	var du = G.story.say(id, m.h)
	var sec: float = du if typeof(du) in [TYPE_FLOAT, TYPE_INT] else 1.6
	_say_t = t+maxf(2.2, sec+0.5); m.h.talk(maxf(sec, 0.8))

var _lines = null
func _who(id: String) -> String:
	if _lines == null:
		var r = load("res://src/lines.gd") if ResourceLoader.exists("res://src/lines.gd") else null
		_lines = r.L if r and "L" in r else {}
	return str(_lines[id].who) if _lines.has(id) else ""

func _on_noise(pos: Vector3, loud: float):
	if not active or not G.player: return
	if pos.distance_to(G.player.global_position) > 4.0 and loud < 60.0:
		# відволікання: шишка тощо
		if not combat: return
	var by_player := pos.distance_to(G.player.global_position) < 4.0
	for m in men:
		if not m.h.alive: continue
		var d: float = m.h.global_position.distance_to(pos)
		if d < loud:
			if by_player or loud >= 60.0: last_known = pos
			if not combat and (loud >= 30.0 or d < loud*0.6): _forced = minf(_forced, t+0.35)
		if by_player and loud >= 60.0 and G.player.get("cam"):
			var c: Camera3D = G.player.cam; var o := c.global_position; var f := -c.global_basis.z
			var rel: Vector3 = m.h.chest_pos()-o; var al := rel.dot(f)
			if al > 0.0 and (rel-f*al).length() < 1.5:
				m.sup = minf(m.sup+0.45, 1.6); m.h.flinch(f, 0.12)

func _on_hit(d: float, part: String, dir: Vector3, m: Man):
	if G.player: last_known = G.player.global_position
	_forced = minf(_forced, t+0.1)
	m.sup = 1.4; m.hurt_t = 0.45
	if not m.h.alive or m.h.hp <= 0.0: _on_death(m); return
	_say("combat_hit", 3, m)
	if combat and (m.st in ["peek","cover"] or d > 45.0):
		if randf() < 0.65: _relocate(m, true)

func _on_death(m: Man):
	m.st = "dead"; m.cover = Vector3.INF
	var n := 0; for q in men: if q != m and q.h.alive and q.h.hp > 0: n += 1
	if n == 0:
		if not _done:
			_done = true
			get_tree().create_timer(1.2, false).timeout.connect(func():
				if active:
					cleared.emit()
					if G.story and G.story.has_method("on_squad_cleared"): G.story.on_squad_cleared())
		return
	get_tree().create_timer(0.7, false).timeout.connect(func():
		if not active or not combat: return
		if n == 1:
			if men[3].h.alive: _say("combat_last", 0, men[3], true)
		else: _say("combat_mandown", 3, null, true))
	# втрата лякає: хто стріляв поруч — пірнає за укриття
	for q in men:
		if q == m or not q.h.alive: continue
		q.sup = minf(q.sup+0.7, 1.6)
		if q.st == "peek" and q.h.global_position.distance_to(m.h.global_position) < 9.0: q.st = "cover"; q.t = -randf()*0.6

func _start_combat():
	if combat: return
	combat = true; last_seen_t = t; _say_t = 0.0
	if G.story and G.story.has_method("hush_voices"): G.story.hush_voices()   # балачка обривається на пів слові
	if G.hud and "subs" in G.hud: for q in G.hud.subs: q.t = minf(q.t, 0.12)
	_say("combat_spot", 3, null, true)
	for m in men:
		m.h.look = null; m.react = randf_range(0.0, 0.45)
		if m.h.alive: m.st = "react"; m.t = 0.0

func _process(d):
	if _testing: return
	if not active or not G.player: return
	if _fc_on: _follow(d)
	d = minf(d, 0.05)
	t += d; _hit_cd -= d
	var pp: Vector3 = G.player.global_position
	_pvel = _pvel.lerp((pp-_ppos)/maxf(d, 0.001), 0.15).limit_length(8.0); _ppos = pp
	if not combat: _chat(d)
	if _pend.size() and t >= _say_t:
		var q := _pend; _pend = []
		if t < _pend_t: _say(q[0], q[1], men[3] if q[0] == "combat_last" else null)
	var any := false
	for m in men:
		if not m.h.alive: continue
		m.los_t -= d
		if m.los_t <= 0.0:
			m.los_t = 0.16+randf()*0.06
			var e := _eye(); var hp: Vector3 = m.h.head_pos()
			m.los = _ray(hp, e-Vector3.UP*0.12).is_empty()
		if m.los:
			any = true; m.expose += d
			m.seen_t += d
		else: m.expose = maxf(0.0, m.expose-d*0.7); m.seen_t = 0.0
		m.sup = maxf(0.0, m.sup-d*0.55); m.h.suppressed = clampf(m.sup, 0, 1); m.hurt_t -= d
		if combat: _think(m, d)
	if combat:
		if any: 
			last_known = pp; last_seen_t = t; _lost_said = false
		elif t-last_seen_t > 7.0 and not _lost_said:
			_lost_said = true; _say("combat_lost", 3)
		if G.player.get("hp") != null and float(G.player.hp) <= 0.0:
			if t > _say_t: _say("combat_win", 2); _say_t = t+6.0

func _chat(_d):
	if t > _chat_next:
		_chat_i += 1
		var m = men[(_chat_i-1) % 2]
		var w := _who("squad_chat%d" % (((_chat_i-1) % 6)+1))
		for q in men: if q.name == w: m = q
		if G.story and G.story.has_method("say") and m.h.alive:
			var du = G.story.say("squad_chat%d" % (((_chat_i-1) % 6)+1), m.h)
			var sec: float = du if typeof(du) in [TYPE_FLOAT, TYPE_INT] and du > 0 else 2.0
			m.h.talk(sec); _chat_next = t+sec+0.3
		else:
			m.h.talk(2.0); _chat_next = t+2.2
	var see := false
	for m in men:
		if not m.h.alive or not m.los: continue
		var dist: float = m.h.global_position.distance_to(_ppos)
		var f: float = (-m.h.global_basis.z).dot((_ppos-m.h.global_position).normalized())
		if m.seen_t > lerpf(0.5, 2.2, clampf(dist/38.0, 0, 1)) and dist < 38.0 and (f > 0.1 or dist < 7.0) and t > 1.8: see = true
	if see or t > _forced: _start_combat()

# ---- рішення ----
func _think(m: Man, d: float):
	m.t += d
	var h = m.h; var pos: Vector3 = h.global_position
	var tp := (_eye()-Vector3.UP*0.35) if m.los else last_known+Vector3.UP*1.2
	h.aim_pos = tp
	match m.st:
		"react":
			h.face(last_known); h.pose("aim")
			if m.t > 0.45+m.react:
				# перші постріли просто з місця, далі — в укриття
				if m.los and m.id in [0,4] and m.shots == 0 and m.t < 1.5:
					_shoot(m, d)
				if m.t > 1.0+m.react: _relocate(m, false)
		"move":
			_move(m, d)
			if m.gun == "ak" and m.los and not m.flank and pos.distance_to(_ppos) < 30.0 and m.speed < 3.0: _shoot(m, d)
		"cover":
			h.face(last_known); h.pose("crouch"); m.shots = 0
			var wait := 0.7+m.sup*1.6+(0.0 if _shooters() < 3 else 0.9)+m.react
			if m.t > wait and _shooters() >= 3 and m.mag > 0 and m.t < 5.0: return
			if m.t > wait:
				if m.mag <= 0: _reload(m)
				elif not m.los and m.cycles > 0 and t > _press: _press = t+1.6; _relocate(m, false)   # не бачить — тисне вперед, по одному
				elif m.cycles >= 3 or (m.flank and m.cycles >= 1 and not m.los): _relocate(m, false)
				else:
					m.st = "peek"; m.t = 0.0; m.shots = 0; m.next_shot = t+randf_range(0.35, 0.7); m.react = randf()*0.8
					# сидячи видно? тоді стріляти сидячи
					var low := pos+Vector3.UP*1.05
					m.stand = not _ray(low, _eye()-Vector3.UP*0.2).is_empty()
		"peek":
			h.face(last_known); h.pose("aim" if m.stand else "crouch_aim")
			if m.t > 0.35: _shoot(m, d)
			var lim := 3.4 if m.gun == "ak" else 3.8
			if m.t > lim or m.mag <= 0 or m.sup > 1.0 or (not m.los and m.t > 1.7):
				m.st = "cover"; m.t = 0.0; m.cycles += 1
				if randf() < 0.3: _say("combat_taunt", 3, m)
		"reload":
			h.pose("crouch")
			if m.t > 2.3: m.mag = 24 if m.gun == "ak" else 5; m.st = "cover"; m.t = 0.3

func _shooters() -> int:
	var n := 0
	for m in men: if m.h.alive and m.st == "peek": n += 1
	return n

func _reload(m: Man):
	m.st = "reload"; m.t = 0.0; m.h.talk(0.1)
	_say("combat_reload", 3, m)
	if G.sfx: G.sfx.play("reload_mag" if m.gun == "ak" else "shell_in", m.h.global_position, -4.0)

func _relocate(m: Man, back: bool):
	var best := Vector3.INF; var bs := -INF
	var pos: Vector3 = m.h.global_position
	var eye := last_known+Vector3.UP*1.6
	var myd := pos.distance_to(last_known)
	var axis := (Vector3(40,0,0)-last_known); axis.y = 0; axis = axis.normalized()
	var cand := []
	for p in points:
		var pd := Vector2(p.x-last_known.x, p.z-last_known.z).length(); var md := Vector2(p.x-pos.x, p.z-pos.z).length()
		if pd < 6.5 or md < 1.5: continue
		var taken := false
		for q in men:
			if q != m and q.h.alive and q.cover != Vector3.INF and q.cover.distance_to(p) < 2.0: taken = true
		if taken: continue
		var want := 11.0 if m.gun == "shotgun" else (15.0 if m.gun == "ak" else 21.0)
		var s := -absf(pd-want)*0.35-md*0.3+randf()*2.0
		if pd > 21.0: s -= (pd-21.0)*1.1
		if back: s += minf(pd-myd, 6.0)*0.7
		if m.flank and not back:
			var dir := Vector3(p.x-last_known.x, 0, p.z-last_known.z).normalized()
			var ang := acos(clampf(dir.dot(axis), -1, 1)); var sd := signf(dir.cross(axis).y)
			s += ang*3.5*(1.0 if sd == m.side else -0.4)+md*0.18
		cand.append([s, p])
	cand.sort_custom(func(a, b): return a[0] > b[0])
	for i in mini(cand.size(), 14):
		var p: Vector3 = cand[i][1]; var s: float = cand[i][0]
		var g: float = G.h(p.x, p.z)
		if not _ray(Vector3(p.x, g+0.7, p.z), eye).is_empty(): s += 3.5
		if not _ray(Vector3(p.x, g+1.12, p.z), eye).is_empty(): s += 1.5
		if _ray(Vector3(p.x, g+1.55, p.z), eye).is_empty(): s += 6.0 if not m.los and not back else 3.0
		if s > bs: bs = s; best = p
	if best == Vector3.INF: best = _free(pos+Vector3(randf_range(-4,4), 0, randf_range(-4,4)))
	m.cover = best; m.st = "move"; m.t = 0.0; m.cycles = 0; m.stuck = 0.0; m.shots = 0
	m.speed = 4.3 if (back or not m.los or randf() < 0.7) else 2.4
	m.path = G.path(pos, Vector3(best.x, G.h(best.x, best.z), best.z)); m.pi = 1; m.lastp = pos
	if m.flank and not back and not _flank_said: _flank_said = true; _say("combat_flank", 3, m)
	elif randf() < 0.4: _say("combat_cover", 3, m)

func _move(m: Man, d: float):
	var h = m.h; var pos: Vector3 = h.global_position
	if m.hurt_t > 0.0: h.pose("crouch"); return
	if m.pi >= m.path.size(): _arrive(m); return
	var to: Vector3 = m.path[m.pi]-pos; to.y = 0
	var last: bool = m.pi == m.path.size()-1
	if to.length() < (0.35 if last else 0.45):
		m.pi += 1; return
	var dir := to.normalized()
	# огинання: інші бійці та стіни
	for q in men:
		if q == m or not q.h.alive: continue
		var o: Vector3 = pos-q.h.global_position; o.y = 0; var l := o.length()
		if l < 1.1 and l > 0.01: dir += o/l*(1.1-l)*1.3
	var r := _ray(pos+Vector3.UP*0.7, pos+Vector3.UP*0.7+dir.normalized()*0.65)
	if r:
		var n: Vector3 = r.normal; n.y = 0
		if n.length() > 0.2:
			n = n.normalized(); dir = (dir-n*dir.dot(n))
			if dir.length() < 0.15: dir = n.cross(Vector3.UP)*m.side
			dir += n*0.25
	dir = dir.normalized()
	var sp := m.speed*clampf(m.t*3.0, 0.25, 1.0)*(clampf(to.length()/1.2, 0.35, 1.0) if last else 1.0)
	pos += dir*sp*d
	m.gy_t -= d
	if m.gy_t <= 0.0: m.gy_t = 0.07; m.y = _ground(pos)
	pos.y = lerpf(pos.y, m.y, 1.0-exp(-14.0*d))
	h.global_position = pos
	if m.speed > 3.0: h.pose("run"); h.face(pos+dir*3.0)
	else: h.pose("aim"); h.face(last_known)
	m.stuck += d
	if m.stuck > 0.9:
		if pos.distance_to(m.lastp) < 0.45: 
			m.side = -m.side
			if m.t > 1.6: _relocate(m, false)
		m.stuck = 0.0; m.lastp = pos
	if m.t > 9.0: _arrive(m)
	# перехоплення впритул
	if m.los and pos.distance_to(_ppos) < 7.0 and m.t > 0.8: _arrive(m); m.st = "peek"; m.stand = true; m.next_shot = t+0.35

func _arrive(m: Man):
	m.st = "cover"; m.t = 0.0; m.react = randf()*0.5; m.h.pose("crouch")

func _shoot(m: Man, _d: float):
	if t < m.next_shot or m.mag <= 0: return
	if m.hurt_t > 0.0: return
	var dist: float = m.h.global_position.distance_to(_ppos)
	if not m.los and t-last_seen_t > 3.0: return
	if m.los and G.interior and G.interior.has_method("is_inside") and G.interior.is_inside(_ppos): return
	var o: Vector3 = m.h.muzzle_pos()
	var aimp := (_eye()-Vector3.UP*0.4) if m.los else last_known+Vector3(randf_range(-0.8,0.8), 1.2, randf_range(-0.8,0.8))
	# зброя має дивитись на ціль
	if m.h.muzzle_dir().dot((aimp-o).normalized()) < 0.9: return
	var auto := m.gun == "ak"
	m.shots += 1; m.mag -= 1
	if auto: m.next_shot = t+(0.105 if m.shots % (3+m.id%3) != 0 else randf_range(0.55, 1.1))
	else: m.next_shot = t+(1.5 if m.gun == "bolt" else 1.15)+randf()*0.4
	m.h.fire()
	if G.sfx:
		G.sfx.play({"ak":"shot_auto","bolt":"shot_rifle","shotgun":"shot_shotgun"}[m.gun], o, 3.0, randf_range(0.94,1.06))
		if not auto:
			var mm = m
			get_tree().create_timer(0.55, false).timeout.connect(func(): if active and mm.h.alive and G.sfx: G.sfx.play("bolt" if mm.gun == "bolt" else "pump", mm.h.global_position+Vector3.UP, -6.0))
	# похибка: метри на відстані цілі
	var sig := 1.02-clampf(m.expose*0.05, 0.0, 0.4)+_pvel.length()*0.17+dist*0.012+m.sup*0.5
	if auto: sig += 0.07*float(m.shots % 5)
	else: sig *= 0.72
	if G.player.get("crouching") == true: sig *= 1.15
	if _hit_cd > 0.0: sig = sig*1.3+0.9
	if dist < 8.0: sig *= 0.6
	var pel := 5 if m.gun == "shotgun" else 1
	var cen := aimp+_gauss(sig)
	var got := 0.0
	for i in pel:
		var tgt := cen+(_gauss(0.03*dist+0.05) if pel > 1 else Vector3.ZERO)
		var dir := (tgt-o).normalized()
		var end := o+dir*90.0
		var r := _ray(o, end, 1|2)
		if r: end = r.position
		if r and G.player and (r.collider == G.player or G.player.is_ancestor_of(r.collider)):
			got += {"ak":7.0,"bolt":16.0,"shotgun":5.0}[m.gun]
		else:
			if r and G.fx and G.fx.has_method("impact") and i < 2:
				G.fx.impact(r.position, r.normal, str(r.collider.get_meta("surf")) if r.collider.has_meta("surf") else "mud")
			if i == 0:
				var e := _eye(); var al := clampf((e-o).dot(dir), 0.0, o.distance_to(end)); var np := o+dir*al
				if np.distance_to(e) < 2.6 and al > 2.0:
					if G.sfx: G.sfx.play("whizz", np, -1.0, randf_range(0.85,1.2))
					if G.game and np.distance_to(e) < 0.9: G.game.shake(0.12)
		if i < 3 and (i > 0 or m.shots % 2 == 1 or not auto) and G.fx and G.fx.has_method("tracer"): G.fx.tracer(o, end)
	if got > 0.0:
		_hit_cd = 0.45
		if G.player.has_method("hurt"): G.player.hurt(got, o, "bullet")
	G.make_noise(o, 80.0)

func _gauss(s: float) -> Vector3:
	return Vector3(randfn(0, s), randfn(0, s*0.7), randfn(0, s))

func _debug_map():
	await get_tree().physics_frame
	var e := Vector3(13, G.h(13,0)+1.65, 0)
	for z in range(-22, 21, 1):
		var l := "%4d " % z
		for x in range(12, 60):
			var g: float = G.h(x, z)
			var ch := "."
			if _free(Vector3(x,0,z)).distance_to(Vector3(x,0,z)) > 0.1: ch = "#"
			elif _ray(Vector3(x, g+1.5, z), e).is_empty(): ch = "o" if _ray(Vector3(x, g+0.7, z), e).is_empty() else "C"
			for p in points: if absf(p.x-x) < 0.5 and absf(p.z-z) < 0.5: ch = "P" if ch != "#" else "X"
			l += ch
		print("MAP", l)
	for k in 20:
		await get_tree().create_timer(1.0).timeout
		var o := []
		for m in men: o.append("%s %.0f,%.0f %s d%.0f" % [m.st, m.h.global_position.x, m.h.global_position.z, "LOS" if m.los else "-", m.h.global_position.distance_to(_ppos)])
		print("TR ", k, " t ", snappedf(t,0.1), " hp ", G.player.hp if G.player else "", " ", o)

# ---- перевірка поз (лише коли задано змінну HUMAN_TEST) ----
var _testing := false
func _test():
	_testing = true
	visible = true; process_mode = Node.PROCESS_MODE_ALWAYS
	for m in men: m.h.queue_free()
	men.clear()
	var sets: Array = Array(OS.get_environment("HUMAN_TEST").split(";"))
	while not G.game.ready_done: await get_tree().process_frame
	await get_tree().create_timer(1.5).timeout
	# набір: "heavy:aim:90,plain:sit:0"; камера 0,1.3,72.5,0,-6 дивиться на z≈69.6
	for st in sets:
		for m in men: m.queue_free()
		men.clear()
		var its: PackedStringArray = st.split(",")
		for i in its.size():
			var a: PackedStringArray = its[i].split(":")
			var h = Human.new(); add_child(h); h.setup(a[0]); men.append(h)
			if a.size() > 3: h.set_gun(a[3])
			if a[1] in ["sit","hands_fire","scared"] or (a.size() > 3 and a[3] == "no"): h.gun(false)
			h.position = Vector3((i-(its.size()-1)*0.5)*float(OS.get_environment("HGAP") if OS.get_environment("HGAP") else "1.15"), 0, 69.6); h.position.y = G.h(h.position.x, h.position.z)
			h.rotation.y = PI+deg_to_rad(float(a[2]))
			h.aim_pos = h.position+(-h.basis.z)*20+Vector3.UP*1.4
			if a[1] == "dead": h.die(h.basis.z.rotated(Vector3.UP, i*1.3)*1.0)
			else: h.pose(a[1])
			if a[1] == "talk": h.talk(20)
			if a.size() > 4: h.mask(true)
			if a[1] in ["walk","run"]: h.set_meta("v", 1.4 if a[1] == "walk" else 4.2)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec()-t0 < 2500:
			await get_tree().process_frame
			for h in men:
				if h.has_meta("v"): h.move_vel = -h.global_basis.z*float(h.get_meta("v")); h._last = Vector3.INF

# ---- знімальна камера біля бійця: --follow=<номер 0..4>[:кут:відстань] (лише shot_mode) ----
var _fc: Camera3D
var _fc_on := false
func _follow(_d: float):
	if _fc == null: _fc = Camera3D.new(); add_child(_fc); _fc.far = 160; _fc.fov = 55
	var a: PackedStringArray = str(G.game.args.follow).split(":")
	var h = men[int(a[0])].h
	var c: Vector3 = h.global_position+Vector3.UP*1.0
	if not h.alive and h.rag.size(): c = h.rag[0]+Vector3.UP*0.3
	var r := float(a[2]) if a.size() > 2 else 3.2
	var o: Vector3 = c+(-h.global_basis.z).rotated(Vector3.UP, deg_to_rad(float(a[1]) if a.size() > 1 else 50.0))*r+Vector3.UP*(0.4 if h.alive else 1.3)
	var hit := _ray(c, o)
	if hit: o = hit.position+(c-o).normalized()*0.2
	_fc.global_position = o; _fc.look_at(c)
	_fc.make_current()
