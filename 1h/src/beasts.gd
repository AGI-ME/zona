extends Node3D
# Мокляк (М1) і Луна (М4)
signal luna_dead
signal mok_dead(by_trap: bool)

const WALKER := "res://assets/people_creatures_props/mutant_walker.glb"
const CRAWLER := "res://assets/people_creatures_props/mutant_crawler.glb"
var moks := []
var luna: Luna
var m := -1
var _t := 0.0
var _second_t := -1.0

func build():
	for i in 2:
		var w := Mok.new(); w.idx = i; add_child(w); w.setup(); w.sleep(); moks.append(w)
		w.died.connect(func(tr): mok_dead.emit(tr))
	luna = Luna.new(); add_child(luna); luna.setup(); luna.sleep()
	luna.died.connect(func(): luna_dead.emit())
	G.noise.connect(_on_noise)
	enter(-1, false)

func enter(mm: int, _jumped: bool):
	m = mm; _t = 0.0; _second_t = -1.0
	for w in moks: w.sleep()
	luna.sleep()
	var on := m == 1 or m == 4
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if m == 1:
		moks[0].wake(Vector3(-0.2, 0, 41.2))
		if OS.get_environment("BT") == "mok": moks[0].wake(Vector3(0.3, 0, 45.9)); moks[0].alert()
	elif m == 4:
		if OS.get_environment("BT") == "luna" and G.player and G.player.has_method("teleport"): G.player.teleport(Vector3(-32.5, 0.1, -50), 90.0)
		luna.wake()

func _on_noise(p: Vector3, loud: float):
	if m == 1:
		for w in moks: w.hear(p, loud)
	elif m == 4: luna.hear(p, loud)

func _physics_process(d):
	_t += d
	if m == 1:
		if _second_t < 0.0 and moks[0].state != Mok.IDLE: _second_t = 12.0
		if _second_t > 0.0:
			_second_t -= d
			if _second_t <= 0.0:
				_second_t = 0.0
				if moks[1].state == Mok.OFF:
					moks[1].wake(Vector3(-2.0, 0, 30)); moks[1].alert()

class U:
	static func ap(n: Node) -> AnimationPlayer:
		var r := n.find_children("*", "AnimationPlayer", true, false)
		return r[0] if r.size() else null

	static func sk(n: Node) -> Skeleton3D:
		var r := n.find_children("*", "Skeleton3D", true, false)
		return r[0] if r.size() else null

	static func wet_skin(root: Node, tint: Color, rough: float, rim: float, spec := 0.75):
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var src = mi.get_active_material(i)
				var mt: StandardMaterial3D = src.duplicate() if src is StandardMaterial3D else StandardMaterial3D.new()
				mt.albedo_color = tint
				mt.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				mt.roughness_texture = null; mt.roughness = rough
				mt.metallic_texture = null; mt.metallic = 0.0; mt.metallic_specular = spec
				mt.emission_enabled = false
				mt.rim_enabled = true; mt.rim = rim; mt.rim_tint = 0.3
				mi.set_surface_override_material(i, mt)

