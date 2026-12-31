extends Node3D
# Тіло людини: уся анімація процедурна (IK по кістках). Перед вузла = -Z. Початок = ступні.
signal hurt_by(dmg: float, part: String, dir: Vector3)
signal died(part: String)
const BN := ["Hips","Spine","Spine1","Spine2","Neck","Head","LeftShoulder","LeftArm","LeftForeArm","LeftHand","RightShoulder","RightArm","RightForeArm","RightHand","LeftUpLeg","LeftLeg","LeftFoot","LeftToeBase","RightUpLeg","RightLeg","RightFoot","RightToeBase"]
enum {HIPS,SP0,SP1,SP2,NECK,HEAD,LSH,LARM,LFOR,LHAND,RSH,RARM,RFOR,RHAND,LUP,LLEG,LFOOT,LTOE,RUP,RLEG,RFOOT,RTOE}
const PAR := [-1,0,1,2,3,4,3,6,7,8,3,10,11,12,0,14,15,16,0,18,19,20]
const GUNS := {
	"ak": {"m":"res://assets/lite/gun_ak.res","muz":Vector3(0,0.11,0.66),"fore":Vector3(0,0.065,0.40),"fmin":0.24,"butt":-0.235},
	"bolt": {"m":"res://assets/lite/gun_bolt.res","muz":Vector3(0,0.06,0.9),"fore":Vector3(0,-0.005,0.36),"fmin":0.2,"butt":-0.33},
	"shotgun": {"m":"res://assets/lite/gun_shotgun.res","muz":Vector3(0,0.075,0.9),"fore":Vector3(0,0.015,0.44),"fmin":0.34,"butt":-0.31},
}
# пози: hy висота таза, hz зсув, py тангаж таза, pw поворот таза, sp нахил грудей, sw поворот грудей, hp нахил голови,
# lf/rf місце ступень (x вбік, z уперед), heel — підняті п'яти, gp руків'я від правого плеча, ga напрям зброї (yaw,pitch,roll) у градусах, aim — вага прицілювання
# lh/rh — кисті від плечей (x назовні), lf_/rf_ напрями пальців, gl/gr — чи тримає зброю
const BASE := {"hy":-0.006,"hz":0.0,"py":2.0,"pw":0.0,"sp":4.0,"sw":0.0,"hp":2.0,
	"lf":Vector3(0.115,0,0.05),"rf":Vector3(0.115,0,-0.04),"lheel":0.0,"rheel":0.0,"splay":12.0,
	"gp":Vector3(0.03,-0.29,0.17),"ga":Vector3(58,-24,-12),"aim":0.0,"shr":0.0,
	"lh":Vector3(0.06,-0.502,0.04),"rh":Vector3(0.06,-0.502,0.035),"lfd":Vector3(-0.08,-1,0.18),"rfd":Vector3(-0.08,-1,0.18),
	"ltd":Vector3(-0.25,0.1,1),"rtd":Vector3(-0.25,0.1,1),"lpo":Vector3(0.2,0,-1),"rpo":Vector3(0.2,0,-1),
	"gl":1.0,"gr":1.0,"curl":0.35,"sway":1.0,"swing":1.0}
const POSES := {
	"idle": {},
	"walk": {"sp":6.0},
	"run": {"hy":-0.05,"py":8.0,"sp":15.0,"hp":-8.0,"gp":Vector3(0.05,-0.27,0.19),"ga":Vector3(52,22,-18),"swing":1.6},
	"crouch": {"hy":-0.42,"hz":-0.06,"py":10.0,"pw":-14.0,"sp":24.0,"hp":-14.0,"lf":Vector3(0.13,0,0.24),"rf":Vector3(0.15,0,-0.33),"rheel":38.0,
		"gp":Vector3(0.04,-0.26,0.2),"ga":Vector3(48,-12,-12),"lh":Vector3(0.0,-0.35,0.3),"rh":Vector3(0.0,-0.35,0.3)},
	"aim": {"hy":-0.035,"hz":0.03,"py":5.0,"pw":-24.0,"sp":13.0,"hp":5.0,"lf":Vector3(0.12,0,0.2),"rf":Vector3(0.15,0,-0.2),"rheel":6.0,"splay":18.0,"aim":1.0,"ga":Vector3.ZERO,"sway":0.5},
	"crouch_aim": {"hy":-0.42,"hz":-0.05,"py":6.0,"pw":-24.0,"sp":13.0,"hp":2.0,"lf":Vector3(0.13,0,0.26),"rf":Vector3(0.17,0,-0.33),"rheel":38.0,"aim":1.0,"ga":Vector3.ZERO,"sway":0.5},
	"talk": {"gl":0.0,"sp":2.0,"pw":-6.0,"lh":Vector3(0.05,-0.3,0.24),"lfd":Vector3(-0.35,0.25,1),"ltd":Vector3(0.3,1,0),"lpo":Vector3(0.5,-0.6,-0.6),"gp":Vector3(0.03,-0.36,0.13),"ga":Vector3(34,-52,-8),"curl":0.2},
	"sit": {"hy":-0.53,"hz":-0.1,"py":-6.0,"sp":20.0,"hp":-4.0,"lf":Vector3(0.17,0,0.36),"rf":Vector3(0.16,0,0.27),"splay":16.0,"gl":0.0,"gr":0.0,
		"lh":Vector3(-0.04,-0.33,0.36),"rh":Vector3(-0.05,-0.35,0.34),"lfd":Vector3(-0.55,-0.35,0.8),"rfd":Vector3(-0.55,-0.4,0.8),"ltd":Vector3(-0.6,0.6,0.1),"rtd":Vector3(-0.6,0.6,0.1),"lpo":Vector3(0.9,-0.5,-0.3),"rpo":Vector3(0.9,-0.5,-0.3)},
	"sit_warm": {"hy":-0.53,"hz":-0.1,"py":-4.0,"sp":25.0,"hp":-2.0,"lf":Vector3(0.15,0,0.33),"rf":Vector3(0.18,0,0.38),"splay":14.0,"gl":0.0,"gr":0.0,
		"lh":Vector3(-0.05,-0.15,0.44),"rh":Vector3(-0.03,-0.19,0.43),"lfd":Vector3(-0.12,0.3,1),"rfd":Vector3(-0.12,0.25,1),"ltd":Vector3(-1,0.1,0),"rtd":Vector3(-1,0.1,0),"lpo":Vector3(0.8,-1,-0.3),"rpo":Vector3(0.8,-1,-0.3),"curl":0.12},
	"sit_lean": {"hy":-0.53,"hz":-0.08,"py":2.0,"sp":33.0,"hp":-10.0,"lf":Vector3(0.2,0,0.3),"rf":Vector3(0.2,0,0.36),"splay":20.0,"gl":0.0,"gr":0.0,
		"lh":Vector3(-0.12,-0.27,0.37),"rh":Vector3(-0.13,-0.29,0.35),"lfd":Vector3(-0.8,-0.2,0.7),"rfd":Vector3(-0.8,-0.3,0.7),"ltd":Vector3(-0.3,1,0.2),"rtd":Vector3(-0.3,1,0.2),"lpo":Vector3(1,-0.6,-0.3),"rpo":Vector3(1,-0.6,-0.3),"curl":0.45},
	"sit_scared": {"hy":-0.51,"hz":-0.06,"py":-12.0,"sp":4.0,"hp":2.0,"lf":Vector3(0.14,0,0.26),"rf":Vector3(0.16,0,0.32),"lheel":14.0,"rheel":8.0,"gl":0.0,"gr":0.0,
		"lh":Vector3(-0.02,-0.02,0.34),"rh":Vector3(0.0,-0.09,0.36),"lfd":Vector3(-0.1,1,0.3),"rfd":Vector3(-0.1,1,0.3),"ltd":Vector3(-1,0,0.1),"rtd":Vector3(-1,0,0.1),"lpo":Vector3(0.6,-1,0),"rpo":Vector3(0.6,-1,0),"curl":0.18,"sway":2.4},
	"hands_fire": {"hy":-0.02,"sp":13.0,"hp":10.0,"gl":0.0,"gr":0.0,"lh":Vector3(-0.05,-0.25,0.41),"rh":Vector3(-0.05,-0.27,0.41),
		"lfd":Vector3(-0.15,0.12,1),"rfd":Vector3(-0.15,0.12,1),"ltd":Vector3(-1,0.1,0),"rtd":Vector3(-1,0.1,0),"lpo":Vector3(0.8,-1,-0.3),"rpo":Vector3(0.8,-1,-0.3),"curl":0.12},
	"scared": {"hy":-0.2,"hz":-0.1,"py":-4.0,"sp":20.0,"hp":-6.0,"lf":Vector3(0.14,0,0.12),"rf":Vector3(0.17,0,-0.26),"rheel":18.0,"gl":0.0,"gr":0.0,
		"lh":Vector3(-0.02,0.02,0.36),"rh":Vector3(0.0,-0.06,0.38),"lfd":Vector3(-0.1,1,0.25),"rfd":Vector3(-0.1,1,0.25),"ltd":Vector3(-1,0,0.1),"rtd":Vector3(-1,0,0.1),"lpo":Vector3(0.6,-1,0),"rpo":Vector3(0.6,-1,0),"curl":0.18,"sway":2.6},
	"dead": {},
}
var kind := "plain"
var state := "idle"
var alive := true
var hp := 100.0
var on_hit := Callable()          # необов'язково: func(dmg,part,dir)->void
var steps_on := true
var look: Variant = null            # Vector3 або null — куди дивиться голова
var aim_pos: Variant = null         # Vector3 або null — куди цілиться зброя
var turn_speed := 7.0
var suppressed := 0.0
var move_vel := Vector3.ZERO

