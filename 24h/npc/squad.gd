class_name Squad extends Node
# Спільна голова металістів: хто бачить, хто стріляє, хто обходить, хто кричить.
var men: Array = []
var last_seen := Vector3.ZERO
var flash_t := -99.0            # коли листоноша стріляв: уночі спалах видає його здалеку
var last_seen_t := -99.0        # час (с), коли хтось бачив
var seen_from := Vector3.ZERO
var time := 0.0
var alerted := false
var cutting := false
var opening := false
var covers: Array = []          # {p: Vector3, low: bool}
var taken := {}                 # індекс укриття -> боєць
var avoid := {}                 # індекс укриття -> до якого часу туди не бігти
var shooters := 0
var warning_shots := 3
var hits := 0
var barks := 0
var rushed_misses := 0
var max_shooters := 2
var bark_cd := 0.0
var flank_cd := 5.0
var flank_count := 0
var last_hit := -INF
var rest_until := 0.0
var _push_cd := 12.0
var player_still := 0.0
var eye_height := 1.6
var regroup_until := 0.0
var _pp := Vector3.ZERO
var kills := 0
var fatal_shot := ""
var _pending_win := false
var _won := false
var _crow_at := INF
var _look_cd := 0.0
var _unseen := 0.0              # скільки секунд гравець, дивлячись у бік бою, не бачить нікого
var _show_cd := 0.0
var _sent := false
var _north := true
var _pair := []
var _rally_until := 0.0
var _recall := false
var _reply: Node
var warning_until := 0.0
var _warn_on_return := false
var guarding := false
var key_taken := false
var _intercept_at := 0.0
signal wiped
signal alarm

func step_range(loud: float) -> float:
	if not alerted and Game.get("power") == true: loud *= 0.7
	return loud * 0.5 if cutting else loud

func add(m: Node) -> void:
	men.append(m)
	m.squad = self

func alive_men() -> Array:
	return men.filter(func(m): return is_instance_valid(m) and not m.is_down())

func checks_lid(man: Trooper, pos: Vector3) -> bool:
	var d := man.global_position.distance_squared_to(pos)
	var closer := 0
	for other in alive_men():
		if other == man: continue
		var dist: float = other.global_position.distance_squared_to(pos)
		if dist < d or (dist == d and other.id < man.id): closer += 1
	return closer < 2

func hit_from(src: Vector3) -> void:
	hits += 1
	if guarding or time < rest_until: return
	var p: Player = Game.player
	var ray := PhysicsRayQueryParameters3D.create(src + Vector3.UP * 1.4, p.global_position + Vector3.UP * 0.65, 1)
	if not p.crouching and p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty() and player_still > 2.0:
		last_hit = -INF
		return
	if time - last_hit > 1.2:
		last_hit = time
		return
	last_hit = -INF
	rest_until = time + 1.7
	flank_cd = maxf(flank_cd, 4.0)
	var reloading := false
	for m in alive_men():
		if m.state == "peek": m._end_peek()
		if m.state == "flank": m._go_cover("near")
		if not reloading and m.state in ["duck", "hide"] and not m.busy() and m.mag < m.GUNS[m.weapon]["mag"]:
			m._reload()
			reloading = true