# =========================== МОКЛЯК ===========================
class Mok extends CharacterBody3D:
	signal died(by_trap: bool)
	enum {OFF, IDLE, WALK, STRIKE, FROZEN, DYING, DEAD}
	const SC := 0.585
	const FOOT := 0.775      # від початку моделі до землі
	var idx := 0
	var last_hit := 0; var hits := 0
	var state := OFF
	var hp := 330.0
	var model: Node3D; var pivot: Node3D
	var ap: AnimationPlayer; var sk: Skeleton3D; var anim := ""
	var legs := []; var spine := []; var arms := []; var head := -1
	var ph := 0.0; var t := 0.0; var moan := 2.0; var spd := 0.0; var atk := 0.0; var hitk := 0.0; var hitdir := Vector3.ZERO
	var stuck := 0.0; var detour := PackedVector3Array(); var cool := 0.0; var did := false; var wait := 0.0
	var fall := 0.0; var fdir := 1.0; var step_s := 0.0

	func setup():
		name = "Mokliak%d" % idx
		collision_layer = 4; collision_mask = 1
		floor_max_angle = deg_to_rad(55); floor_snap_length = 0.4
		var cs := CollisionShape3D.new(); var c := CapsuleShape3D.new(); c.radius = 0.30; c.height = 1.72; cs.shape = c; cs.position.y = 0.88; add_child(cs)
		pivot = Node3D.new(); add_child(pivot)
		model = G.model(WALKER); model.scale = Vector3.ONE*SC; model.position.y = FOOT; model.rotation.y = PI; pivot.add_child(model)
		U.wet_skin(model, Color(1.05, 1.35, 1.30) if idx == 0 else Color(0.85, 1.2, 1.1), 0.30, 0.3)
		ap = U.ap(model); sk = U.sk(model)
		if ap:
			anim = ap.get_animation_list()[0]; ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			ap.get_animation(anim).loop_mode = Animation.LOOP_LINEAR; ap.play(anim); ap.advance(idx*2.7)
		if sk:
			for s in ["L", "R"]:
				legs.append([sk.find_bone("Leg1.%s_Armature" % s), sk.find_bone("Leg2.%s_Armature" % s), sk.find_bone("Foot1.%s_Armature" % s), sk.find_bone("Foot2.%s_Armature" % s)])
				arms.append([sk.find_bone("Arm1.%s_Armature" % s), sk.find_bone("Arm2.%s_Armature" % s)])
			for b in ["Spine1_Armature", "Spine2_Armature", "Spine3_Armature"]: spine.append(sk.find_bone(b))
			head = sk.find_bone("Neck_Armature")
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			mi.extra_cull_margin = 1.0

	func sleep():
		state = OFF; visible = false; collision_layer = 0
		process_mode = Node.PROCESS_MODE_DISABLED
		if is_in_group("trappable"): remove_from_group("trappable")

	func wake(p: Vector3):
		process_mode = Node.PROCESS_MODE_INHERIT
		visible = true; collision_layer = 4; state = IDLE; hp = 330.0; t = 0.0; moan = 2.2; atk = 0.0; hitk = 0.0; fall = 0.0; spd = 0.0; stuck = 0.0; detour = PackedVector3Array()
		position = Vector3(p.x, G.h(p.x, p.z)+0.05, p.z); velocity = Vector3.ZERO; rotation = Vector3(0, PI, 0)
		pivot.transform = Transform3D(); model.visible = true
		if has_meta("trapped"): remove_meta("trapped")
		if not is_in_group("trappable"): add_to_group("trappable")

	func alert():
		if state == IDLE:
			state = WALK
			if G.sfx: G.sfx.play("moklyak_moan%d" % randi_range(1, 3), global_position+Vector3.UP*1.5, 4.0, randf_range(0.85, 1.0))
			moan = randf_range(3.5, 6.0)

	func hear(p: Vector3, loud: float):
		if state == IDLE and p.distance_to(global_position) < loud: alert()

	func hit(dmg: float, pos: Vector3, dir: Vector3, _part := ""):
		if state == OFF or state == FROZEN: return
		# дріб влучає вісьмома шротинами разом — бризки й звук не множимо
		var now := Time.get_ticks_msec()
		if now-last_hit > 50: hits = 0
		hits += 1; last_hit = now
		if hits <= 3 and G.fx and G.fx.has_method("blood"): G.fx.blood(pos, dir)
		if hits == 1 and G.sfx: G.sfx.play("imp_flesh", pos, 0.0, randf_range(0.8, 1.0))
		if state >= DYING: return
		var headshot := pos.y > global_position.y+1.42 or _part == "head"
		hp -= dmg*(1.8 if headshot else 1.0)
		hitk = minf(1.0, hitk+clampf(dmg/45.0, 0.15, 0.8)); hitdir = dir; cool = maxf(cool, 0.4)
		alert()
		if state == STRIKE and hitk > 0.8: state = WALK; atk = 0.0
		if hp <= 0.0:
			state = DYING; fall = 0.0; collision_layer = 0
			fdir = 1.0 if dir.dot(-global_transform.basis.z) > 0.2 else -1.0     # куля в спину — падає вперед
			remove_from_group("trappable")
			if G.sfx: G.sfx.play("moklyak_moan3", global_position+Vector3.UP, 3.0, 0.7)
			died.emit(false)

	func trap_freeze():
		state = FROZEN; velocity = Vector3.ZERO

	func trap_shatter():
		state = DEAD; visible = false; collision_layer = 0
		if is_in_group("trappable"): remove_from_group("trappable")
		died.emit(true)

	func _physics_process(d):
		if state in [OFF, FROZEN, DEAD]: return
		t += d; cool = maxf(0.0, cool-d); hitk = move_toward(hitk, 0.0, d*2.2)
		var pl = G.player
		var to := Vector3(0, 0, 30); var dist := 99.0
		if pl:
			to = pl.global_position-global_position; to.y = 0.0; dist = to.length()
		var want := 0.0; var dir := to.normalized() if dist > 0.05 else -global_transform.basis.z
		match state:
			IDLE:
				moan -= d
				if moan <= 0.0:
					moan = randf_range(4.0, 7.0)
					if G.sfx: G.sfx.play("moklyak_moan%d" % randi_range(1, 2), global_position+Vector3.UP*1.5, 0.0, randf_range(0.8, 0.95))
				if t > 1.1: alert()
			WALK:
				moan -= d
				if moan <= 0.0:
					moan = randf_range(3.0, 6.5)
					if G.sfx: G.sfx.play("moklyak_moan%d" % randi_range(1, 3), global_position+Vector3.UP*1.5, 2.0, randf_range(0.85, 1.05))
				want = 2.35 if dist < 6.5 else 1.5
				if idx == 1 and dist > 7.5 and G.trap:
					# другий обережніший: обходить завмерті, доки голод не засліпить зблизька
					for tr in G.trap.traps:
						if not tr.on: continue
						var aw: Vector3 = global_position-tr.pos; aw.y = 0.0
						var gap: float = aw.length()-tr.r
						if gap < 1.3 and aw.dot(dir) < 0.3:
							var sd := dir.cross(Vector3.UP)
							if sd.dot(aw) < 0.0: sd = -sd
							dir = (dir+sd*(1.3-gap)*1.6+aw.normalized()*maxf(0.0, 0.5-gap)*2.0).normalized()
				if hitk > 0.05: want *= 0.25
				if stuck > 0.9 and detour.is_empty():
					detour = G.path(global_position, pl.global_position) if pl else PackedVector3Array(); stuck = 0.0
					if detour.size() <= 2:
						# обійти кут боком
						var side := dir.cross(Vector3.UP)*(1.0 if randf() < 0.5 else -1.0)
						detour = PackedVector3Array([global_position, global_position+side*2.2+dir*0.3])
				if detour.size() > 0:
					var w := detour[0]-global_position; w.y = 0.0
					if w.length() < 0.5: detour.remove_at(0)
					else: dir = w.normalized()
				if dist < 1.55 and cool <= 0.0:
					state = STRIKE; atk = 0.0; did = false
					if G.sfx: G.sfx.play("moklyak_attack", global_position+Vector3.UP*1.4, 4.0)
			STRIKE:
				atk += d; want = 0.7 if atk < 0.45 else 0.0
				if atk > 0.5 and not did:
					did = true
					if dist < 1.95 and pl and pl.has_method("hurt"):
						pl.hurt(24.0, global_position+Vector3.UP, "claw")
						if G.sfx: G.sfx.play("claw", pl.global_position+Vector3.UP, 0.0, 0.8)
				if atk > 1.15: state = WALK; cool = 0.8
			DYING:
				fall += d
				if fall > 14.0: state = DEAD
		if state != DYING and dir.length() > 0.1:
			rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0-exp(-d*(3.0 if state != IDLE else 0.6)))
		spd = move_toward(spd, want, d*2.5)
		var fw := -global_transform.basis.z
		# кульгає: рух поривками в такт кроку
		var lurch := 0.75+0.45*maxf(0.0, sin(ph*TAU*2.0+0.6))
		velocity.x = fw.x*spd*lurch + hitdir.x*hitk*1.2; velocity.z = fw.z*spd*lurch + hitdir.z*hitk*1.2
		if state == DYING: velocity.x *= 0.0; velocity.z *= 0.0
		velocity.y = velocity.y-12.0*d if not is_on_floor() else -0.5
		var before := global_position
		move_and_slide()
		if global_position.y < G.h(global_position.x, global_position.z): global_position.y = G.h(global_position.x, global_position.z); velocity.y = 0.0
		var moved := Vector2(global_position.x-before.x, global_position.z-before.z).length()
		if want > 0.5 and moved < spd*d*0.3: stuck += d
		else: stuck = maxf(0.0, stuck-d*0.5)
		ph += moved/1.15
		step_s += moved
		if step_s > 0.62:
			step_s = 0.0
			if G.sfx: G.sfx.play("step_mud%d" % randi_range(1, 4), global_position, -5.0, 0.75)
		_animate(d)

	func _animate(d: float):
		if not sk or not ap: return
		if state == DYING:
			_die_pose(); return
		sk.reset_bone_poses(); ap.advance(d*(1.0 if state != STRIKE else 0.6))
		var g := clampf(spd/1.2, 0.0, 1.0)
		# тіло: нахил уперед, перевалювання на хвору ногу
		var sway := sin(ph*TAU)
		pivot.rotation = Vector3(-0.13*g, 0, sway*0.075*g)
		pivot.position = Vector3(sway*0.05*g, -0.045*g-absf(cos(ph*TAU))*0.03*g, 0)
		var inv := sk.global_transform.affine_inverse()
		var bx := global_transform.basis
		if hitk > 0.0: _rot(spine[1], inv.basis.orthonormalized()*(Vector3.UP.cross(hitdir)).normalized(), hitk*0.55)
		# руки тягнуться до гравця, удар — помах правою
		var reach := g*0.55
		if state == STRIKE: reach = 1.0
		var ax := (inv.basis.orthonormalized()*bx.x).normalized()
		_rot(spine[0], ax, -0.12*g)
		if head >= 0: _rot(head, ax, 0.10*g+0.05*sin(t*1.7))
		for i in 2:
			var up: float = reach*(0.85+0.15*sin(t*2.1+i*2.0))
			if state == STRIKE:
				var k := clampf(atk/0.42, 0.0, 1.0)
				up = (1.0+1.0*smoothstep(0.0, 1.0, k)) if atk < 0.42 else lerpf(2.0, 0.35, clampf((atk-0.42)/0.16, 0.0, 1.0))
				if i == 0: up *= 0.6
			_rot(arms[i][0], ax, up*1.15)
			if state == STRIKE and atk < 0.45: _rot(arms[i][1], ax, 0.5)
		# ноги: ступня стоїть на місці, поки тіло йде вперед
		if g > 0.02:
			for i in 2:
				var L = legs[i]
				var q := fposmod(ph+(0.0 if i == 0 else 0.5), 1.0)
				var st := 0.62; var half := 1.15*st*0.5
				var z: float; var y := 0.0
				if q < st: z = lerpf(half, -half, q/st)
				else:
					var u := (q-st)/(1.0-st); z = lerpf(-half, half, smoothstep(0.0, 1.0, u)); y = sin(u*PI)*(0.17 if i == 0 else 0.055)     # права волочиться
				var ank: Vector3 = sk.global_transform*sk.get_bone_global_pose(L[2]).origin
				var loc := to_local(ank)
				var tgt := Vector3(lerpf(loc.x, signf(loc.x)*0.12, 0.6), maxf(0.10, 0.10+y), -z)
				tgt = loc.lerp(tgt, g)
				_leg(L, inv*(to_global(tgt)), (inv.basis.orthonormalized()*(-bx.z)).normalized())

	func _rot(b: int, axis: Vector3, a: float):
		if b < 0 or axis.length() < 0.5: return
		var gp := sk.get_bone_global_pose(b)
		gp.basis = Basis(axis.normalized(), a)*gp.basis
		sk.set_bone_global_pose(b, gp)

	static func _arc(a: Vector3, b: Vector3) -> Basis:
		a = a.normalized(); b = b.normalized()
		var c := a.cross(b)
		if c.length() < 0.0001: return Basis()
		return Basis(c.normalized(), a.angle_to(b))

	func _leg(L, tgt: Vector3, fwd: Vector3):
		if L[0] < 0 or L[1] < 0 or L[2] < 0: return
		var h := sk.get_bone_global_pose(L[0]); var k := sk.get_bone_global_pose(L[1]); var f := sk.get_bone_global_pose(L[2])
		var a := h.origin.distance_to(k.origin); var b := k.origin.distance_to(f.origin)
		var v := tgt-h.origin; var l := clampf(v.length(), 0.05, (a+b)*0.995); v = v.normalized()
		var ca := clampf((a*a+l*l-b*b)/(2.0*a*l), -1.0, 1.0)
		var pole := (fwd-v*fwd.dot(v)).normalized()
		var kn := h.origin+v*a*ca+pole*a*sqrt(1.0-ca*ca)
		var foot := h.origin+v*l
		var fb := f.basis
		h.basis = _arc(k.origin-h.origin, kn-h.origin)*h.basis
		sk.set_bone_global_pose(L[0], h)
		k = sk.get_bone_global_pose(L[1]); f = sk.get_bone_global_pose(L[2])
		k.basis = _arc(f.origin-k.origin, foot-k.origin)*k.basis
		sk.set_bone_global_pose(L[1], k)
		f = sk.get_bone_global_pose(L[2]); f.basis = fb; sk.set_bone_global_pose(L[2], f)

	func _die_pose():
		# підламуються коліна, потім важко падає
		var k := clampf(fall/0.45, 0.0, 1.0); var f := clampf((fall-0.28)/0.62, 0.0, 1.0); f = f*f
		var b := sin(clampf((fall-0.9)/0.25, 0.0, 1.0)*PI)*0.03
		pivot.position = Vector3(0, lerpf(0.0, -0.32*(1.0-f), k)+f*0.12+b, 0)
		pivot.rotation = Vector3(-fdir*f*1.50, 0, f*0.12)
		if fall < 1.0:
			var inv := sk.global_transform.affine_inverse(); var ax := (inv.basis.orthonormalized()*global_transform.basis.x).normalized()
			sk.reset_bone_poses(); ap.advance(0.0)
			_rot(head, ax, -0.5*f*fdir)
			if f < 0.8:
				for L in legs:
					var ank: Vector3 = to_local(sk.global_transform*sk.get_bone_global_pose(L[2]).origin)
					_leg(L, inv*to_global(Vector3(ank.x, 0.10, lerpf(ank.z, 0.1, k))), (inv.basis.orthonormalized()*(-global_transform.basis.z)).normalized())
			for A in arms: _rot(A[0], ax, 1.4*f*fdir)
			if f >= 0.95 and step_s < 50.0:
				step_s = 99.0
				if G.sfx: G.sfx.play("land", global_position, 0.0, 0.7)