var model: Node3D
var sk: Skeleton3D
var body: MeshInstance3D
var gun_node: Node3D
var gun_id := "ak"
var gd: Dictionary
var bi := []
var P0 := []; var R0 := []
var P := []; var R := []
var cur := {}; var tgt := {}
var l_arm := [0.26, 0.26]; var l_leg := [0.41, 0.43]
var reff := {}
var ph := 0.0
var spd := 0.0
var lvel := Vector3.ZERO
var _last := Vector3.INF
var _yaw_t: Variant = null
var _talk := 0.0
var _gest := 0.0; var _gp := [0.0, 0.0]
var _t := 0.0
var _flinch := Vector3.ZERO; var _flinch_v := Vector3.ZERO
var _rec := 0.0
var _fall := 0.0
var _fing := []       # [bone, restq, axis_local, side, joint]
var _curl_now := [-1.0, -1.0]
var _hb := []
var _aimq := Quaternion.IDENTITY
var _headq := Quaternion.IDENTITY
var _mask: Node3D
var _turnstep := 0.0
var _stepside := 0
var _seed := randf()*100.0
var _gun_on := true
var rag := []         # частинки рагдола
var ragp := []
var _rc := []
var _rt := 0.0
var _floor := 0.0
var _acc := 0.0
var _fl_mat: StandardMaterial3D
var _flash: MeshInstance3D