func _physics_process(d: float) -> void:
	if Game.player == null or Game.player.dead: return
	if _pending_win and not _won and not men.any(func(m): return is_instance_valid(m) and not m._rounds.is_empty()):
		_won = true
		_crow_at = time + 3.6
		wiped.emit()
	time += d
	if _won:
		if time >= _crow_at:
			_crow_at = INF
			if Game.moment == 3: Sfx.at("far_crow", Game.player.global_position + Vector3(18, 7, -16), -3.0, 0.92, 90.0)
		return
	bark_cd -= d
	flank_cd -= d
	shooters = 0
	for m in alive_men():
		if m.state == "peek" and not m.quiet: shooters += 1
	var p = Game.player
	if p == null: return
	if last_seen.distance_to(_pp) > 2.5:
		_pp = last_seen
		player_still = 0.0
	else: player_still += d
	if not alerted: return
	var al := alive_men()
	if guarding and (key_taken or time - last_seen_t > 5.0 or last_seen.x < 46.0):
		guarding = false
	if not key_taken and time - last_seen_t < 0.25 and last_seen.x > 48.0 and p.get_meta("sprinting", false):
		_intercept(al)
	_keep_alive(d)
	if time < regroup_until or time < _rally_until: return
	if time - last_seen_t >= 4.0:
		if time - last_seen_t >= 6.25 and not al.is_empty(): _search(al)
		return
	if al.size() < 2 or al.any(func(m): return m.state == "flank"): return
	if time >= _push_cd and shooters > 0:
		for m in al:
			if m.state != "hide" or m.busy() or m._suppress > 0 or m.global_position.distance_to(last_seen) < 21: continue
			m._go_cover("push")
			_push_cd = time + 7.0
			flank_cd = maxf(flank_cd, 3.5)
			return
	if flank_cd > 0 or flank_count >= 5: return
	flank_cd = 0.8
	var cand := al.filter(func(m): return m.state == "hide" and not m.busy() and m._suppress <= 0)
	cand.sort_custom(func(a, b): return a.global_position.distance_to(last_seen) < b.global_position.distance_to(last_seen))
	for m in cand:
		m.start_flank()
		if m.state == "flank":
			flank_count += 1
			flank_cd = 12.0
			break

func _intercept(al: Array) -> void:
	if time < _intercept_at: return
	_intercept_at = time + 0.18
	al.sort_custom(func(a, b): return a.global_position.distance_to(last_seen) < b.global_position.distance_to(last_seen))
	for m in al:
		if m.global_position.distance_to(last_seen) >= 14.0: return
		if m.state == "move" and m._post.is_finite(): continue
		if not m.can_see() or m.busy() or m._suppress > 0: continue
		if not guarding:
			guarding = true
			# Стрілець спиняє ривок, двоє з тилу прикривають ворота й пролом.
			var rear := al.filter(func(a): return a != m and not a.busy())
			for post in [Vector3(86, 0, -6), Vector3(80.6, 0, -10.2)]:
				rear.sort_custom(func(a, b): return a.global_position.distance_to(post) < b.global_position.distance_to(post))
				if not rear.is_empty(): rear.pop_front().guard(post)
		if m.state != "peek" or m.quiet: m._start_peek()
		_intercept_at = time + 0.8
		return

func _search(al: Array) -> void:
	if not _sent:
		_sent = true
		al.sort_custom(func(a, b): return a.global_position.distance_to(last_seen) < b.global_position.distance_to(last_seen))
		for m in al: m.patrol_at = time
		for i in mini(2, al.size()): al[i].pursue(i)
		bark(al[0], "lost", 1.0, true)
		if al.size() > 1: _reply = al[1]
		if not al.any(func(m): return m.state == "flank"): _send_flanker(al.slice(2))
	if is_instance_valid(_reply) and not _reply.is_down() and bark(_reply, "push"): _reply = null
	if not _recall and not al.any(func(m): return m.state == "search"):
		_recall = true
		_reply = null
		bark(al[0], "retreat", 1.0, true)
		for m in al:
			if m.state == "flank": m._go_cover("patrol")
	for m in al:
		if time >= m.patrol_at and m.state in ["hide", "duck"] and not m.busy(): m._go_cover("patrol")

func _send_flanker(reserve: Array) -> void:
	for m in reserve:
		if m.busy(): continue
		m.start_flank()
		if m.state == "flank":
			_north = not _north
			return