# =========================== ЛУНА ===========================
class Luna extends StaticBody3D:
	signal died
	enum {OFF, FAR, SHOW, STALK, FLEE, LUNGE, RETREAT, DEAD}
	const SC := 0.0108
	var last_hit := 0; var hits := 0
	var state := OFF
	var hp := 580.0
	var model: Node3D; var ap: AnimationPlayer; var anim := ""; var sk: Skeleton3D; var head := -1
	var t := 0.0; var st := 0.0                      # час моменту, час стану
	var ppos := Vector3.ZERO                         # точка на підлозі, за якою йде
	var surf := 0; var up := Vector3.UP; var fwd := Vector3.FORWARD
	var vis := Vector3.ZERO
	var path := PackedVector3Array(); var repath := 0.0
	var heard := Vector3.ZERO; var heard_t := 99.0
	var lit := 0.0; var los := false; var chk := 0.0; var fear := 0.0
	var said := 0; var snd := 2.0; var say_t := 1.5; var crawl; var breath
	var shown := false; var clawed := false; var hitk := 0.0; var spd := 0.0; var wounds := 0.0; var lunge_from := Vector3.ZERO
	var flinch := 0
	var eyes := []; var eye_m: StandardMaterial3D
	var pts := []; var goal := Vector3.ZERO; var fall := 0.0; var rays := 0.0; var hop := 0.0

	func setup():
		name = "Luna"
		collision_layer = 4; collision_mask = 0
		var cs := CollisionShape3D.new(); var c := CapsuleShape3D.new(); c.radius = 0.34; c.height = 1.75; cs.shape = c
		cs.rotation.x = PI/2; cs.position = Vector3(0, 0.30, 0.35); add_child(cs)
		model = G.model(CRAWLER); model.scale = Vector3.ONE*SC; model.rotation.y = PI; add_child(model)
		U.wet_skin(model, Color(0.25, 0.225, 0.205), 0.43, 0.12, 0.42)
		ap = U.ap(model); sk = U.sk(model)
		if sk: head = sk.find_bone("mixamorig_Neck_04")
		if ap:
			anim = ap.get_animation_list()[0]; ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			ap.get_animation(anim).loop_mode = Animation.LOOP_LINEAR; ap.play(anim)
		for mi in model.find_children("*", "MeshInstance3D", true, false): mi.extra_cull_margin = 1.0
		# очі ловлять промінь ліхтаря, як у нічного звіра
		var em := SphereMesh.new(); em.radius = 0.017; em.height = 0.034; em.radial_segments = 8; em.rings = 4
		eye_m = StandardMaterial3D.new(); eye_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; eye_m.albedo_color = Color(1.0, 0.93, 0.68); eye_m.disable_fog = true
		em.material = eye_m
		for i in 2:
			var e := MeshInstance3D.new(); e.mesh = em; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; e.visible = false; add_child(e); eyes.append(e)

	func sleep():
		state = OFF; visible = false; collision_layer = 0; process_mode = Node.PROCESS_MODE_DISABLED
		_quiet()

	func _quiet():
		for s in [crawl, breath]:
			if s and is_instance_valid(s):
				if G.sfx and G.sfx.has_method("stop_loop"): G.sfx.stop_loop(s)
				else: s.queue_free()
		crawl = null; breath = null

	func wake():
		process_mode = Node.PROCESS_MODE_INHERIT
		pts = []
		if G.interior and "beast_points" in G.interior:
			for p in G.interior.beast_points:
				if p is Vector3: pts.append(p)
				elif p is Node3D: pts.append(p.global_position)
		if pts.is_empty(): pts = [Vector3(-48, 0, -50), Vector3(-46, 0, -56), Vector3(-38, 0, -56), Vector3(-34, 0, -45), Vector3(-44, 0, -45)]
		hp = 580.0; t = 0.0; flinch = 0; heard_t = 99.0; lit = 0.0; fear = 0.0; said = 0; snd = 2.6; say_t = 0.35; shown = false; hitk = 0.0; wounds = 0.0; fall = 0.0; surf = 0; up = Vector3.UP; hop = 0.0; goal = Vector3.ZERO
		ppos = _far_pt(); vis = ppos; global_position = ppos
		visible = false; collision_layer = 0
		if has_meta("trapped"): remove_meta("trapped")
		if G.sfx and G.sfx.has_method("loop_at"):
			crawl = G.sfx.loop_at("luna_crawl", self, -4.0); breath = G.sfx.loop_at("luna_breath", self, -9.0)
		_go_st(FAR)

	var dbg := OS.get_environment("BT") != ""
	func _go_st(s: int):
		if dbg: print("луна %.1f %s->%s pp=%s pos=%s dist=%.1f lit=%.2f los=%s surf=%d" % [t, state, s, _pp().snappedf(0.1), ppos.snappedf(0.1), _pp().distance_to(ppos), lit, los, surf])
		state = s; st = 0.0; path = PackedVector3Array(); repath = 0.0

	func _pp() -> Vector3: return G.player.global_position if G.player else Vector3(-28, 0, -50)
	func _eye() -> Vector3: return G.player.cam.global_position if (G.player and "cam" in G.player and G.player.cam) else _pp()+Vector3(0, 1.6, 0)

	func _far_pt() -> Vector3:
		var best = pts[0]; var bd := -1.0
		for p in pts:
			var dd: float = p.distance_to(_pp())+randf()*3.0
			if dd > bd: bd = dd; best = p
		return best

	# точка, звідки її видно: у прямій видимості, якнайближче до 7–11 м
	func _show_pt() -> Vector3:
		var e := _eye(); var best := Vector3.INF; var bs := 1e9
		var f: Vector3 = -G.player.cam.global_transform.basis.z if (G.player and "cam" in G.player and G.player.cam) else Vector3.LEFT
		var cand := pts.duplicate()
		for a in 14:
			var dr := f.rotated(Vector3.UP, (a-6.5)*0.13); dr.y = 0.0; dr = dr.normalized()
			var h := _ray(e, e+dr*15.0)
			var l: float = e.distance_to(h.position)-0.9 if h else 14.0
			if l > 4.5:
				var q := e+dr*minf(l, 7.0); q.y = 0.0; cand.append(q)
		for p in cand:
			var c: Vector3 = p+Vector3(0, 0.7, 0)
			if _ray(e, c): continue
			var dd := e.distance_to(c)
			if dd < 4.5 or dd > 17.0 or not _in(p): continue
			var s := absf(dd-6.8)+f.angle_to(c-e)*6.0
			if s < bs: bs = s; best = p
		return best

	func _facing(p: Vector3) -> bool:
		if not (G.player and "cam" in G.player and G.player.cam): return true
		var f: Vector3 = -G.player.cam.global_transform.basis.z; var v := p-_eye(); f.y = 0.0; v.y = 0.0
		return f.angle_to(v) < 0.6

	func _in(p: Vector3) -> bool: return p.x < -26.6 and p.x > -49.5 and p.z > -59.5 and p.z < -42.5

	func _ray(a: Vector3, b: Vector3) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(a, b, 1)
		return get_world_3d().direct_space_state.intersect_ray(q)

	func hear(p: Vector3, loud: float):
		if state == OFF or state == DEAD: return
		if p.distance_to(ppos) < loud*1.6: heard = p; heard_t = 0.0

	func hit(dmg: float, pos: Vector3, dir: Vector3, _part := ""):
		if state == OFF or not visible: return
		# дріб влучає вісьмома шротинами разом — бризки й звук не множимо
		var now := Time.get_ticks_msec()
		if now-last_hit > 50: hits = 0
		hits += 1; last_hit = now
		if hits <= 3 and G.fx and G.fx.has_method("blood"): G.fx.blood(pos, dir)
		if hits == 1 and G.sfx: G.sfx.play("imp_flesh", pos, 0.0)
		if state == DEAD: return
		hp -= dmg; hitk = minf(1.0, hitk+dmg/60.0); wounds += dmg
		if hp <= 0.0: _die(); return
		if wounds > 150.0 and state != FLEE and state != RETREAT:
			wounds = 0.0
			if G.sfx: G.sfx.play("luna_scream", global_position, 0.0, 1.35)
			_go_st(RETREAT); goal = _far_pt()

	func trap_freeze(): _go_st(DEAD)
	func trap_shatter(): visible = false; collision_layer = 0; _quiet(); died.emit()

	func _die():
		_go_st(DEAD); fall = 0.0; _quiet()
		if G.sfx: G.sfx.play("luna_scream", global_position, 4.0, 0.72)
		if G.story and G.story.has_method("say"): get_tree().create_timer(1.6).timeout.connect(func():
			if state == DEAD and G.moment == 4 and G.story: G.story.say("luna_dead"))
		died.emit()

	func _appear(p: Vector3, s: int):
		ppos = p; surf = s; visible = true; collision_layer = 4
		_anchor(); vis = _apos; up = _aup; global_position = vis

	var _apos := Vector3.ZERO; var _aup := Vector3.UP
	func _anchor():
		var c := ppos+Vector3(0, 1.3, 0)
		_apos = Vector3(ppos.x, 0.02, ppos.z); _aup = Vector3.UP
		var g := _ray(c, c-Vector3(0, 2.6, 0))
		if g: _apos = g.position
		if surf == 1:
			var h := _ray(c, c+Vector3(0, 3.2, 0))
			if h: _apos = h.position; _aup = Vector3.DOWN
			else: surf = 0
		elif surf == 2:
			var side := fwd.cross(Vector3.UP).normalized(); var bh := {}; var bl := 9.0
			for s in [1.0, -1.0]:
				var h := _ray(c, c+side*s*2.6)
				if h and h.position.distance_to(c) < bl: bh = h; bl = h.position.distance_to(c)
			if bh and absf(bh.normal.y) < 0.3: _apos = bh.position+Vector3(0, 0.35, 0); _aup = bh.normal
			else: surf = 0

	func _go(to: Vector3, v: float, d: float) -> float:
		repath -= d
		if repath <= 0.0 or path.is_empty():
			repath = 0.35; path = G.path(ppos, to)
			if path.size() > 0: path.remove_at(0)
			var e: Vector3 = path[path.size()-1] if path.size() > 0 else ppos
			if Vector2(e.x-to.x, e.z-to.z).length() > 0.5:
				# навмеш обривається біля меблів — вона перелазить
				var u := Vector3(0, 1.15, 0)
				if state == LUNGE or not _ray(e+u, Vector3(to.x, e.y, to.z)+u): path.append(Vector3(to.x, ppos.y, to.z))
		var left := v*d
		while path.size() > 0 and left > 0.0:
			var w := path[0]-ppos; w.y = 0.0; var l := w.length()
			if l < 0.05: path.remove_at(0); continue
			var s := minf(l, left); ppos += w/l*s; left -= s
			fwd = fwd.lerp(w/l, 1.0-exp(-d*9.0)).normalized()
			if s >= l: path.remove_at(0)
		spd = lerpf(spd, v if left < v*d*0.9 else 0.0, 1.0-exp(-d*10.0))
		return Vector2(to.x-ppos.x, to.z-ppos.z).length()

	func _look_light(d: float):
		chk -= d
		if chk <= 0.0:
			chk = 0.09
			var e := _eye(); los = visible and not _ray(e, global_position+up*0.3)
		var on := false
		if los and G.player and (not ("light_on" in G.player) or G.player.light_on) and "cam" in G.player and G.player.cam:
			var c: Camera3D = G.player.cam
			var to := global_position+up*0.3-c.global_position
			on = to.length() < 17.0 and (-c.global_transform.basis.z).angle_to(to) < deg_to_rad(17.0)
		lit = minf(2.0, lit+d) if on else maxf(0.0, lit-d*2.0)

	func _physics_process(d):
		if state == OFF: return
		if state == DEAD:
			fall += d; _pose(d); return
		t += d; st += d; heard_t += d; fear = maxf(0.0, fear-d); hitk = move_toward(hitk, 0.0, d*2.5)
		_look_light(d)
		var pp := _pp(); var inside := _in(pp)
		var dist := Vector2(pp.x-ppos.x, pp.z-ppos.z).length()
		_voice(d, dist)
		match state:
			FAR:
				# чути, але не видно: снує в дальніх кімнатах
				if visible: visible = false; collision_layer = 0
				if _go(goal if goal != Vector3.ZERO else _far_pt(), 1.6, d) < 0.6: goal = pts[randi()%pts.size()] if pts.size() > 0 else _far_pt()
				if goal.distance_to(pp) < 6.0: goal = _far_pt()
				vis = ppos; global_position = ppos+Vector3(0, 0.5, 0)
				var lim := 6.0 if not shown else 3.0
				if not shown and (st > 5.6 or (st > 3.4 and pp.x < -30.3) or (st > 2.0 and pp.x < -31.6)) and pp.x > -35.2 and (st > 8.0 or _facing(SHOW1)) and absf(pp.z+50.0) < 2.6 and not _ray(_eye(), SHOW1+Vector3(0, 2.2, 0)):
					# перший показ — завжди в коридорі: висить на стелі проти світла з пролому
					_appear(SHOW1, 1); fwd = Vector3.RIGHT; _go_st(SHOW)
					if G.sfx: G.sfx.play("luna_click1", global_position, 7.0, 0.85)
				elif st > lim and (inside or t > 10.5):
					chk = 0.3
					if Engine.get_physics_frames()%12 == 0:
						var p := _show_pt()
						if p != Vector3.INF:
							_appear(p, 1 if not shown else [0, 1, 2][randi()%3])
							var f := pp-ppos; f.y = 0.0; fwd = f.normalized(); _go_st(SHOW)
							if G.sfx: G.sfx.play("luna_click%d" % randi_range(1, 3), global_position, 5.0, 0.9)
						elif st > lim+5.0: _appear(_far_pt(), 0); _go_st(STALK)
			SHOW:
				# завмерла в кінці коридору; дивиться
				spd = lerpf(spd, 0.0, d*6.0)
				var f := pp-ppos; f.y = 0.0
				if f.length() > 0.2: fwd = fwd.lerp(f.normalized(), d*3.0).normalized()
				if st > 0.9: _go(pp, 0.45, d)
				if surf == 1 and lit > 1.0:
					# промінь застав на стелі — зривається додолу
					surf = 0; rays = 0.0
					if G.sfx: G.sfx.play("land", ppos, 3.0, 0.8)
				if (lit > 1.75 and st > 1.6) or st > 5.0 or (dist < 3.2 and los):
					shown = true
					if dist < 3.2: _start_lunge()
					else:
						if G.sfx: G.sfx.play("luna_click%d" % randi_range(1, 3), global_position, 6.0, 1.15)
						_go_st(FLEE); goal = _hide_pt()
			FLEE:
				# від прямого світла сахається на півтори секунди
				var l := _go(goal, 5.6, d)
				if st > 0.4 and surf != 0 and randf() < d*2.0: surf = 0
				if l < 0.5 or st > 1.9: fear = 2.2; _go_st(STALK)
			STALK:
				var tgt := heard if heard_t < 3.0 else pp
				var v := 2.1 if dist > 7.0 else 1.5
				if heard_t < 1.0: v += 1.0
				if randf() < d*0.25: surf = [0, 0, 1, 2][randi()%4]
				_go(tgt, v, d)
				if lit > 0.35 and fear <= 0.0 and dist > 3.6 and flinch < 1:
					flinch += 1
					if G.sfx: G.sfx.play("luna_click%d" % randi_range(1, 3), global_position, 5.0, 1.2)
					_go_st(FLEE); goal = _hide_pt()
				elif los and ((dist < 6.5 and st > 0.7) or dist < 2.6): _start_lunge()
				elif st > 14.0 or pp.x > -25.4: goal = _far_pt(); _go_st(RETREAT)   # надвір, на світло, не виходить — туди можна втекти
			LUNGE:
				if st < 1.95: _pull_eye(d)
				if pp.x > -25.0 and not clawed: goal = _far_pt(); _go_st(RETREAT)
				elif st < 0.42:
					spd = 0.0; var f := pp-ppos; f.y = 0.0
					if f.length() > 0.1: fwd = fwd.lerp(f.normalized(), d*10.0).normalized()
				else:
					surf = 0; _go(pp, 7.2 if dist > 1.15 else 0.0, d)
					if dist < 1.45 and not clawed:
						clawed = true
						if G.player and G.player.has_method("hurt"): G.player.hurt(30.0, global_position+Vector3(0, 0.6, 0), "claw")
						if G.sfx: G.sfx.play("claw", global_position, 4.0)
						if G.game and G.game.has_method("shake"): G.game.shake(0.8)
						st = 1.6
					if st > 2.1: _go_st(RETREAT); goal = _far_pt()
			RETREAT:
				flinch = 0
				surf = 0 if st < 0.5 else surf
				var l := _go(goal, 5.2, d)
				if (l < 0.7 and st > 0.6) or st > 4.0:
					if not los: goal = Vector3.ZERO; _go_st(FAR)
					elif st > 5.5: _go_st(STALK)
		if state != FAR:
			_place(d)
		_pose(d)

	const SHOW1 := Vector3(-38.0, 0, -49.8)
	func _hide_pt() -> Vector3:
		var e := _eye(); var best := _far_pt(); var bd := 1e9
		for p in pts:
			var dd: float = p.distance_to(ppos)
			if dd > 1.5 and dd < bd and p.distance_to(e) > 5.0 and _ray(e, p+Vector3(0, 0.6, 0)): bd = dd; best = p
		return best

	# кидок має бути в очі: погляд смикає на крик, якщо вона збоку чи ззаду
	func _pull_eye(d: float):
		var pl = G.player
		if pl == null or not ("cam" in pl) or pl.cam == null or pl.get("dead") == true: return
		var v: Vector3 = global_position+Vector3.UP*0.5-pl.cam.global_position
		var a := angle_difference(pl.rotation.y, atan2(-v.x, -v.z))
		if absf(a) > 0.2: pl.rotation.y += a*(1.0-exp(-d*(9.0 if absf(a) > 0.9 else 4.0)))
		if "pitch" in pl:
			var pt := atan2(v.y, Vector2(v.x, v.z).length())
			if absf(pt-pl.pitch) > 0.3: pl.pitch = lerpf(pl.pitch, pt, 1.0-exp(-d*5.0))

	func _start_lunge():
		_go_st(LUNGE); clawed = false
		if G.sfx: G.sfx.play("luna_scream", global_position, 8.0)
		if G.game and G.game.has_method("shake"): G.game.shake(0.35)

	func _place(d: float):
		rays -= d
		if rays <= 0.0: rays = 0.05; _anchor()
		else:
			if surf == 0: _apos.x = ppos.x; _apos.z = ppos.z
			elif surf == 1: _apos.x = ppos.x; _apos.z = ppos.z
		vis = vis.lerp(_apos, 1.0-exp(-d*13.0)) if vis.distance_to(_apos) < 6.0 else _apos
		# саме обертання, а не lerp: зі стелі на підлогу вектори протилежні, і lerp ніколи не перевернув би її
		var ua := up.angle_to(_aup)
		if ua > 0.01:
			var ax := up.cross(_aup)
			ax = ax.normalized() if ax.length() > 0.05 else (fwd-up*fwd.dot(up)).normalized()
			if ax.length() > 0.5: up = up.rotated(ax, minf(ua, ua*(1.0-exp(-d*9.0))+d*1.5)).normalized()
			else: up = _aup
		var f := fwd-up*fwd.dot(up)
		if f.length() < 0.05: f = Vector3.UP-up*Vector3.UP.dot(up)
		if f.length() < 0.05: f = Vector3.RIGHT
		f = f.normalized()
		var want := 0.0
		if state == LUNGE and st > 0.42:
			# стрибок у груди: здіймається, руками до обличчя, і мить висить перед очима
			want = clampf(1.35-Vector2(_pp().x-ppos.x, _pp().z-ppos.z).length()/3.4, 0.0, 1.0) if not clawed else (1.0 if st < 1.9 else 0.0)
		elif state == LUNGE: want = -0.12
		hop = lerpf(hop, want, 1.0-exp(-d*(16.0 if want > hop else 8.0)))
		global_transform = Transform3D(Basis.looking_at(f, up)*Basis(Vector3.RIGHT, maxf(hop, 0.0)*0.75), vis+up*hop*0.85)

	func _pose(d: float):
		if not ap or not visible: return
		if state == DEAD:
			for e in eyes: e.visible = false
			if has_meta("trapped"): return
			# корчиться й осідає догори черевом
			var k := clampf(fall/0.7, 0.0, 1.0)
			ap.advance(d*lerpf(6.0, 0.0, clampf(fall/1.3, 0.0, 1.0)))
			model.rotation = Vector3(0, PI, smoothstep(0.0, 1.0, k)*2.7); model.position.y = sin(k*PI)*0.25+k*0.16
			if surf != 0 or global_position.y > 0.4: surf = 0; _anchor(); global_position = global_position.lerp(_apos, minf(1.0, d*9.0))
			return
		model.rotation = Vector3(0, PI, 0); model.position.y = 0.0
		var r := clampf(spd/0.75, 0.0, 5.2)
		if state == SHOW: r = 0.12+0.9*float(randf() < 0.06)+clampf(spd, 0.0, 1.0)
		if state == LUNGE and st < 0.42: r = 0.3
		sk.reset_bone_poses(); ap.advance(d*r)
		if head >= 0 and sk:
			# голова сіпається, прислухається
			var gp := sk.get_bone_global_pose(head)
			var tw := sin(t*2.3)*0.25+(sin(floorf(t*3.0)*12.9)*0.45 if state == SHOW else 0.0)
			gp.basis = Basis(Vector3.UP, tw)*Basis(Vector3.RIGHT, -0.25-hitk*0.5)*gp.basis
			sk.set_bone_global_pose(head, gp)
			var hb := sk.find_bone("mixamorig_Head_05")
			var hx := sk.global_transform*sk.get_bone_global_pose(hb); var ht := sk.global_transform*sk.get_bone_global_pose(hb+1)
			var hu := (ht.origin-hx.origin).normalized(); var hf := hx.basis.z.normalized(); var hs := hx.basis.x.normalized()
			for i in 2:
				eyes[i].visible = lit > 0.04 and fmod(t, 3.7) > 0.12
				eyes[i].global_position = hx.origin+hu*0.075+hf*0.105+hs*(0.032 if i == 0 else -0.032)
		if hitk > 0.0: model.position.x = randf_range(-1, 1)*0.03*hitk

	func _voice(d: float, dist: float):
		if crawl and is_instance_valid(crawl) and "volume_db" in crawl:
			crawl.volume_db = lerpf(crawl.volume_db, lerpf(-34.0, 2.0, clampf(spd/2.0, 0.0, 1.0)), 1.0-exp(-d*8.0))
			crawl.pitch_scale = clampf(0.75+spd*0.09, 0.7, 1.4)
		snd -= d
		if snd <= 0.0:
			snd = randf_range(1.6, 3.8)
			if G.sfx and state != LUNGE:
				if randf() < 0.6: G.sfx.play("luna_click%d" % randi_range(1, 3), global_position, 2.0, randf_range(0.85, 1.1))
				else: G.sfx.play("luna_whisper%d" % randi_range(1, 3), global_position, 2.0, randf_range(0.9, 1.05))
		say_t -= d
		if say_t <= 0.0 and state in [FAR, STALK] and dist > 3.0:
			say_t = randf_range(7.0, 11.0)
			if G.story and G.story.has_method("say") and not (G.story.has_method("busy") and G.story.busy()):
				said = said%5+1; G.story.say("luna_%d" % said, self)
			else: say_t = 2.0