func setup(k := "plain"):
	kind = k
	model = Node3D.new(); model.rotation.y = PI; add_child(model)
	sk = load("res://assets/lite/soldier_%s_lite.scn" % k).instantiate()
	model.add_child(sk)
	body = sk.get_node("Body")
	body.extra_cull_margin = 1.0
	_brighten(body.mesh, k)
	if k != "heavy": outfit(_cnt); _cnt += 1
	for i in BN.size():
		var b := sk.find_bone(BN[i]); bi.append(b)
		var g := sk.get_bone_global_rest(b)
		P0.append(g.origin); R0.append(g.basis.get_rotation_quaternion())
		P.append(g.origin); R.append(Quaternion.IDENTITY)
	l_arm = [P0[LARM].distance_to(P0[LFOR]), P0[LFOR].distance_to(P0[LHAND])]
	l_leg = [P0[LUP].distance_to(P0[LLEG]), P0[LLEG].distance_to(P0[LFOOT])]
	for s in [[LARM,LFOR,LHAND,-1],[RARM,RFOR,RHAND,1]]:
		var pr := "Left" if s[3] < 0 else "Right"
		reff[s[0]] = fr(P0[s[1]]-P0[s[0]], Vector3(0,0,-1)).transposed()
		reff[s[1]] = fr(P0[s[2]]-P0[s[1]], Vector3(0,0,-1)).transposed()
		var m1: Vector3 = sk.get_bone_global_rest(sk.find_bone(pr+"HandMiddle1")).origin
		var i1: Vector3 = sk.get_bone_global_rest(sk.find_bone(pr+"HandIndex1")).origin
		var p1: Vector3 = sk.get_bone_global_rest(sk.find_bone(pr+"HandPinky1")).origin
		var f: Vector3 = (m1-P0[s[2]]).normalized(); var t: Vector3 = (i1-p1).normalized()
		reff[s[2]] = fr(f, t).transposed()
		var ax := t*float(s[3])
		for fn in ["Index","Middle","Ring","Pinky","Thumb"]:
			for j in [1,2,3]:
				var b := sk.find_bone(pr+"Hand"+fn+str(j))
				if b < 0: continue
				var gq := sk.get_bone_global_rest(b).basis.get_rotation_quaternion()
				var a2: Vector3 = ax if fn != "Thumb" else (ax*0.5+f.cross(t)*0.5).normalized()
				_fing.append([b, sk.get_bone_rest(b).basis.get_rotation_quaternion(), (gq.inverse()*a2).normalized(), 0 if s[3] < 0 else 1, (0.35 if fn == "Thumb" else 1.0)*(1.0 if j < 3 else 0.8)])
	for s in [[LUP,LLEG],[LLEG,LFOOT],[RUP,RLEG],[RLEG,RFOOT]]:
		reff[s[0]] = fr(P0[s[1]]-P0[s[0]], Vector3(0,0,1)).transposed()
	gun_node = Node3D.new(); model.add_child(gun_node)
	set_gun("ak" if k == "heavy" else ["bolt","shotgun"][randi()%2])
	_flash = MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(0.42,0.42); _flash.mesh = q
	_fl_mat = StandardMaterial3D.new(); _fl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fl_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; _fl_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fl_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; _fl_mat.albedo_color = Color(1,0.75,0.4)
	var gt := GradientTexture2D.new(); gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5,0.5); gt.fill_to = Vector2(1,0.5)
	var gr := Gradient.new(); gr.set_color(0, Color(1,1,0.9,1)); gr.set_color(1, Color(1,0.4,0.1,0)); gr.add_point(0.25, Color(1,0.7,0.3,0.7)); gt.gradient = gr
	gt.width = 64; gt.height = 64
	_fl_mat.albedo_texture = gt; q.material = _fl_mat; _flash.visible = false
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun_node.add_child(_flash)
	_make_hitboxes()
	cur = BASE.duplicate(); tgt = BASE.duplicate()
	pose("idle"); cur = tgt.duplicate()
	_solve(0.016)
	return self

const OUTFIT := [
	[Color(1,1,1),Color(1,1,1),Color(1,1,1)],
	[Color(1.25,1.0,0.72),Color(0.62,0.6,0.52),Color(0.35,0.33,0.3)],
	[Color(0.72,0.8,0.95),Color(0.9,0.72,0.5),Color(0.5,0.42,0.32)],
	[Color(0.62,0.6,0.56),Color(0.7,0.78,0.66),Color(0.75,0.6,0.42)],
	[Color(1.05,1.15,0.8),Color(0.5,0.5,0.55),Color(0.42,0.5,0.4)],
]
static var _cnt := 0
# відтінок одягу: 0..4; без виклику обирається по черзі, щоб люди не були однакові
func outfit(n: int):
	if kind == "heavy": return
	var o: Array = OUTFIT[n % OUTFIT.size()]
	for i in body.mesh.get_surface_count():
		var mt = body.mesh.surface_get_material(i)
		var k: int = {"lambert1":0,"lambert5":1,"lambert4":2}.get(mt.resource_name, -1)
		if k < 0: continue
		var q: BaseMaterial3D = mt.duplicate(); q.albedo_color = o[k]
		body.set_surface_override_material(i, q)

static var _bright := {}
static func _brighten(m: Mesh, k: String):
	# вихідні текстури бійця майже чорні: у тумані вони зникали б
	if _bright.has(m): return
	_bright[m] = true
	for i in m.get_surface_count():
		var mt = m.surface_get_material(i)
		if mt is BaseMaterial3D:
			if k == "heavy":
				var f: float = {"uniform":1.15,"mask":0.9,"pouch":0.8,"lambert1.003":0.75,"face":1.0,"eyes":1.0}.get(mt.resource_name, 1.6)
				mt.albedo_color = Color(f, f*0.98, f*0.84) if f != 1.0 else Color.WHITE
			mt.metallic = minf(mt.metallic, 0.4)
			mt.roughness = clampf(mt.roughness, 0.55, 0.85)

func set_gun(id: String):
	if not GUNS.has(id): return
	gun_id = id; gd = GUNS[id]
	var o = gun_node.get_node_or_null("M")
	if o: gun_node.remove_child(o); o.queue_free()
	var mi := MeshInstance3D.new(); mi.name = "M"; mi.mesh = load(gd.m); gun_node.add_child(mi)

func gun(on := true):
	_gun_on = on; gun_node.visible = on

func mask(on := true):
	if on and _mask == null:
		var ba := BoneAttachment3D.new(); sk.add_child(ba); ba.bone_name = "Head"
		_mask = Node3D.new(); ba.add_child(_mask)
		var m: Node3D = G.model("res://assets/people_creatures_props/gasmask_gp5.glb")
		m.scale = Vector3.ONE*0.125
		_mask.add_child(m)
		_mask.position = Vector3(0, 0.1, 0.03)
	if _mask: _mask.visible = on

func pose(n: String):
	if n == "dead":
		if alive: die(Vector3.ZERO)
		return
	if not POSES.has(n): n = "idle"
	state = n
	tgt = BASE.duplicate(); tgt.merge(POSES[n], true)

func face(p: Vector3, instant := false):
	var d := p-global_position; d.y = 0
	if d.length_squared() < 0.01: return
	_yaw_t = atan2(-d.x, -d.z)
	if instant: global_rotation.y = _yaw_t; _aimq = Quaternion.IDENTITY

func talk(sec := 2.0): _talk = maxf(_talk, sec)

func fire():
	_rec = 1.0
	_flash.position = gd.muz; _flash.rotation.z = randf()*TAU; _flash.scale = Vector3.ONE*randf_range(0.7,1.25)
	_flash.visible = true; _fall = 0.06
	if G.fx and G.fx.has_method("muzzle"): G.fx.muzzle(muzzle_pos(), muzzle_dir(), 1.5)

func muzzle_pos() -> Vector3: return gun_node.global_transform*(gd.muz as Vector3)
func muzzle_dir() -> Vector3: return gun_node.global_basis.z.normalized()
func head_pos() -> Vector3: return model.global_transform*(P[HEAD]+(R[HEAD] as Quaternion)*Vector3(0,0.09,0.03))
func chest_pos() -> Vector3: return model.global_transform*(P[SP2] as Vector3)
func flinch(dir: Vector3, a := 1.0): _flinch_v += (model.global_basis.inverse()*dir)*a*4.0