func flank_point(m: Node3D) -> Vector3:
	# Бічний простріл відносно напрямку на основну групу.
	var axis := Vector3(70, 0, 5) - last_seen
	axis.y = 0
	if _sent or axis.length() < 3: axis = Vector3.RIGHT
	var best := Vector3.INF
	var score := 50.0 if _sent else 32.0
	var map := m.get_world_3d().navigation_map
	for angle in [72, -72, 88, -88, 105, -105, 65, -65]:
		if _sent and (angle > 0) != _north: continue
		for radius in [13, 14, 16]:
			var goal: Vector3 = last_seen + axis.normalized().rotated(Vector3.UP, deg_to_rad(angle)) * radius
			if _sent: goal.x = maxf(40.0, goal.x)
			if goal.x < 28.0: continue
			var at := NavigationServer3D.map_get_closest_point(map, goal)
			if at.distance_to(goal) > 0.8 or at.distance_to(m.global_position) < 4 or at.distance_to(last_seen) < 12.5: continue
			var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.4, last_seen + Vector3.UP * eye_height, 1)
			if not _sent and not m.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): continue
			var w := path(m.global_position, at)
			if w.is_empty() or w[-1].distance_to(at) > 0.6: continue
			var cost := 0.0
			for j in range(1, w.size()):
				cost += w[j].distance_to(w[j-1])
				if Geometry3D.get_closest_point_to_segment(last_seen, w[j-1], w[j]).distance_to(last_seen) < 4: cost += 40
			if cost < score:
				best = at
				score = cost
	return best

# ---------- що бачить гравець ----------
func view_ang(q: Vector3) -> float:
	# кут між поглядом гравця й точкою, на площині
	var c: Camera3D = Game.player.cam
	var f := -c.global_basis.z
	var to := q - c.global_position
	return absf(angle_difference(atan2(f.x, f.z), atan2(to.x, to.z)))

func in_sight(q: Vector3) -> bool:
	var c: Camera3D = Game.player.cam
	if not c.is_position_in_frustum(q): return false
	var r := PhysicsRayQueryParameters3D.create(c.global_position, q, 1)
	return c.get_world_3d().direct_space_state.intersect_ray(r).is_empty()

func rally() -> void:
	_rally_until = time + 7.0
	var al := alive_men()
	al.sort_custom(func(a, b): return a.global_position.distance_to(last_seen) < b.global_position.distance_to(last_seen))
	_pair = al.slice(0, 2)

func holding(m: Trooper) -> bool:
	return time < _rally_until and not guarding and m not in _pair

func _keep_alive(d: float) -> void:
	# Другий визирає на підміну, поки перший ще веде вогонь.
	_look_cd -= d
	_show_cd -= d
	if _look_cd > 0.0: return
	_look_cd = 0.12
	var al := alive_men()
	var facing := false
	var visible := 0
	for m in al:
		if view_ang(m.global_position) < 0.8: facing = true
		if m.state in ["peek", "move", "flank", "search"] and view_ang(m.global_position) < 0.8 and in_sight(m.model.chest_pos()) and in_sight(m.model.head_pos()):
			visible += 1
	_unseen = _unseen + 0.12 if visible == 0 else 0.0
	if not facing or _show_cd > 0.0 or time - last_seen_t > 4.0: return
	var relief := time > 10.0 and kills < 3 and visible == 1 and shooters == 1 and al.size() >= 3
	if not relief and _unseen < 0.2: return
	var best: Node = null
	var bs := INF
	for m in al:
		if m.state != "hide" or m.busy() or m._suppress > 0 or holding(m): continue
		var s: float = view_ang(m.global_position) * 6.0 + m.global_position.distance_to(_pp) * 0.25 + randf() * 2.0
		if not in_sight(m.global_position + Vector3(0, 1.55, 0)): s += 5.0
		if s < bs:
			bs = s
			best = m
	if best == null: return
	_show_cd = 0.9 if relief else 0.45
	if relief: best.start_look()
	else: best.show_up()

func lonely() -> bool: return _unseen > 0.3      # гравець зараз нікого не бачить на повен зріст

func signal_by(who: Node) -> void:
	# Один обходить, інший вистромлюється й показує рукою.
	var n := shooters
	for m in alive_men():
		if n >= 2: break
		if m == who or m.state != "hide" or m.busy() or m._suppress > 0: continue
		m._start_peek()
		n += 1

var _light_at := -99.0

func spot_light(by: Node) -> void:
	if time - _light_at < 20.0: return
	if not Voice.has("n_light_1") and not Voice.has("n_light_2"): return
	var id := Voice.pick("n_light")
	if not Voice.has(id): return
	_light_at = time
	barks += 1
	bark_cd = Voice.say(id, by, 9.0, 110.0) + 0.5

func see(pos: Vector3, by: Node) -> void:
	if _sent:
		_warn_on_return = true
		_sent = false
		_recall = false
		_reply = null
		player_still = 0.0
	last_seen = pos
	last_seen_t = time
	seen_from = by.global_position
	eye_height = Game.player.eye_pos().y - pos.y
	if not alerted: alert(pos, by)

func warning_fire(burst_time: float) -> bool:
	if _warn_on_return:
		_warn_on_return = false
		warning_until = time + maxf(0.8, burst_time)
	if warning_shots > 0:
		warning_shots -= 1
		return true
	return time < warning_until

func alert(pos: Vector3, by: Node) -> void:
	if alerted or Game.player.dead: return
	alerted = true
	last_seen = pos
	if last_seen_t < 0.0: last_seen_t = time - 1.0
	Voice.interrupt()
	for m in men:
		if is_instance_valid(m) and not m.is_down(): m.on_alarm(randf_range(0.0, 0.7) if m != by else 0.0)
	alarm.emit()
	if _light_at != time: bark(by, "see" if time - last_seen_t < 0.5 else "alert", 1.0, true)

func bark(m: Node, what: String, chance := 1.0, force := false) -> bool:
	if Game.player.dead or _won: return false
	# Один голос за раз, щоб перемовлялися, а не галасували хором.
	if not is_instance_valid(m) or (bark_cd > 0.0 and not force) or randf() > chance: return false
	var id := Voice.pick("b_%s_%s" % [m.id, what])
	if id == "": return false
	barks += 1
	bark_cd = Voice.say(id, m, 9.0, 110.0) + randf_range(0.35, 1.1)
	return true

func on_down(m: Node) -> void:
	if Game.player.dead or _won: return
	kills += 1
	for k in taken.keys():
		if taken[k] == m: taken.erase(k)
	var al := alive_men()
	if al.is_empty():
		_pending_win = true
		return
	if time < _rally_until and m in _pair:
		_pair.erase(m)
		for mate in al:
			if mate not in _pair:
				_pair.append(mate)
				break
	var near: Node = null
	for a in al:
		if near == null or a.global_position.distance_to(m.global_position) < near.global_position.distance_to(m.global_position): near = a
	if kills != 2 and al.size() > 1: _later_bark(near, "mate_down", 0.7)
	if kills >= 3: max_shooters = 1
	if kills == 2:
		regroup_until = time + 6.0
		bark(near, "retreat", 1.0, true)
		for a in al: a._go_cover("back")
	if al.size() == 1: al[0].last_one()

func _later_bark(m: Node, what: String, t: float) -> void:
	await get_tree().create_timer(t, false).timeout
	if is_instance_valid(m) and not m.is_down() and not _pending_win: bark(m, what)