func reset():
	alive = true; hp = 100.0; rag.clear(); _rt = 0.0; look = null; aim_pos = null; _yaw_t = null
	_last = Vector3.INF; _flinch = Vector3.ZERO; _flinch_v = Vector3.ZERO; _talk = 0; model.position = Vector3.ZERO
	gun_node.top_level = false; gun_node.visible = _gun_on; _flash.visible = false; suppressed = 0
	for h in _hb: h.collision_layer = 4
	pose("idle"); cur = tgt.duplicate(); _solve(0.016)

# --- влучання ---
func _make_hitboxes():
	for d in [["torso",0.2,0.72],["head",0.135,0.27],["legs",0.17,0.86]]:
		var b := AnimatableBody3D.new(); b.sync_to_physics = false
		b.collision_layer = 4; b.collision_mask = 0; b.set_meta("surf","flesh"); b.set_meta("part", d[0]); b.set_meta("human", self)
		var c := CollisionShape3D.new()
		if d[0] == "head":
			var s := SphereShape3D.new(); s.radius = d[1]; c.shape = s
		else:
			var s := CapsuleShape3D.new(); s.radius = d[1]; s.height = d[2]; c.shape = s
		b.add_child(c); model.add_child(b); _hb.append(b)

func _place_hb():
	var hips: Vector3 = P[HIPS]; var neck: Vector3 = P[NECK]
	_hb[0].transform = Transform3D(_ybas(neck-hips), (hips+neck)*0.5)
	_hb[1].position = (P[HEAD] as Vector3)+(R[HEAD] as Quaternion)*Vector3(0,0.09,0.02)
	var fm: Vector3 = ((P[LFOOT] as Vector3)+(P[RFOOT] as Vector3))*0.5
	_hb[2].transform = Transform3D(_ybas(hips-fm), (hips+fm)*0.5)

func _ybas(y: Vector3) -> Basis:
	y = y.normalized(); var x := y.cross(Vector3(0,0,1))
	if x.length_squared() < 0.001: x = Vector3.RIGHT
	x = x.normalized(); return Basis(x, y, x.cross(y))

func hit(dmg: float, pos: Vector3, dir: Vector3, _part := ""):
	var part := "torso"
	if pos.distance_to(head_pos()) < 0.21: part = "head"
	elif pos.y < model.to_global(P[HIPS]).y-0.05: part = "legs"
	var d := dmg*(3.0 if part == "head" else (0.65 if part == "legs" else 1.0))
	if G.fx and G.fx.has_method("blood"): G.fx.blood(pos, dir)
	if G.sfx: G.sfx.play("imp_flesh", pos, 0.0, randf_range(0.9,1.1))
	if not alive:
		if rag.size():
			_rt = minf(_rt, 1.2)
			for i in [0,1]: ragp[i] -= dir*0.03
		return
	hp -= d
	flinch(dir, 1.0 if part != "head" else 1.6)
	hurt_by.emit(d, part, dir)
	if on_hit.is_valid(): on_hit.call(d, part, dir)
	if hp <= 0.0 and alive: die(dir, part)

func die(dir := Vector3.ZERO, part := "torso"):
	if not alive: return
	alive = false; state = "dead"
	for h in _hb: h.collision_layer = 0   # тіло не перегороджує дорогу гравцеві
	_rag_start(dir, part)
	died.emit(part)

# --- математика ---
static func fr(d: Vector3, p: Vector3) -> Basis:
	var x := d.normalized(); var z := p-x*p.dot(x)
	if z.length_squared() < 0.00001: z = Vector3(0.01,1,0.02)-x*x.y
	z = z.normalized(); return Basis(x, z.cross(x), z)

func _limb(a: int, b: int, c: int, target: Vector3, pole: Vector3, L: Array):
	var o: Vector3 = P[a]; var d := target-o; var dl := d.length()
	var mx: float = L[0]+L[1]-0.004
	var dn := d/maxf(dl, 0.001)
	dl = clampf(dl, absf(L[0]-L[1])+0.03, mx)
	var x: float = (L[0]*L[0]-L[1]*L[1]+dl*dl)/(2.0*dl)
	var h := sqrt(maxf(L[0]*L[0]-x*x, 0.0))
	var pp := pole-dn*pole.dot(dn); pp = pp.normalized() if pp.length_squared() > 0.0001 else Vector3.UP
	var mid := o+dn*x+pp*h
	P[b] = mid; P[c] = o+dn*dl
	R[a] = (fr(mid-o, pp)*reff[a]).get_rotation_quaternion()
	R[b] = (fr(P[c]-mid, pp)*reff[b]).get_rotation_quaternion()

func _hand(hb: int, fb: int, f: Vector3, t: Vector3):
	var q: Quaternion = (fr(f, t)*reff[hb]).get_rotation_quaternion()
	R[hb] = q
	var ax: Vector3 = ((P[hb] as Vector3)-(P[fb] as Vector3)).normalized()
	var rel: Quaternion = q*(R[fb] as Quaternion).inverse()
	if rel.w < 0: rel = -rel
	var v := Vector3(rel.x, rel.y, rel.z).dot(ax)
	var tw := Quaternion(ax.x*v, ax.y*v, ax.z*v, rel.w)
	if tw.length_squared() > 0.0001:
		R[fb] = Quaternion.IDENTITY.slerp(tw.normalized(), 0.55)*(R[fb] as Quaternion)

func _process(d):
	if sk == null or not is_visible_in_tree(): return
	d = minf(d, 0.05)
	_t += d
	if _fall > 0.0:
		_fall -= d
		if _fall <= 0.0: _flash.visible = false
	if not alive:
		if rag.size() and _rt < 4.0: _rag_step(d)
		return
	if _yaw_t != null:
		var dy := wrapf(_yaw_t-global_rotation.y, -PI, PI)
		var st := clampf(dy, -turn_speed*d, turn_speed*d)*(1.0 if absf(dy) > 0.3 else minf(1.0, absf(dy)*3.0+0.15))
		global_rotation.y += st
		if spd < 0.3: _turnstep += absf(st)
	var gp := global_position
	if _last == Vector3.INF: _last = gp
	var v := (gp-_last)/maxf(d, 0.001); _last = gp; v.y = 0
	if v.length() > 9.0: v = Vector3.ZERO
	move_vel = move_vel.lerp(v, 1.0-exp(-14.0*d))
	_solve(d)

func _solve(d: float):
	var a := 1.0-exp(-8.0*d)
	for k in tgt: cur[k] = lerp(cur[k], tgt[k], a)
	var c := cur
	lvel = model.global_basis.inverse()*move_vel if is_inside_tree() else Vector3.ZERO
	spd = lvel.length()
	var mv := clampf(spd/0.8, 0.0, 1.0)
	var runw := clampf((spd-2.2)/1.6, 0.0, 1.0)
	var crw := clampf((-0.1-float(c.hy))/0.3, 0.0, 1.0)
	# фаза кроку від пройденої відстані: ступні не ковзають
	var stride := lerpf(lerpf(0.95, 1.5, clampf((spd-0.6)/1.2, 0, 1)), 2.75, runw)*(1.0-0.3*crw)
	var old := ph
	if spd > 0.08: ph += spd*d/stride
	elif _turnstep > 0.02:
		var q := minf(_turnstep, d*2.2); ph += q*0.55; _turnstep -= q; mv = maxf(mv, 0.35)
	_steps(old)
	var duty := lerpf(0.62, 0.36, runw)
	var mdir := lvel/spd if spd > 0.08 else Vector3(0,0,1)
	var br := sin(_t*1.7+_seed)
	var sw: float = c.sway
	_flinch_v += (-_flinch*90.0-_flinch_v*13.0)*d; _flinch += _flinch_v*d
	_flinch = _flinch.limit_length(0.5)
	_rec = move_toward(_rec, 0.0, d*9.0)
	# таз
	var bob := (cos(ph*TAU*2.0+0.6)*lerpf(0.016, 0.034, runw))*mv
	var hx := sin(ph*TAU)*0.022*mv*(1.0-runw*0.5)+sin(_t*0.45+_seed)*0.012*sw*(1.0-mv)
	var hy: float = c.hy
	if mv > 0.3 and hy < -0.3: hy = lerpf(hy, -0.27, mv)
	P[HIPS] = (P0[HIPS] as Vector3)+Vector3(hx+_flinch.x*0.12, hy+bob-0.02*mv+minf(0.0,_flinch.y)*0.05, float(c.hz)*(1.0-mv*0.7)+_flinch.z*0.12)
	var pyaw := deg_to_rad(c.pw)*(1.0-0.6*runw)+sin(ph*TAU)*0.11*mv
	var aim: float = c.aim
	# напрям прицілу в системі тіла
	var aq := Quaternion.IDENTITY
	if aim_pos != null and is_inside_tree():
		var o: Vector3 = model.global_transform*((P[RARM] as Vector3)+Vector3(0.05,0.1,0.15))
		var w: Vector3 = model.global_basis.inverse()*((aim_pos as Vector3)-o)
		var yw := clampf(atan2(w.x, w.z), -1.1, 1.1); var pt := clampf(-atan2(w.y, Vector2(w.x,w.z).length()), -0.9, 0.9)
		aq = Quaternion(Vector3.UP, yw)*Quaternion(Vector3.RIGHT, pt)
	_aimq = _aimq.slerp(aq, 1.0-exp(-14.0*d))
	var ae := (Quaternion.IDENTITY.slerp(_aimq, aim)*Vector3(0,0,1))
	var ayaw := atan2(ae.x, ae.z); var apit := -asin(clampf(ae.y, -1, 1))
	R[HIPS] = Quaternion(Vector3.UP, pyaw+ayaw*0.35)*Quaternion(Vector3.RIGHT, deg_to_rad(c.py)*(1.0-0.4*mv)+0.03*runw)*Quaternion(Vector3.BACK, sin(ph*TAU)*0.04*mv)
	var cyaw := deg_to_rad(c.sw)-pyaw*0.7*(1.0-aim*0.4)-sin(ph*TAU)*0.05*mv+ayaw*0.9+sin(_t*0.37+_seed)*0.03*sw
	var cp := deg_to_rad(c.sp)+br*0.012*sw+apit*0.55-_rec*0.03*aim-_flinch.z*0.9+suppressed*0.12
	R[SP2] = Quaternion(Vector3.UP, cyaw)*Quaternion(Vector3.RIGHT, cp)*Quaternion(Vector3.BACK, _flinch.x*0.9+deg_to_rad(3.0)*aim)
	R[SP0] = (R[HIPS] as Quaternion).slerp(R[SP2], 0.33); R[SP1] = (R[HIPS] as Quaternion).slerp(R[SP2], 0.67)
	for i in [SP0,SP1,SP2,NECK]: P[i] = P[PAR[i]]+(R[PAR[i]] as Quaternion)*((P0[i] as Vector3)-(P0[PAR[i]] as Vector3))
	# голова
	var hq := Quaternion(Vector3.UP, ayaw*0.5+cyaw*0.4+sin(_t*0.31+_seed*2.0)*0.12*sw*(1.0-aim))*Quaternion(Vector3.RIGHT, deg_to_rad(c.hp)+apit*0.5+sin(_t*0.53+_seed)*0.03)
	if look != null and is_inside_tree():
		var w2: Vector3 = model.global_basis.inverse()*((look as Vector3)-(model.global_transform*((P[NECK] as Vector3)+Vector3(0,0.12,0))))
		var y2 := atan2(w2.x, w2.z)
		if absf(y2) < 2.0: hq = Quaternion(Vector3.UP, clampf(y2, -1.15, 1.15))*Quaternion(Vector3.RIGHT, clampf(-atan2(w2.y, Vector2(w2.x,w2.z).length()), -0.5, 0.6))
	if aim > 0.5: hq = _aimq*Quaternion(Vector3.RIGHT, 0.13)*Quaternion(Vector3.BACK, -0.16)
	if _talk > 0.0:
		_talk -= d
		hq = hq*Quaternion(Vector3.RIGHT, sin(_t*5.1)*0.045+sin(_t*8.3)*0.03)*Quaternion(Vector3.UP, sin(_t*2.3+_seed)*0.08)
	hq = hq*Quaternion(Vector3.RIGHT, -_flinch.z*0.8)
	_headq = _headq.slerp(hq, 1.0-exp(-9.0*d))
	R[HEAD] = _headq
	R[NECK] = (R[SP2] as Quaternion).slerp(_headq, 0.5)
	P[HEAD] = P[NECK]+(R[NECK] as Quaternion)*((P0[HEAD] as Vector3)-(P0[NECK] as Vector3))
	# ключиці
	for s in [[LSH,LARM],[RSH,RARM]]:
		var q: Quaternion = R[SP2]
		if s[0] == RSH: q = q*Quaternion(Vector3.UP, aim*0.16)*Quaternion(Vector3.BACK, -aim*0.1)
		else: q = q*Quaternion(Vector3.UP, -aim*0.22)
		R[s[0]] = q
		P[s[0]] = P[SP2]+(R[SP2] as Quaternion)*((P0[s[0]] as Vector3)-(P0[SP2] as Vector3))
		P[s[1]] = P[s[0]]+q*((P0[s[1]] as Vector3)-(P0[s[0]] as Vector3))
	# ноги
	for s in 2:
		var sg := 1.0 if s == 0 else -1.0
		var up := LUP if s == 0 else RUP
		P[up] = P[HIPS]+(R[HIPS] as Quaternion)*((P0[up] as Vector3)-(P0[HIPS] as Vector3))
		var st: Vector3 = c.lf if s == 0 else c.rf
		var heel: float = c.lheel if s == 0 else c.rheel
		var base := Vector3(st.x*sg, 0, st.z)
		var fpos := base; var pit := deg_to_rad(heel)
		if mv > 0.01:
			var u := fposmod(ph+(0.0 if s == 0 else 0.5), 1.0)
			var half := duty*stride*0.5*clampf(spd/0.25, 0.0, 1.0)
			var off := 0.0; var lift := 0.0; var fp := 0.0
			if u < duty:
				var k := u/duty; off = lerpf(half, -half, k)
				fp = lerpf(-0.22, 0.0, smoothstep(0.0, 0.18, k))+smoothstep(0.62, 1.0, k)*0.6
			else:
				var k := (u-duty)/(1.0-duty); off = lerpf(-half, half, k*k*(3.0-2.0*k))
				lift = sin(k*PI)*lerpf(0.09, 0.24, runw)+sin(minf(k*1.6,1.0)*PI)*0.08*runw
				fp = lerpf(0.6, -0.22, smoothstep(0.05, 0.85, k))+runw*0.5*sin(k*PI)
			var w3 := Vector3(0.085*sg, 0, -0.01)+mdir*off
			w3.y = lift
			fpos = base.lerp(w3, mv); pit = lerpf(pit, fp*(1.0 if mdir.z > -0.3 else -0.5), mv)
		var fyaw := deg_to_rad(c.splay)*sg*(1.0-mv*0.6)+pyaw*0.5
		var fq := Quaternion(Vector3.UP, fyaw)*Quaternion(Vector3.RIGHT, pit)
		# підйом п'яти: обертання довкола носка
		var ank: Vector3 = P0[LFOOT if s == 0 else RFOOT]
		var toe := Vector3(0, 0, 0.13)
		var rel := Vector3(0, ank.y, 0)
		var piv := toe if pit > 0.0 else Vector3(0,0,-0.05)
		var tq := Quaternion(Vector3.UP, fyaw)
		var tgp := fpos+tq*piv+fq*(rel-piv)
		_limb(up, up+1, up+2, tgp, tq*Vector3(0.12*sg, 0.05, 1.0), l_leg)
		R[up+2] = fq
		R[up+3] = tq*Quaternion(Vector3.RIGHT, minf(pit, 0.0)+maxf(pit-0.75, 0.0)) if pit > 0.0 else fq
		P[up+3] = P[up+2]+fq*((P0[up+3] as Vector3)-(P0[up+2] as Vector3))
	_arms(d, mv, runw, aim, br, sw)
	_apply()