func pick_cover(m: Node, mode: String) -> int:
	# mode: near, flank, push, back, show. Воліє укриття за 12–25 м від гравця й у нього перед очима,
	# а для перебіжок — такі, щоб дорога до них була на виду.
	var p := last_seen
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var my: Vector3 = m.global_position
	var others := []
	for o in alive_men():
		if o != m:
			others.append(o.global_position)
			others.append(o._goal)
	var list := []
	var patrol := -1
	var nearest := INF
	for i in covers.size():
		if taken.has(i) and is_instance_valid(taken[i]) and taken[i] != m: continue
		if avoid.get(i, -1.0) > time: continue
		var c: Vector3 = covers[i]["p"]
		var dp := c.distance_to(p)
		var dm := c.distance_to(my)
		if mode == "patrol":
			if c.x < 48.0 or dm < 3.0: continue
			var cost := absf(dm - 6.0) + randf()
			if cost >= nearest or others.any(func(o): return o.distance_to(c) < 1.7): continue
			nearest = cost
			patrol = i
			continue
		if dp < 7.5 or dp > 32.0 or dm > 26.0: continue
		if c.x < minf(p.x - 2.0, 43.5): continue      # за ворота листоноші за спину не бігають: там їх не видно за муром
		if dm < 1.5 and mode != "near": continue
		if mode == "back" and c.x < 66.0: continue
		var va := absf(atan2(c.z - p.z, c.x - p.x))
		var s := randf() * 0.8
		if dp < 12.0 or dp > 25.0: s -= 3.0
		match mode:
			"rally": s -= c.distance_to(Vector3(69, 0, 5)) * 0.8 + dm * 0.15
			"near": s -= dm * 0.32 + absf(dp - (23.0 if time < 12.0 else 17.0)) * 0.32 + clampf(va - 0.45, 0.0, 1.6) * 2.4
			"push":
				if dp < 12 or dp > 21 or dp > my.distance_to(p) - 3: continue
				s -= dm * 0.2 + absf(dp - 15.0) * 0.45 + clampf(va - 0.45, 0.0, 1.6) * 2.4
			"back": s -= c.distance_to(Vector3(73, 0, 5)) * 0.65 + dm * 0.08
			"show":
				if va > 0.7 or dm > 11.0: continue
				s -= absf(dm - 5.0) * 0.25 + absf(dp - 16.0) * 0.35
		for o in others:
			var od: float = o.distance_to(c)
			if od < 1.7: s -= 99.0
			elif od < 3.0: s -= 3.0
		if s > -70: list.append([s, i])
	if mode == "patrol": return patrol
	list.sort_custom(func(a, b): return a[0] > b[0])
	var best := -1
	var bs := -INF
	var tries := 0
	var good := 0
	for e in list:
		tries += 1
		if tries > 26 or e[0] < bs - 3.0: break
		var c: Vector3 = covers[e[1]]["p"]
		var s: float = e[0]
		# має ховати навприсядки й давати стріляти стоячи (або з-за краю)
		# Поки листоноша присів, вибираємо точку для наступного обміну вогнем.
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * maxf(eye_height, 1.55), c + Vector3.UP * 0.85, 1)
		if space.intersect_ray(q).is_empty(): continue
		q.to = c + Vector3.UP * 1.05
		if space.intersect_ray(q).is_empty(): s -= 3.6
		q.to = c + Vector3(0, 1.48, 0)
		if not space.intersect_ray(q).is_empty(): s -= 8.0
		# краще те, за яким стрілець видний по пояс, а не лише маківкою
		q.to = c + Vector3(0, 1.1, 0)
		if not space.intersect_ray(q).is_empty(): s -= 2.0
		if mode in ["show", "push"]:
			# частка дороги, яку гравець побачить
			var w := path(my, c)
			var n := 0
			for k in 5:
				var at := _along(w, (k + 1) / 6.0)
				q.from = p + Vector3.UP * eye_height
				q.to = at + Vector3(0, 1.2, 0)
				if space.intersect_ray(q).is_empty(): n += 1
			s += n * 0.6
		if s > bs:
			bs = s
			best = e[1]
		good += 1
		if good >= 9: break
	return best

func _along(w: PackedVector3Array, k: float) -> Vector3:
	if w.is_empty(): return Vector3.ZERO
	var l := 0.0
	for i in range(1, w.size()): l += w[i - 1].distance_to(w[i])
	var left := l * k
	for i in range(1, w.size()):
		var g := w[i - 1].distance_to(w[i])
		if left <= g and g > 0.0: return w[i - 1].lerp(w[i], left / g)
		left -= g
	return w[w.size() - 1]

func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var map: RID = get_viewport().world_3d.navigation_map
	return NavigationServer3D.map_get_path(map, from, to, true)