func _arms(d: float, mv: float, runw: float, aim: float, br: float, _sw: float):
	var c := cur
	var chest: Quaternion = R[SP2]
	var grip := chest.slerp(_aimq, aim)
	# зброя
	var ga: Vector3 = c.ga
	var butt: float = -float(gd.butt)
	var gpos: Vector3 = (c.gp as Vector3).lerp(Vector3(0.075, 0.0, butt-(0.0 if butt < 0.28 else 0.085)+0.02-_rec*0.035), aim)
	gpos += Vector3(sin(ph*TAU)*0.018, absf(cos(ph*TAU))*0.02, 0)*mv*(1.0-aim*0.7)+Vector3(0, br*0.004, 0)
	var gq := grip*Quaternion(Vector3.UP, deg_to_rad(ga.x)+sin(ph*TAU)*0.05*mv*(1.0-aim))*Quaternion(Vector3.RIGHT, -deg_to_rad(ga.y)-_rec*0.045*aim)*Quaternion(Vector3.BACK, deg_to_rad(ga.z))
	var gorg: Vector3 = (P[RARM] as Vector3)+grip*gpos
	if _gun_on: gun_node.transform = Transform3D(Basis(gq), gorg)
	var gl: float = c.gl if _gun_on else 0.0
	var gr: float = c.gr if _gun_on else 0.0
	# жести під час розмови
	var gestw := 0.0
	if _talk > 0.0: gestw = 1.0
	_gest = lerpf(_gest, gestw, 1.0-exp(-5.0*d))
	for s in 2:
		var sg := 1.0 if s == 0 else -1.0
		var arm := LARM if s == 0 else RARM
		var h: Vector3 = c.lh if s == 0 else c.rh
		var fd: Vector3 = c.lfd if s == 0 else c.rfd
		var td: Vector3 = c.ltd if s == 0 else c.rtd
		var po: Vector3 = c.lpo if s == 0 else c.rpo
		var swg := sin(ph*TAU+(PI if s == 0 else 0.0))*mv*float(c.swing)
		if _gest > 0.02 and ((s == 0) or not _gun_on):
			var k := _gest*(1.0 if s == 0 else 0.7)
			var tt := _t*1.9+float(s)*1.7+_seed
			h = h.lerp(Vector3(0.05+sin(tt*1.3)*0.05, -0.27+sin(tt)*0.07, 0.27+sin(tt*0.7+1.0)*0.05), k*0.85)
			fd = fd.lerp(Vector3(-0.35+sin(tt*0.9)*0.25, 0.3+sin(tt*1.6)*0.3, 1), k*0.85); td = td.lerp(Vector3(0.45,1,0.1), k*0.85); po = po.lerp(Vector3(0.5,-0.8,-0.5), k*0.85)
		var hand := Vector3(h.x*sg, h.y, h.z)
		hand += Vector3(-sg*0.02*absf(swg), 0.035*absf(swg)+0.16*runw*mv, swg*lerpf(0.13, 0.2, runw)+0.1*runw*mv)
		if state.ends_with("scared"): hand += Vector3(sin(_t*17.0+s), sin(_t*21.0), 0)*0.004
		if state == "hands_fire": hand += Vector3(sin(_t*1.4)*0.02, sin(_t*1.1+s)*0.012, 0)
		fd = fd.lerp(Vector3(fd.x, -0.3, 1.0), runw*mv*0.8)
		var tp: Vector3 = (P[arm] as Vector3)+chest*hand
		var f := chest*Vector3(fd.x*sg, fd.y, fd.z); var t := chest*Vector3(td.x*sg, td.y, td.z)
		var pole := chest*Vector3(po.x*sg, po.y, po.z)
		var g := gl if s == 0 else gr
		if g > 0.01:
			var gt: Vector3; var gf: Vector3; var gth: Vector3
			if s == 1:
				gf = gq*Vector3(0.12,-0.42,1).normalized(); gth = gq*Vector3(0.1,1,0.4)
				gt = gorg+gq*Vector3(-0.022,0.0,-0.01)-gf*0.075
				pole = pole.lerp(chest*Vector3(-0.75,-1,-0.25), g)
			else:
				gf = gq*Vector3(-0.5,0.4,0.75).normalized(); gth = gq*Vector3(0.75,0.3,0.6)
				var fo: Vector3 = gd.fore; var z := fo.z
				for i in 6:
					gt = gorg+gq*Vector3(0.012, fo.y-0.016, z)-gf*0.07
					if gt.distance_to(P[arm]) < l_arm[0]+l_arm[1]-0.015 or z <= gd.fmin: break
					z -= 0.04
				pole = pole.lerp(chest*Vector3(0.45,-1,-0.15), g)
			tp = tp.lerp(gt, g); f = f.lerp(gf, g); t = t.lerp(gth, g)
		_limb(arm, arm+1, arm+2, tp, pole, l_arm)
		_hand(arm+2, arm+1, f, t)
		_curl(s, lerpf(c.curl, 1.0 if s == 1 else 0.72, g))

func _curl(s: int, k: float):
	if absf(k-_curl_now[s]) < 0.02: return
	_curl_now[s] = k
	for f in _fing:
		if f[3] == s: sk.set_bone_pose_rotation(f[0], (f[1] as Quaternion)*Quaternion(f[2], k*1.25*f[4]))

func _apply():
	var gq := []; gq.resize(BN.size())
	for i in BN.size():
		var q: Quaternion = (R[i] as Quaternion)*(R0[i] as Quaternion)
		gq[i] = q
		var p: int = PAR[i]
		sk.set_bone_pose_rotation(bi[i], (q if p < 0 else (gq[p] as Quaternion).inverse()*q).normalized())
	sk.set_bone_pose_position(bi[HIPS], P[HIPS])
	_place_hb()

func _steps(old: float):
	if not steps_on or spd < 0.5: return
	var a := int(floor(old*2.0)); var b := int(floor(ph*2.0))
	if a == b or not G.sfx: return
	var sf := "mud"
	var q := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*0.4, global_position-Vector3.UP*0.6, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r and r.collider.has_meta("surf"): sf = str(r.collider.get_meta("surf"))
	var n: String = {"concrete":"step_concrete","brick":"step_concrete","tile":"step_concrete","metal":"step_metal","wood":"step_wood","grass":"step_grass","water":"step_water"}.get(sf, "step_mud")
	var cnt: int = {"step_metal":2,"step_wood":2,"step_water":2}.get(n, 4)
	G.sfx.play(n+str(randi()%cnt+1), global_position, -9.0 if spd < 2.5 else -4.0, randf_range(0.9,1.08))

# --- рагдол на частинках (Верле) ---
const RB := [HIPS,NECK,HEAD,LARM,RARM,LFOR,RFOR,LHAND,RHAND,LUP,RUP,LLEG,RLEG,LFOOT,RFOOT]
const RL := [[0,1],[0,3],[0,4],[1,3],[1,4],[3,4],[9,10],[0,9],[0,10],[1,9],[1,10],[3,9],[4,10],[3,10],[4,9],[1,2],[3,5],[5,7],[4,6],[6,8],[9,11],[11,13],[10,12],[12,14]]
const RM := [[2,3,0.2,0.4],[2,4,0.2,0.4],[2,0,0.54,0.4],[13,9,0.66,0.12],[14,10,0.7,0.12],[7,3,0.3,0.3],[8,4,0.3,0.3],[11,12,0.17,0.4],[13,14,0.17,0.4],[7,0,0.24,0.3],[8,0,0.24,0.3],[5,0,0.3,0.3],[6,0,0.3,0.3],[11,1,0.80,0.16],[12,1,0.74,0.16],[13,1,1.12,0.1],[14,1,1.08,0.1],[13,2,1.2,0.05],[14,2,1.2,0.05]]
const RR := [0.12,0.09,0.11,0.09,0.09,0.05,0.05,0.045,0.045,0.1,0.1,0.065,0.065,0.06,0.06]

func _rag_start(dir: Vector3, part: String):
	rag.clear(); ragp.clear(); _rc.clear(); _rt = 0.0; _acc = 0.0
	var gt := model.global_transform
	var v := move_vel*0.9
	var fw := -global_basis.z
	if dir.length() < 0.1: dir = -fw*0.6
	dir.y *= 0.3
	var side_k := randf_range(-0.6, 1.0)
	for i in RB.size():
		var p: Vector3 = P[RB[i]]
		if i == 2: p += (R[HEAD] as Quaternion)*Vector3(0,0.1,0.02)
		p = gt*p
		var vi := v+dir*(1.9 if i in [1,2,3,4] else (0.7 if i in [0,9,10] else -0.15))+fw*side_k*(0.5 if i in [1,2,3,4] else 0.0)
		if i == 2 and part == "head": vi += dir*2.2
		if part == "legs" and i >= 9: vi += dir*1.6
		vi += Vector3(randf_range(-0.35,0.35), 0, randf_range(-0.35,0.35))
		if i in [11,12]: vi += fw*randf_range(0.6,1.8)
		rag.append(p); ragp.append(p-vi/60.0)
	for l in RL: _rc.append((rag[l[0]] as Vector3).distance_to(rag[l[1]]))
	_floor = G.h(gt.origin.x, gt.origin.z)
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(gt.origin+Vector3.UP*0.7, gt.origin-Vector3.UP*2.0, 1))
	if r: _floor = r.position.y
	# зброя випадає
	if _gun_on and gun_node.visible:
		var gx := gun_node.global_transform; gun_node.top_level = true; gun_node.global_transform = gx
		var gy := _floor+0.045
		var fwd := gx.basis.z; fwd.y = 0; fwd = fwd.normalized() if fwd.length() > 0.1 else fw
		var side := gx.origin+dir*0.25+fwd*0.1+gx.basis.x*0.15
		var fin := Transform3D(Basis(Vector3.UP.cross(fwd).normalized(), Vector3.UP, fwd)*Basis(Vector3.BACK, PI*0.5*0.97), Vector3(side.x, gy, side.z))
		var tw := create_tween(); tw.tween_property(gun_node, "global_transform", fin, clampf(sqrt(maxf(gx.origin.y-gy, 0.05)*2.0/9.8), 0.15, 0.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): if G.sfx: G.sfx.play("imp_metal", fin.origin, -10.0, 0.7))
	get_tree().create_timer(0.55).timeout.connect(func(): if G.sfx and is_inside_tree(): G.sfx.play("land", global_position, -3.0, 0.8))

func _rag_step(d: float):
	_acc += d
	var ss := get_world_3d().direct_space_state
	var moved := 0.0
	while _acc >= 1.0/60.0:
		_acc -= 1.0/60.0; _rt += 1.0/60.0
		for i in rag.size():
			var p: Vector3 = rag[i]; var v: Vector3 = (p-ragp[i])*0.985
			v = v.limit_length(0.16)
			var n := p+v+Vector3(0,-9.8/3600.0,0)
			if i in [0,2,7,8,13,14] and v.length() > 0.012:
				var r := ss.intersect_ray(PhysicsRayQueryParameters3D.create(p, n+v.normalized()*RR[i], 1))
				if r and r.normal.y < 0.6: n = r.position+r.normal*(RR[i]+0.005)
			ragp[i] = p; rag[i] = n
			moved = maxf(moved, v.length())
		var up: Vector3 = (rag[1]-rag[0]).normalized()
		var fwd: Vector3 = (rag[9]-rag[10]).cross(up).normalized()
		for it in 7:
			for j in RL.size():
				var a: int = RL[j][0]; var b: int = RL[j][1]
				var e: Vector3 = rag[b]-rag[a]; var l := e.length()
				var q: Vector3 = e*(0.5*(l-_rc[j])/maxf(l, 0.001))
				rag[a] += q; rag[b] -= q
			for m in RM:
				var e: Vector3 = rag[m[1]]-rag[m[0]]; var l := e.length()
				if l < m[2]:
					var q: Vector3 = e*(m[3]*(l-m[2])/maxf(l, 0.01)); rag[m[0]] += q; rag[m[1]] -= q
			for i in rag.size():
				var gy: float = _floor+RR[i]
				if rag[i].y < gy:
					rag[i].y = gy
					var pv: Vector3 = ragp[i]
					rag[i].x = lerpf(rag[i].x, pv.x, 0.18); rag[i].z = lerpf(rag[i].z, pv.z, 0.18)
		# коліна не гнуться назад, лікті — вперед
		for k in [[9,11,13,1.0],[10,12,14,1.0],[3,5,7,-1.0],[4,6,8,-1.0]]:
			var mid: Vector3 = (rag[k[0]]+rag[k[2]])*0.5; var dv: Vector3 = rag[k[1]]-mid
			var s: float = dv.dot(fwd)*k[3]
			if s < 0.02: rag[k[1]] += fwd*k[3]*(0.02-s)*0.3
	if _rt > 1.6 and moved < 0.002: _rt = 9.0
	_rag_pose()

func _rag_pose():
	var inv := model.global_transform.affine_inverse()
	var q := []
	for p in rag: q.append(inv*(p as Vector3))
	var up: Vector3 = (q[1]-q[0]).normalized()
	var ref_h: Basis = fr(P0[NECK]-P0[HIPS], P0[LUP]-P0[RUP]).transposed(); var ref_c: Basis = fr(P0[NECK]-P0[HIPS], P0[LARM]-P0[RARM]).transposed()
	R[HIPS] = (fr(up, q[9]-q[10])*ref_h).get_rotation_quaternion()
	R[SP2] = (fr(up, q[3]-q[4])*ref_c).get_rotation_quaternion()
	R[SP0] = (R[HIPS] as Quaternion).slerp(R[SP2], 0.33); R[SP1] = (R[HIPS] as Quaternion).slerp(R[SP2], 0.67)
	P[HIPS] = q[0]
	for i in [SP0,SP1,SP2,NECK]: P[i] = P[PAR[i]]+(R[PAR[i]] as Quaternion)*((P0[i] as Vector3)-(P0[PAR[i]] as Vector3))
	var hr: Basis = fr(Vector3(0,1,0.05), P0[LARM]-P0[RARM]).transposed()
	R[HEAD] = (fr((q[2] as Vector3)-(P[NECK] as Vector3), q[3]-q[4])*hr).get_rotation_quaternion()
	R[NECK] = (R[SP2] as Quaternion).slerp(R[HEAD], 0.5)
	P[HEAD] = P[NECK]+(R[NECK] as Quaternion)*((P0[HEAD] as Vector3)-(P0[NECK] as Vector3))
	for s in [LSH,RSH]:
		R[s] = R[SP2]
		P[s] = P[SP2]+(R[SP2] as Quaternion)*((P0[s] as Vector3)-(P0[SP2] as Vector3))
		P[s+1] = P[s]+(R[s] as Quaternion)*((P0[s+1] as Vector3)-(P0[s] as Vector3))
	var fwd: Vector3 = (R[HIPS] as Quaternion)*Vector3(0,0,1)
	for k in [[LARM,5,7,-1.0],[RARM,6,8,-1.0],[LUP,11,13,1.0],[RUP,12,14,1.0]]:
		var a: int = k[0]
		if a in [LUP,RUP]: P[a] = P[HIPS]+(R[HIPS] as Quaternion)*((P0[a] as Vector3)-(P0[HIPS] as Vector3))
		var dv: Vector3 = (q[k[1]] as Vector3)-((P[a] as Vector3)+(q[k[2]] as Vector3))*0.5
		var pole: Vector3 = (dv*10.0+fwd*k[3]*0.5)
		_limb(a, a+1, a+2, q[k[2]], pole, l_arm if k[3] < 0 else l_leg)
		R[a+2] = R[a+1]
		if k[3] > 0:
			R[a+2] = (R[a+1] as Quaternion)*Quaternion(Vector3.RIGHT, 0.45)
			R[a+3] = R[a+2]
	_curl(0, 0.4); _curl(1, 0.45)
	_apply()
