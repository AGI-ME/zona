extends Node3D
# Зброя й руки від першої особи. Увесь вигляд зменшено до SC біля ока — тому не протинає стін.
const SC := 0.3
const ORDER := ["shotgun", "rifle", "pistol", "loza"]
const AK := 0.00972
const DATA := {
	"shotgun": {"name": "МР-133, 12 калібр", "cap": 5, "res": 30, "hip": Vector3(0.125,-0.158,-0.37), "aim": Vector3(0,-0.103,-0.19), "ar": 0.034, "fov": 47.0, "muz": Vector3(0,0.045,-0.82)},
	"rifle": {"name": "Гвинтівка 7,62", "cap": 5, "res": 25, "hip": Vector3(0.12,-0.170,-0.37), "aim": Vector3(0,-0.0955,-0.20), "ar": 0.0012, "fov": 36.0, "muz": Vector3(0,0.071,-0.90)},
	"pistol": {"name": "Службовий пістолет", "cap": 8, "res": 40, "hip": Vector3(0.095,-0.150,-0.40), "aim": Vector3(0,-0.0855,-0.36), "fov": 50.0, "muz": Vector3(0,0.062,-0.18)},
	"loza": {"name": "Прилад «Лоза»", "cap": -1, "res": 0, "hip": Vector3(0,-0.118,-0.40), "aim": Vector3(0,-0.085,-0.31), "fov": 52.0, "muz": Vector3.ZERO},
}
var p                      # player.gd
var vm: Node3D
var gun := {}              # назва -> {n, частини}
var cur := ""
var next := ""
var mag := {"shotgun": 5, "rifle": 5, "pistol": 8}
var res := {"shotgun": 30, "rifle": 25, "pistol": 40}
var eq := 0.0
var st := ""               # "", cycle, reload
var stt := 0.0
var rl := {}
var cool := 0.0
var thr := -1.0
var med := -1.0
var nud := -1.0
var _thrown := false
var _stone := 0.0
var _stone_on := false
var _rec := Vector3.ZERO   # z назад, x угору, y вбік
var _rec_v := Vector3.ZERO
var _sway := Vector2.ZERO
var _unaim := 0.0
var _spr := 0.0
var _wall := 0.0
var _tilt := 0.0
var _pump := 0.0
var _bolt_r := 0.0
var _bolt_z := 0.0
var _slide := 0.0
var _magz := 0.0
var _done := {}
var sk: Skeleton3D
var B := {}
var _flash: MeshInstance3D
var _flash_t := 0.0
var _flash_new := false
var _cone: MeshInstance3D
var _shell: Node3D
var _round: Node3D
var _hmag: Node3D
var _roll_b: MeshInstance3D
var _rock: MeshInstance3D
var _rock_l: OmniLight3D
var _needle: Node3D
var _lamp: MeshInstance3D
var _lamp_m: StandardMaterial3D
var _nang := 0.0
var _lph := 0.0
var _lpow := 0.0
var _muz_w := Vector3.ZERO

func build():
	vm = Node3D.new(); vm.scale = Vector3.ONE*SC; add_child(vm)
	_mk_shotgun(); _mk_rifle(); _mk_pistol(); _mk_loza(); _mk_props(); _mk_arms()
	for m in vm.find_children("*", "GeometryInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.layers = 2
		m.extra_cull_margin = 2.0
	p._light.light_cull_mask = 0xFFFFF & ~2
	for g in gun.values(): g.n.visible = false
	select("shotgun", true)

# ---------- побудова ----------
func _holder(k: String) -> Node3D:
	var n := Node3D.new(); n.name = k; vm.add_child(n); gun[k] = {"n": n}; return n

func _find(root: Node, s: String) -> Node:
	for c in root.find_children("*", "Node3D", true, false):
		if String(c.name) == s: return c
	return null

func _mk_shotgun():
	var h := _holder("shotgun")
	var m := G.model("res://assets/people_creatures_props/shotgun_mr133.glb")
	for a in m.find_children("*", "AnimationPlayer", true, false): a.queue_free()
	var b := Basis(Vector3.UP, PI).scaled(Vector3.ONE*0.004)
	m.transform = Transform3D(b, -(b*Vector3(37.78,-20,-118)))
	h.add_child(m)
	var sh := _find(m, "Object001"); if sh: sh.visible = false
	var pu := _find(m, "Object129"); gun.shotgun.pump = pu; gun.shotgun.pz = pu.position if pu else Vector3.ZERO
	gun.shotgun.lift = _find(m, "Object122")

func _mk_rifle():
	var h := _holder("rifle")
	var m := G.model("res://assets/models/bolt_action_rifle_7_62/bolt_action_rifle_7_62.gltf")
	var b := Basis(Vector3.UP, PI/2)
	m.transform = Transform3D(b, -(b*Vector3(-0.30,-0.02,0)))
	h.add_child(m)
	var P := "bolt_action_rifle_7_62"
	for s in ["_scope","_bullet_54mm"]:
		var x := _find(m, P+s); if x: x.visible = false
	gun.rifle.a = _find(m, P+"_bolt_a"); gun.rifle.b = _find(m, P+"_bolt_b")
	gun.rifle.a0 = gun.rifle.a.position if gun.rifle.a else Vector3.ZERO; gun.rifle.b0 = gun.rifle.b.position if gun.rifle.b else Vector3.ZERO

func _mk_pistol():
	var h := _holder("pistol")
	var m := G.model("res://assets/models/service_pistol/service_pistol.gltf")
	var b := Basis(Vector3.UP, PI/2)
	m.transform = Transform3D(b, Vector3.ZERO)
	h.add_child(m)
	var P := "service_pistol_"
	for s in ["pistol_b","slide_b","hammer_b","trigger_b","bullet","magazine_empty"]:
		var x := _find(m, P+s); if x: x.visible = false
	gun.pistol.slide = _find(m, P+"slide_a"); gun.pistol.s0 = gun.pistol.slide.position if gun.pistol.slide else Vector3.ZERO
	gun.pistol.mag = _find(m, P+"magazine_loaded"); gun.pistol.hammer = _find(m, P+"hammer_a")
	if gun.pistol.mag: gun.pistol.mag.position = Vector3.ZERO

func _mk_loza():
	var h := _holder("loza")
	var m := G.model("res://assets/people_creatures_props/army_radio.glb")
	m.scale = Vector3(0.0056,0.0056,0.0042); m.position = Vector3(0,-0.052,0); h.add_child(m)
	# шкала
	var S := Vector2i(360, 216); var im := Image.create(S.x,S.y,true,Image.FORMAT_RGB8)
	var ns := FastNoiseLite.new(); ns.frequency = 0.02; ns.seed = 9
	var c0 := Vector2(S.x*0.5, S.y*1.02)
	for y in S.y:
		for x in S.x:
			var col := Color(0.84,0.78,0.6).darkened(clampf(0.1+ns.get_noise_2d(x,y)*0.35,0,0.5))
			var d := Vector2(x,y)-c0; var r := d.length(); var a := rad_to_deg(atan2(d.x,-d.y))
			if absf(a) < 51.0:
				if absf(r-172.0) < 1.6: col = Color(0.09,0.07,0.05)
				var st5 := absf(fposmod(a+2.5,5.0)-2.5)*r*0.01745
				var big := absf(fposmod(a+12.5,25.0)-12.5) < 0.6
				if r > 172.0 and r < (198.0 if big else 185.0) and st5 < (2.0 if big else 1.0): col = Color(0.09,0.07,0.05)
				if absf(a) < 7.0 and r > 150.0 and r < 168.0: col = Color(0.62,0.12,0.06)
			var ed := minf(minf(x,S.x-x),minf(y,S.y-y)); col = col.darkened(clampf(1.0-ed/26.0,0,1)*0.45)
			im.set_pixel(x,y,col)
	im.generate_mipmaps()
	var fm := StandardMaterial3D.new(); fm.albedo_texture = ImageTexture.create_from_image(im); fm.roughness = 0.5
	fm.emission_enabled = true; fm.emission_texture = fm.albedo_texture; fm.emission_energy_multiplier = 0.22
	var q := QuadMesh.new(); q.size = Vector2(0.135,0.081); q.material = fm
	var face := MeshInstance3D.new(); face.mesh = q; face.position = Vector3(0,0.006,0.0125); h.add_child(face)
	var fr := StandardMaterial3D.new(); fr.albedo_color = Color(0.1,0.1,0.09); fr.roughness = 0.55; fr.metallic = 0.6
	for r in [[Vector3(0,0.049,0.012),Vector3(0.15,0.008,0.014)],[Vector3(0,-0.037,0.012),Vector3(0.15,0.008,0.014)],[Vector3(-0.071,0.006,0.012),Vector3(0.008,0.092,0.014)],[Vector3(0.071,0.006,0.012),Vector3(0.008,0.092,0.014)]]:
		_box(h, r[0], r[1], fr)
	_needle = Node3D.new(); _needle.position = Vector3(0,-0.033,0.0145); h.add_child(_needle)
	var nm := StandardMaterial3D.new(); nm.albedo_color = Color(0.5,0.05,0.03); nm.roughness = 0.4
	_box(_needle, Vector3(0,0.034,0), Vector3(0.0016,0.068,0.001), nm)
	var hub := CylinderMesh.new(); hub.top_radius = 0.006; hub.bottom_radius = 0.0065; hub.height = 0.004; hub.material = fr
	var hn := MeshInstance3D.new(); hn.mesh = hub; hn.rotation.x = PI/2; _needle.add_child(hn)
	var lb := Label3D.new(); lb.text = "ЛОЗА"; lb.font_size = 48; lb.pixel_size = 0.00016; lb.outline_size = 0; lb.modulate = Color(0.12,0.09,0.06); lb.position = Vector3(0,-0.008,0.0135); lb.shaded = true; h.add_child(lb)
	for s in [-1,1]:
		var l2 := Label3D.new(); l2.text = "Л" if s < 0 else "П"; l2.font_size = 40; l2.pixel_size = 0.00016; l2.outline_size = 0; l2.modulate = Color(0.12,0.09,0.06); l2.position = Vector3(0.057*s,0.0,0.0135); l2.shaded = true; h.add_child(l2)
	# лампочка
	_lamp_m = StandardMaterial3D.new(); _lamp_m.albedo_color = Color(0.35,0.05,0.02); _lamp_m.roughness = 0.2; _lamp_m.emission_enabled = true; _lamp_m.emission = Color(1.0,0.22,0.06); _lamp_m.emission_energy_multiplier = 0.0
	var sp := SphereMesh.new(); sp.radius = 0.0068; sp.height = 0.0136; sp.radial_segments = 12; sp.rings = 6; sp.material = _lamp_m
	_lamp = MeshInstance3D.new(); _lamp.mesh = sp; _lamp.position = Vector3(0.05,0.061,-0.004); h.add_child(_lamp)
	# мідна рогатка
	var cu := StandardMaterial3D.new(); cu.albedo_color = Color(0.62,0.33,0.17); cu.metallic = 0.85; cu.roughness = 0.4
	_rod(h, Vector3(-0.02,0.05,-0.03), Vector3(-0.02,0.105,-0.06), 0.0024, cu)
	_rod(h, Vector3(-0.02,0.105,-0.06), Vector3(-0.075,0.165,-0.13), 0.0021, cu); _rod(h, Vector3(-0.02,0.105,-0.06), Vector3(0.035,0.165,-0.13), 0.0021, cu)
	for i in 5: _rod(h, Vector3(-0.024,0.06+i*0.006,-0.036-i*0.0033), Vector3(-0.016,0.062+i*0.006,-0.036-i*0.0033), 0.0042, fr)

func _box(par: Node3D, pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = size; b.material = m
	var n := MeshInstance3D.new(); n.mesh = b; n.position = pos; par.add_child(n); return n

func _rod(par: Node3D, a: Vector3, b: Vector3, r: float, m: Material):
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = a.distance_to(b)+r; c.radial_segments = 8; c.rings = 1; c.material = m
	var n := MeshInstance3D.new(); n.mesh = c; par.add_child(n)
	var y := (b-a).normalized(); var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	n.transform = Transform3D(Basis(x,y,x.cross(y)), (a+b)*0.5)

func _mk_props():
	_cone = MeshInstance3D.new(); _cone.mesh = p._cone_mesh; vm.add_child(_cone); _cone.visible = false
	var red := StandardMaterial3D.new(); red.albedo_color = Color(0.5,0.06,0.04); red.roughness = 0.45
	var br := StandardMaterial3D.new(); br.albedo_color = Color(0.78,0.58,0.26); br.metallic = 0.9; br.roughness = 0.32
	_shell = Node3D.new(); vm.add_child(_shell); _rod(_shell, Vector3(0,0,0.03), Vector3(0,0,-0.03), 0.0103, red); _rod(_shell, Vector3(0,0,0.034), Vector3(0,0,0.02), 0.011, br); _shell.visible = false
	_round = Node3D.new(); vm.add_child(_round); _rod(_round, Vector3(0,0,0.026), Vector3(0,0,-0.026), 0.006, br); _rod(_round, Vector3(0,0,-0.026), Vector3(0,0,-0.045), 0.0038, br); _round.visible = false
	_hmag = Node3D.new(); vm.add_child(_hmag); _hmag.visible = false
	if gun.pistol.mag:
		var mm: MeshInstance3D = gun.pistol.mag.duplicate(); mm.transform = Transform3D(Basis(Vector3.UP, PI/2), Vector3.ZERO); mm.visible = true; _hmag.add_child(mm)
	var ga := StandardMaterial3D.new(); ga.albedo_color = Color(0.83,0.81,0.74); ga.roughness = 0.95
	var rb := CylinderMesh.new(); rb.top_radius = 0.024; rb.bottom_radius = 0.024; rb.height = 0.06; rb.radial_segments = 16; rb.material = ga
	_roll_b = MeshInstance3D.new(); _roll_b.mesh = rb; vm.add_child(_roll_b); _roll_b.visible = false
	var rm := StandardMaterial3D.new(); rm.albedo_color = Color(0.32,0.2,0.13); rm.roughness = 0.6; rm.emission_enabled = true; rm.emission = Color(1.0,0.5,0.16); rm.emission_energy_multiplier = 1.6
	var sp := SphereMesh.new(); sp.radius = 0.02; sp.height = 0.03; sp.radial_segments = 9; sp.rings = 5; sp.material = rm
	_rock = MeshInstance3D.new(); _rock.mesh = sp; vm.add_child(_rock); _rock.visible = false
	_rock_l = OmniLight3D.new(); _rock_l.light_color = Color(1,0.6,0.28); _rock_l.omni_range = 1.6; _rock_l.light_energy = 0.09; _rock.add_child(_rock_l)
	# спалах біля дула
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(2.6,2.1,1.5); m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_fog = true
	if G.fx and G.fx.has_method("tex"): m.albedo_texture = G.fx.tex("flash")
	var q := QuadMesh.new(); q.size = Vector2(0.42,0.42); q.material = m
	_flash = MeshInstance3D.new(); _flash.mesh = q; vm.add_child(_flash); _flash.visible = false
	var q2 := QuadMesh.new(); q2.size = Vector2(0.2,0.5); q2.material = m
	for i in 2:
		var s := MeshInstance3D.new(); s.mesh = q2; s.rotation = Vector3(-PI/2, 0, 0) if i == 0 else Vector3(-PI/2, PI/2, 0); s.position.z = -0.14; _flash.add_child(s)

func _mk_arms():
	var s := G.model("res://assets/people_creatures_props/soldier_plain.glb")
	sk = s.find_children("*", "Skeleton3D", true, false)[0]
	var names := []
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i); names.append(n)
		var c := n.replace("mott_var01_", "")
		c = c.substr(0, c.rfind("_"))
		B[c] = i
	var ok := {}
	for k in B:
		for q in ["LeftArm","LeftForeArm","LeftHand","RightArm","RightForeArm","RightHand"]:
			if k.begins_with(q): ok[B[k]] = true
	sk.get_parent().remove_child(sk); sk.owner = null
	for c in sk.get_children():
		if not (c is MeshInstance3D): continue
		c.owner = null
		var am := ArrayMesh.new(); var src: Mesh = c.mesh
		for si in src.get_surface_count():
			var arr := src.surface_get_arrays(si)
			var bones = arr[Mesh.ARRAY_BONES]; var wts = arr[Mesh.ARRAY_WEIGHTS]; var vn: int = arr[Mesh.ARRAY_VERTEX].size()
			var per: int = bones.size()/vn
			var good := PackedByteArray(); good.resize(vn)
			var bm := {}
			for v in vn:
				var sum := 0.0
				for j in per:
					var bi: int = bones[v*per+j]
					if not bm.has(bi):
						var rb := -1
						if c.skin: rb = c.skin.get_bind_bone(bi); if rb < 0: rb = sk.find_bone(c.skin.get_bind_name(bi))
						else: rb = bi
						bm[bi] = ok.has(rb)
					if bm[bi]: sum += wts[v*per+j]
				good[v] = 1 if sum > 0.985 else 0
			var idx = arr[Mesh.ARRAY_INDEX]; var out := PackedInt32Array()
			if idx == null: idx = PackedInt32Array(range(vn))
			for t in range(0, idx.size(), 3):
				if good[idx[t]] and good[idx[t+1]] and good[idx[t+2]]: out.append(idx[t]); out.append(idx[t+1]); out.append(idx[t+2])
			if out.is_empty(): continue
			arr[Mesh.ARRAY_INDEX] = out
			var fl := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fl)
			var mt = c.get_active_material(si)
			if mt is BaseMaterial3D:
				mt = mt.duplicate(); mt.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED; mt.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED; mt.emission_enabled = false; mt.roughness = maxf(mt.roughness, 0.75); mt.metallic = 0.0; mt.metallic_specular = 0.3; mt.cull_mode = BaseMaterial3D.CULL_DISABLED; mt.albedo_color = Color(0.72,0.75,0.72) if String(c.name) == "Object_11" else Color(1.15,1.15,1.12)
			am.surface_set_material(am.get_surface_count()-1, mt)
		if am.get_surface_count() == 0: c.queue_free(); continue
		c.mesh = am; c.custom_aabb = AABB(Vector3(-200,-200,-200), Vector3(400,400,400)); c.visible = true
	sk.transform = Transform3D(Basis().scaled(Vector3.ONE*AK), Vector3.ZERO)
	vm.add_child(sk); sk.reset_bone_poses()
	s.free()

# ---------- руки ----------
# поза: [зап'ястя, кватерніон, згин пальців, вказівний, великий]
func hpose(sp: Transform3D, P: Vector3, F: Vector3, N: Vector3, curl: float, idx: float, th: float) -> Array:
	F = (sp.basis*F).normalized(); N = (sp.basis*N); N = (N - F*N.dot(F)).normalized()
	var P2 := sp*P
	return [P2 - F*0.082 - N*0.026, Basis(F.cross(N), F, N).get_rotation_quaternion(), curl, idx, th]

func _mix(a: Array, b: Array, t: float) -> Array:
	t = clampf(t,0,1); t = t*t*(3.0-2.0*t)
	return [a[0].lerp(b[0],t), a[1].slerp(b[1],t), lerpf(a[2],b[2],t), lerpf(a[3],b[3],t), lerpf(a[4],b[4],t)]

func _keys(t: float, ks: Array) -> Array:
	if t <= ks[0][0]: return ks[0][1]
	for i in ks.size()-1:
		if t < ks[i+1][0]: return _mix(ks[i][1], ks[i+1][1], (t-ks[i][0])/(ks[i+1][0]-ks[i][0]))
	return ks[-1][1]

func _palm(h: Array, off := Vector3(0,0.082,0.045)) -> Vector3: return h[0] + Basis(h[1])*off

func _arm(side: String, h: Array):
	var sgn := -1.0 if side == "Left" else 1.0
	var hb := Basis(h[1]); var wp: Vector3 = h[0]
	var S := Vector3(0.21*sgn,-0.34,0.10)
	var dir := ((S-wp).normalized() - hb.y*0.55 + Vector3(0.10*sgn,-0.12,0)).normalized()
	var L2 := 28.1*AK
	var E := wp + dir*L2
	var fy := -dir; var fz := (hb.z - fy*hb.z.dot(fy)).normalized(); var fb := Basis(fy.cross(fz), fy, fz)
	var ud := (S-E).normalized(); var uy := -ud; var uz := (fz - uy*fz.dot(uy)).normalized(); var ub := Basis(uy.cross(uz), uy, uz)
	var sh: Transform3D = sk.get_bone_global_pose(B[side+"Shoulder"])
	var ga := Transform3D(ub, (E + ud*27.24*AK)/AK)
	var gf := Transform3D(fb, E/AK); var gh := Transform3D(hb, wp/AK)
	_setb(B[side+"Arm"], sh.affine_inverse()*ga); _setb(B[side+"ForeArm"], ga.affine_inverse()*gf); _setb(B[side+"Hand"], gf.affine_inverse()*gh)
	for f in ["Index","Middle","Ring","Pinky"]:
		var c: float = h[3] if f == "Index" else h[2]
		_fing(side+"Hand"+f+"1", c*1.25, 0.0); _fing(side+"Hand"+f+"2", c*1.55, 0.0); _fing(side+"Hand"+f+"3", c*0.95, 0.0)
	_fing(side+"HandThumb1", h[4]*0.55, h[4]*0.35*sgn); _fing(side+"HandThumb2", h[4]*0.55, 0.0); _fing(side+"HandThumb3", h[4]*0.65, 0.0)

func _setb(i: int, t: Transform3D):
	sk.set_bone_pose_position(i, t.origin); sk.set_bone_pose_rotation(i, t.basis.get_rotation_quaternion())

func _fing(n: String, a: float, z: float):
	var i: int = B.get(n, -1)
	if i >= 0: sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT, a)*Quaternion(Vector3.BACK, z))

# ---------- керування ----------
func refill():
	for k in mag: mag[k] = DATA[k].cap; res[k] = DATA[k].res
	st = ""; thr = -1.0; med = -1.0; nud = -1.0; cool = 0.0; _stone_on = false; _stone = 0.0; position = Vector3.ZERO; _hideprops(); _reset_parts()

func _reset_parts():
	_pump = 0; _bolt_r = 0; _bolt_z = 0; _slide = 0; _magz = 0; _rec = Vector3.ZERO; _rec_v = Vector3.ZERO; _tilt = 0; _done = {}

func select(k: String, now := false):
	if not gun.has(k): return
	if now:
		if cur != "": gun[cur].n.visible = false
		cur = k; next = ""; gun[k].n.visible = true; eq = 0.55; st = ""; thr = -1.0; med = -1.0; _hideprops(); _reset_parts(); _hud()
		if sk: tick(0.001)
		return
	if k == cur and next == "": return
	next = k; st = ""; _hideprops()
	if G.sfx: G.sfx.play("cloth", null, -10.0)

func cycle(dd: int):
	var i := ORDER.find(next if next != "" else cur)
	select(ORDER[posmod(i+dd, ORDER.size())])

func can_aim() -> bool: return next == "" and st != "reload" and thr < 0.0 and med < 0.0 and _wall < 0.5
func aim_fov() -> float: return lerpf(DATA[cur].fov, p.fov_base-4.0, _unaim) if cur != "" else 60.0
func _busy() -> bool: return next != "" or thr >= 0.0 or med >= 0.0 or eq < 0.85 or p.rewinding or p.dead

func _hud():
	p.weapon_name = DATA[cur].name
	p.ammo_mag = mag.get(cur, -1); p.ammo_reserve = res.get(cur, 0)

func spend(n: int):
	if mag.has(cur): mag[cur] = maxi(0, mag[cur]-n); _hud()

func throw_cone():
	if thr >= 0.0 or med >= 0.0 or next != "" or p.dead: return
	if p.cones <= 0:
		if G.hud: G.hud.hint("Шишок нема — підбери кинуті", 1.8)
		return
	if st == "reload": st = ""; _hideprops(); _pump = 0; _bolt_r = 0; _bolt_z = 0
	thr = 0.0; _thrown = false
	if G.sfx: G.sfx.play("cloth", null, -14.0)

func medkit(): med = 0.0; st = ""; _hideprops()
func nudge(): nud = 0.0
func stone(on: bool): _stone_on = on

func trigger():
	if cur == "loza" or _busy() or cool > 0.0 or _wall > 0.7: return
	if p.sprinting: return
	if st == "reload":
		if mag[cur] > 0 and cur != "pistol": rl.stop = true
		return
	if st == "cycle": return
	if mag[cur] <= 0:
		if G.sfx: G.sfx.play("dry", null, -3.0)
		cool = 0.25
		if res[cur] > 0: reload()
		return
	_fire()

func _fire():
	mag[cur] -= 1; _hud()
	var c: Camera3D = p.cam
	var aim: float = p.aim_amount
	var mv := clampf(p.velocity.length()/5.0, 0, 1)
	var o := c.global_position
	var n := 1; var sp := 0.0; var dmg := 30.0
	match cur:
		"shotgun":
			n = 8; sp = lerpf(3.1, 2.1, aim); dmg = 15.0
			_kick(0.075, 0.13, 0.05); p.add_recoil(0.055, randf_range(-0.012,0.012)); st = "cycle"; stt = 0.0; _done = {}; cool = 0.12
			if G.sfx: G.sfx.play("shot_shotgun", null, 0.0, randf_range(0.96,1.03))
		"rifle":
			sp = lerpf(1.3 + mv*1.8, 0.04 + mv*0.5, aim); dmg = 92.0
			_kick(0.085, 0.10, 0.03); p.add_recoil(0.06, randf_range(-0.012,0.012)); st = "cycle"; stt = 0.0; _done = {}; cool = 0.15
			if G.sfx: G.sfx.play("shot_rifle", null, 0.0, randf_range(0.97,1.03))
		"pistol":
			sp = lerpf(1.5 + mv*1.6, 0.35 + mv*0.6, aim); dmg = 31.0
			_kick(0.035, 0.16, 0.05); p.add_recoil(0.026, randf_range(-0.01,0.01)); _slide = 1.0; cool = 0.14
			if G.sfx: G.sfx.play("shot_pistol", null, 0.0, randf_range(0.96,1.05))
	if G.game: G.game.shake(0.32 if cur != "pistol" else 0.14)
	G.make_noise(p.global_position, 80.0)
	_flash_t = 0.05; _flash_new = true; _flash.visible = true; _flash.rotation.z = randf()*TAU; _flash.scale = Vector3.ONE*randf_range(0.8,1.2)*(1.0 if cur != "pistol" else 0.6)
	var fwd := -c.global_basis.z
	var muz := c.global_position + (_muz_w - c.global_position)/SC   # справжня відстань до дула
	if G.fx:
		G.fx.light(c.global_position + fwd*1.1, 2.3 if cur != "pistol" else 1.4)
		G.fx.smoke(c.global_position + (muz - c.global_position)*1.05, fwd + Vector3.UP*0.15)
		if cur == "pistol": _eject("pistol")
	var ss := get_world_3d().direct_space_state
	var ex := [p.get_rid()]
	var snd := 0; var hits := {}
	for i in n:
		var a := randf()*TAU; var r := deg_to_rad(sp)*sqrt(randf())
		var dir := (c.global_basis*Vector3(cos(a)*tan(r), sin(a)*tan(r), -1.0)).normalized()
		var q := PhysicsRayQueryParameters3D.create(o, o + dir*150.0, 1|4|8); q.exclude = ex
		var h := ss.intersect_ray(q)
		var e: Vector3 = h.position if h else o + dir*150.0
		if G.fx and i < 1: G.fx.tracer(muz + dir*3.0, e)
		if not h: continue
		var t = h.collider; var u = t
		while u and not u.has_method("hit"): u = u.get_parent()
		if t is RigidBody3D: t.apply_impulse(dir*0.25)
		if u:
			var fall := clampf(1.0 - (o.distance_to(e)-10.0)/32.0, 0.25, 1.0) if n > 1 else 1.0
			var part := str(t.get_meta("part", "head" if "head" in String(t.name).to_lower() else "body"))
			u.hit(dmg*fall, e, dir, part)
			if G.fx and snd < 2 and not t.has_meta("nofx"): G.fx.blood(e, dir); snd += 1
		elif G.fx:
			var s := "concrete"
			if t.has_method("surf_at"): s = t.surf_at(e)
			else: s = str(t.get_meta("surf", "mud" if h.normal.y > 0.8 else "concrete"))
			if i < 4: G.fx.impact(e, h.normal, s)
			elif G.fx.has_method("hole"): G.fx.hole(e, h.normal, s)
	if mag[cur] <= 0 and cur == "pistol": _done["lock"] = true

func _kick(z: float, x: float, y: float): _rec_v += Vector3(x*22.0*0.55, randf_range(-y,y)*14.0, z*34.0)*(1.0 - p.aim_amount*0.35)

func _eject(kind: String):
	if not G.fx: return
	var c: Camera3D = p.cam; var g: Node3D = gun[cur].n
	var at: Vector3 = {"shotgun": Vector3(0.03,0.045,-0.12), "rifle": Vector3(0.02,0.08,-0.06), "pistol": Vector3(0.02,0.07,-0.02)}[cur]
	var wpos := c.global_position + (g.global_transform*at - c.global_position)/SC
	var v: Vector3 = c.global_basis*Vector3(randf_range(1.4,2.2), randf_range(1.2,2.0), randf_range(0.2,0.8)) + p.velocity
	G.fx.casing(wpos, v, kind, g.global_basis.orthonormalized())

func reload():
	if cur == "loza" or st != "" or _busy(): return
	var cap: int = DATA[cur].cap
	if mag[cur] >= cap or res[cur] <= 0: 
		if res[cur] <= 0 and G.hud: G.hud.hint("Набоїв більше нема", 1.6)
		return
	st = "reload"; stt = 0.0; _done = {}
	var n := mini(cap - mag[cur], res[cur])
	rl = {"n": n, "i": 0, "empty": mag[cur] == 0, "stop": false}
	if G.sfx: G.sfx.play("cloth", null, -10.0)

func _hideprops():
	for x in [_shell, _round, _hmag, _cone, _roll_b]: if x: x.visible = false
	if gun.has("pistol") and gun.pistol.mag: gun.pistol.mag.visible = true

func _once(k: String) -> bool:
	if _done.has(k): return false
	_done[k] = true; return true

func _s(n: String, db := -3.0, pi := 1.0): if G.sfx: G.sfx.play(n, null, db, pi)

func _tri(t: float, a: float, b: float, c: float, d2: float) -> float:   # 0→1→0
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d2,t))

# ---------- кадр ----------
func tick(d: float):
	if cur == "" or sk == null: return
	cool -= d
	if next != "":
		eq = maxf(0.0, eq - d*5.0)
		if eq <= 0.0:
			gun[cur].n.visible = false; cur = next; next = ""; gun[cur].n.visible = true; _reset_parts(); _hud()
			_s("cloth", -8.0, 0.9)
	else: eq = minf(1.0, eq + d*3.4)
	var D: Dictionary = DATA[cur]
	var g: Node3D = gun[cur].n
	var aim: float = p.aim_amount; aim = aim*aim*(3.0-2.0*aim)
	_unaim = _tri(stt, 0.08, 0.26, 0.86, 1.1) if st == "cycle" and cur == "rifle" else 0.0   # затвор — опустивши гвинтівку від ока, щоб рука не затуляла
	aim *= 1.0-_unaim
	# перешкода перед дулом
	var c: Camera3D = p.cam
	var w3 := get_world_3d()
	var wt := 0.0
	if w3 and Engine.get_process_frames() % 2 == 0 and not p.rewinding:
		var q := PhysicsRayQueryParameters3D.create(c.global_position, c.global_position - c.global_basis.z*1.0, 1); q.exclude = [p.get_rid()]
		var h := w3.direct_space_state.intersect_ray(q)
		_done["wd"] = clampf((0.82 - c.global_position.distance_to(h.position))/0.35, 0, 1) if h and cur != "loza" and cur != "pistol" else 0.0
	wt = _done.get("wd", 0.0)
	_wall = lerpf(_wall, wt, 1.0-exp(-10.0*d))
	_spr = lerpf(_spr, 1.0 if p.sprinting else 0.0, 1.0-exp(-8.0*d))
	_sway = _sway.lerp(p.look_vel, 1.0-exp(-12.0*d))
	_rec_v += (-_rec*210.0 - _rec_v*19.0)*d; _rec += _rec_v*d
	var L := Vector3.ZERO; var R := Vector3.ZERO     # додатковий рух від дій
	var st_l: Array = []; var st_r: Array = []
	match st:
		"cycle": stt += d; _do_cycle()
		"reload": stt += d; L = Vector3.ZERO
	_slide = move_toward(_slide, 1.0 if cur == "pistol" and mag.pistol == 0 else 0.0, d*(9.0 if mag.pistol > 0 else 0.0)) if cur == "pistol" else 0.0
	var tl := 1.0 if st == "reload" else 0.0
	_tilt = lerpf(_tilt, tl, 1.0-exp(-9.0*d))
	match cur:
		"shotgun": L += Vector3(-0.03,0.03,0.05)*_tilt; R += Vector3(0.22,0.12,0.62)*_tilt
		"rifle": L += Vector3(-0.05,0.025,0.04)*_tilt; R += Vector3(0.10,0.18,0.12)*_tilt
		"pistol": L += Vector3(-0.03,0.045,0.02)*_tilt; R += Vector3(0.28,0.30,-0.32)*_tilt
	if st == "cycle":
		var a := _tri(stt, 0.12, 0.3, 0.5, 0.75)
		if cur == "shotgun": R += Vector3(0.05,0.02,0.09)*a; L += Vector3(0,-0.008,0.02)*a
		if cur == "rifle":
			a = _tri(stt, 0.12, 0.32, 0.8, 1.1)
			R += Vector3(0.03,0.05,0.16)*a*(1.0-aim*0.6); L += Vector3(-0.012,-0.012,0.03)*a*(1.0-aim*0.6)
	if thr >= 0.0: var a2 := _tri(thr,0.0,0.2,0.7,0.95); L += Vector3(0.03,-0.05,0.03)*a2; R += Vector3(-0.12,-0.12,-0.1)*a2
	if med >= 0.0: var a3 := _tri(med,0.0,0.25,1.25,1.5); L += Vector3(0.03,-0.26,0.05)*a3; R += Vector3(-0.4,0,0)*a3
	if _stone > 0.01: L += Vector3(0.05,-0.08,0.04)*_stone; R += Vector3(-0.2,-0.2,-0.15)*_stone
	if nud >= 0.0: nud += d; var a4 := sin(clampf(nud/0.35,0,1)*PI); L.z -= 0.03*a4; L.y -= 0.02*a4; if nud > 0.35: nud = -1.0
	# база
	var pos: Vector3 = D.hip.lerp(D.aim, aim)
	var hipk := 1.0-aim
	var rot := Vector3(0.0, 0.035*hipk if cur != "loza" else 0.0, 0.0)
	rot.x += float(D.get("ar", 0.0))*aim
	if cur == "loza": rot.x = -0.42*hipk - 0.2*aim
	var ba: float = p.bob_amp; var bb: float = p.bob
	var bk := lerpf(1.0, 0.12, aim)
	pos += Vector3(cos(bb)*0.011, -absf(sin(bb))*0.012 + 0.005, 0)*ba*bk
	rot += Vector3(sin(bb*2.0)*0.006, cos(bb)*0.012, cos(bb)*0.018)*ba*bk
	var idk := 0.12 if p._act != "aim" else 0.0   # мушка тримається точки влучання
	pos += Vector3(sin(G.t*0.9)*0.0016, sin(G.t*1.3)*0.0024, 0)*lerpf(1.0, idk, aim)
	rot += Vector3(sin(G.t*1.3+0.5)*0.0045, sin(G.t*0.8)*0.0045, 0)*lerpf(1.0, idk, aim)
	pos += Vector3(-_sway.x*0.10, _sway.y*0.08, 0)*lerpf(1.0, 0.25, aim)
	rot += Vector3(_sway.y*0.30, _sway.x*0.36, _sway.x*0.3)*lerpf(1.0, 0.18, aim)
	pos.y += p._land*0.18 - (0.02 if p.is_crouched() else 0.0)*hipk
	if cur != "loza":
		pos += Vector3(-0.045,-0.045,0.05)*_spr; rot += Vector3(-0.28,0.62,0.12)*_spr
		pos += Vector3(0.0,-0.03,0.10)*_wall; rot += Vector3(0.62,0.12,0.1)*_wall
	else:      # біля знахідки й після неї прилад опускається, щоб не затуляти
		var lk := 0.0
		if G.trap and G.trap.has_method("loza_state") and G.trap.loza_on: lk = 1.0 if G.trap.find_taken else 1.0-smoothstep(3.2, 5.2, float(G.trap.loza_state().dist))
		_lz_low = lerpf(_lz_low, lk, 1.0-exp(-4.0*d))
		pos += Vector3(0,-0.05,0.02)*_spr + Vector3(0,-0.085,0.01)*_lz_low*hipk; rot.x -= 0.12*_lz_low*hipk
	var low := 1.0-eq; low = low*low*(3.0-2.0*low)
	pos += Vector3(0.02,-0.32,0.06)*low; rot += Vector3(-0.55,0.15,0.1)*low
	pos += L; rot += R
	pos.z += _rec.z; pos.y += _rec.x*0.02; rot.x += _rec.x; rot.y += _rec.y
	g.transform = Transform3D(Basis.from_euler(rot), pos)
	# руки
	var hs := _hands(g.transform)
	st_l = hs[0]; st_r = hs[1]
	if st == "reload":
		var o := _do_reload(g.transform, st_l, st_r); st_l = o[0]; st_r = o[1]
	elif st == "cycle" and cur == "rifle": st_r = _bolt_hand(g.transform, st_r, stt)
	if thr >= 0.0: thr += d; st_l = _do_throw(st_l)
	if med >= 0.0: med += d; st_l = _do_med(st_l)
	_stone = move_toward(_stone, 1.0 if _stone_on else 0.0, d*6.0)
	if _stone > 0.0:
		var sp := hpose(Transform3D(), Vector3(-0.10,-0.085,-0.36), Vector3(0.45,0.75,-0.5), Vector3(0.35,0.35,0.85), 0.42, 0.42, 0.45)
		st_l = _mix(st_l, sp, _stone); _rock.position = _palm(st_l, Vector3(0,0.09,0.04)); _rock.rotation.y += d*2.0
	_rock.visible = _stone > 0.3
	_parts()
	_arm("Left", st_l); _arm("Right", st_r)
	# спалах
	_muz_w = g.global_transform*D.muz
	if _flash_t > 0.0:
		if not _flash_new: _flash_t -= d
		_flash_new = false
		_flash.position = g.transform*(D.muz + Vector3(0,0,-0.05)); _flash.basis = Basis(g.transform.basis.get_rotation_quaternion())*Basis(Vector3.BACK, _flash_t*90.0)*_flash.scale.x
		if _flash_t <= 0.0: _flash.visible = false
	if cur == "loza": _loza(d)

func _hands(t: Transform3D) -> Array:
	match cur:
		"shotgun": return [hpose(t, Vector3(-0.004,-0.004,-0.37+_pump*0.1), Vector3(0.62,0.12,-0.76), Vector3(0.12,1,0.1), 0.62, 0.55, 0.35),
			hpose(t, Vector3(0.016,-0.022,0.075), Vector3(-0.1,-0.42,-0.9), Vector3(-1,0.12,0.05), 0.78, 0.42, 0.75)]
		"rifle": return [hpose(t, Vector3(-0.004,0.022,-0.34), Vector3(0.62,0.12,-0.76), Vector3(0.12,1,0.1), 0.62, 0.55, 0.35),
			hpose(t, Vector3(0.016,0.004,0.055), Vector3(-0.1,-0.42,-0.9), Vector3(-1,0.12,0.05), 0.78, 0.42, 0.75)]
		"pistol": return [hpose(t, Vector3(-0.020,-0.022,0.0), Vector3(0.25,-0.32,-0.9), Vector3(1,0.05,0.25), 0.72, 0.72, 0.5),
			hpose(t, Vector3(0.012,-0.004,0.016), Vector3(-0.05,-0.12,-1), Vector3(-1,0,0), 0.86, 0.5, 0.55)]
	return [hpose(t, Vector3(-0.100,-0.062,-0.03), Vector3(0.10,0.35,-0.92), Vector3(1,0,0.1), 0.5, 0.45, 0.35),
		hpose(t, Vector3(0.100,-0.062,-0.03), Vector3(-0.10,0.35,-0.92), Vector3(-1,0,0.1), 0.5, 0.45, 0.35)]

func _do_cycle():
	if cur == "shotgun":
		_pump = _tri(stt, 0.26, 0.38, 0.44, 0.58)
		if stt > 0.24 and _once("p"): _s("pump", -2.0)
		if stt > 0.38 and _once("e"): _eject("shell")
		if stt > 0.66: st = ""; _pump = 0.0
	else:
		_bolt(stt)
		if stt > 0.24 and _once("p"): _s("bolt", -2.0)
		if stt > 0.5 and _once("e"): _eject("rifle")
		if stt > 1.12: st = ""; _bolt_r = 0; _bolt_z = 0

func _bolt(t: float):
	_bolt_r = _tri(t, 0.26, 0.38, 0.78, 0.9); _bolt_z = _tri(t, 0.38, 0.52, 0.6, 0.78)

func _bolt_hand(t: Transform3D, r0: Array, tt: float) -> Array:
	var k := _bolt_r; var a := k*1.2
	var hp0 := Vector3(0.052*cos(a), 0.071 - 0.028*(1.0-k) + 0.045*sin(a), -0.045 + _bolt_z*0.085)
	var h := hpose(t, hp0 + Vector3(0.012,0.0,0.0), Vector3(-0.35,0.25,-0.9), Vector3(-0.8,-0.3+k*0.2,0.1), 0.55, 0.62, 0.75)
	return _mix(r0, h, _tri(tt, 0.1, 0.26, 0.9, 1.1))

func _do_reload(t: Transform3D, l0: Array, r0: Array) -> Array:
	var pouch := hpose(Transform3D(), Vector3(-0.10,-0.34,-0.22), Vector3(0.2,-0.3,-0.9), Vector3(0.3,0.9,0), 0.55, 0.5, 0.6)
	match cur:
		"shotgun":
			var T := 0.62; var A := 0.28
			var x := stt - A
			var port := hpose(t, Vector3(-0.004,-0.045,-0.075), Vector3(0.28,0.42,-0.86), Vector3(0.1,1,0.35), 0.5, 0.42, 0.55)
			var port2 := hpose(t, Vector3(-0.004,-0.018,-0.115), Vector3(0.28,0.42,-0.86), Vector3(0.1,1,0.35), 0.45, 0.36, 0.5)
			if rl.i < rl.n and not rl.stop or (x >= 0.0 and x < T*0.75 and rl.i < rl.n):
				if x < 0.0: return [_mix(l0, pouch, (stt)/A), r0]
				_shell.visible = x > 0.03 and x < T*0.62
				var h := _keys(x, [[0.0,pouch],[T*0.42,port],[T*0.62,port2],[T*0.72,port2],[T,pouch]])
				var pt := _palm(h, Vector3(0.0,0.135,0.045))
				_shell.transform = Transform3D(t.basis.orthonormalized(), pt.lerp(t*Vector3(0,0.0,-0.13), smoothstep(T*0.35,T*0.6,x)))
				if x > T*0.55 and _once("s%d" % rl.i): _s("shell_in", -2.0, randf_range(0.95,1.06))
				if x >= T:
					mag.shotgun += 1; res.shotgun -= 1; rl.i += 1; _hud(); stt = A
				return [h, r0]
			_shell.visible = false
			if not rl.has("e"): rl.e = stt
			var y: float = stt - rl.e
			var back := _mix(pouch, l0, y/0.28)
			if rl.empty:
				_pump = _tri(y, 0.34, 0.44, 0.5, 0.62)
				if y > 0.32 and _once("fp"): _s("pump", -2.0)
				if y > 0.7: st = ""; _pump = 0
			elif y > 0.3: st = ""
			return [back, r0]
		"rifle":
			var O := 0.6; var T2 := 0.52
			var rp := hpose(Transform3D(), Vector3(0.20,-0.33,-0.20), Vector3(-0.2,-0.3,-0.9), Vector3(-0.3,0.9,0), 0.55, 0.5, 0.6)
			if stt < O:
				_bolt(stt)
				if stt > 0.25 and _once("p"): _s("bolt", -3.0)
				return [l0, _mix(_bolt_hand(t, r0, stt), rp, (stt-0.46)/0.14) if stt > 0.46 else _bolt_hand(t, r0, stt)]
			var x2 := stt - O
			var top := hpose(t, Vector3(0.028,0.135,-0.035), Vector3(-0.72,-0.12,-0.68), Vector3(-0.25,-0.95,-0.1), 0.5, 0.4, 0.6)
			var top2 := hpose(t, Vector3(0.022,0.106,-0.045), Vector3(-0.72,-0.22,-0.65), Vector3(-0.25,-0.95,-0.1), 0.46, 0.34, 0.7)
			if rl.i < rl.n and not (rl.stop and x2 < 0.05):
				_bolt_r = 1; _bolt_z = 1
				_round.visible = x2 > 0.03 and x2 < T2*0.66
				var h2 := _keys(x2, [[0.0,rp],[T2*0.45,top],[T2*0.65,top2],[T2*0.72,top2],[T2,rp]])
				_round.transform = Transform3D(t.basis.orthonormalized(), _palm(h2, Vector3(0,0.13,0.05)).lerp(t*Vector3(0,0.072,-0.07), smoothstep(T2*0.4,T2*0.64,x2)))
				if x2 > T2*0.58 and _once("s%d" % rl.i): _s("shell_in", -3.0, randf_range(1.15,1.3))
				if x2 >= T2: mag.rifle += 1; res.rifle -= 1; rl.i += 1; _hud(); stt = O
				return [l0, h2]
			_round.visible = false
			if not rl.has("e"): rl.e = stt; _s("bolt", -4.0, 1.12)
			var y2: float = stt - rl.e + 0.6
			_bolt(y2)
			if y2 > 1.12: st = ""; _bolt_r = 0; _bolt_z = 0
			return [l0, _mix(rp, _bolt_hand(t, r0, y2), (y2-0.6)/0.14)]
		"pistol":
			var mg: Node3D = gun.pistol.mag
			var ins := hpose(t, Vector3(-0.004,-0.105,0.012), Vector3(0.25,0.25,-0.9), Vector3(0.1,1,0.2), 0.6, 0.6, 0.55)
			var ins2 := hpose(t, Vector3(-0.004,-0.062,0.004), Vector3(0.25,0.25,-0.9), Vector3(0.1,1,0.2), 0.6, 0.6, 0.55)
			var h3 := _keys(stt, [[0.0,l0],[0.34,pouch],[0.46,pouch],[0.78,ins],[0.9,ins2],[1.0,ins2],[1.3,l0]])
			if stt < 0.34: _magz = clampf((stt-0.12)/0.2,0,1); if stt > 0.1 and _once("m"): _s("reload_mag", -2.0)
			if mg: mg.visible = stt < 0.33 or stt > 0.89
			if stt > 0.89: _magz = 0.0
			_hmag.visible = stt > 0.44 and stt <= 0.89
			_hmag.transform = Transform3D(t.basis.orthonormalized(), _palm(h3, Vector3(0,0.08,0.03)) + t.basis.orthonormalized()*Vector3(0,0.05,0))
			if stt > 0.88 and _once("in"):
				var k: int = mini(DATA.pistol.cap - mag.pistol, res.pistol); var was: int = mag.pistol
				mag.pistol += k; res.pistol -= k; _hud()
				if was > 0: _slide = 0.0
			if stt > 1.32: st = ""
			return [h3, r0]
	return [l0, r0]

func _do_throw(l0: Array) -> Array:
	var I := Transform3D()
	var dn := hpose(I, Vector3(-0.15,-0.33,-0.24), Vector3(0.1,-0.2,-0.95), Vector3(0.4,0.9,0), 0.6, 0.55, 0.6)
	var up := hpose(I, Vector3(-0.19,0.015,-0.30), Vector3(0.12,0.92,0.32), Vector3(0.1,0.3,-0.95), 0.5, 0.45, 0.55)
	var fw := hpose(I, Vector3(-0.05,0.035,-0.60), Vector3(0.15,0.25,-0.95), Vector3(0.1,-0.95,-0.25), 0.12, 0.08, 0.2)
	var en := hpose(I, Vector3(-0.02,-0.20,-0.52), Vector3(0.2,-0.5,-0.85), Vector3(0.1,-0.85,0.3), 0.3, 0.25, 0.3)
	var h := _keys(thr, [[0.0,l0],[0.17,dn],[0.42,up],[0.50,up],[0.61,fw],[0.74,en],[1.02,l0]])
	_cone.visible = thr > 0.15 and thr < 0.57
	_cone.position = _palm(h, Vector3(0.0,0.10,0.05)); _cone.basis = Basis(h[1])*Basis(Vector3.RIGHT, 0.9)
	if thr > 0.57 and not _thrown: _thrown = true; p.spawn_cone()
	if thr > 1.02: thr = -1.0; _cone.visible = false
	return h

func _do_med(l0: Array) -> Array:
	var I := Transform3D()
	var dn := hpose(I, Vector3(-0.12,-0.34,-0.24), Vector3(0.1,-0.2,-0.95), Vector3(0.4,0.9,0), 0.6, 0.55, 0.6)
	var a := hpose(I, Vector3(0.02,-0.11,-0.36), Vector3(0.9,0.25,-0.3), Vector3(0.1,-0.2,0.9), 0.6, 0.55, 0.6)
	var b := hpose(I, Vector3(0.05,-0.17,-0.33), Vector3(0.85,-0.2,-0.4), Vector3(0.1,-0.5,0.85), 0.6, 0.55, 0.6)
	var h := _keys(med, [[0.0,l0],[0.22,dn],[0.45,a],[0.6,b],[0.75,a],[0.9,b],[1.05,a],[1.2,dn],[1.5,l0]])
	_roll_b.visible = med > 0.24 and med < 1.18
	_roll_b.position = _palm(h, Vector3(0,0.09,0.055)); _roll_b.basis = Basis(h[1])*Basis(Vector3.RIGHT, med*7.0)*Basis(Vector3.BACK, PI/2)
	if med > 1.5: med = -1.0
	return h

func _parts():
	match cur:
		"shotgun":
			if gun.shotgun.pump:
				var par: Node3D = gun.shotgun.pump
				par.position = gun.shotgun.pz + Vector3(0,0,-25.0)*_pump
		"rifle":
			var o := Vector3(-0.085*_bolt_z,0,0)
			if gun.rifle.a: gun.rifle.a.position = gun.rifle.a0 + o; gun.rifle.a.rotation = Vector3(-1.2*_bolt_r,0,0)
			if gun.rifle.b: gun.rifle.b.position = gun.rifle.b0 + o
		"pistol":
			if gun.pistol.slide: gun.pistol.slide.position = gun.pistol.s0 + Vector3(-0.026*_slide,0,0)
			if gun.pistol.mag: gun.pistol.mag.position = Vector3(0.0,-0.2*_magz*_magz,0)

var _lz_low := 0.0
func _loza(d: float):
	var a := sin(G.t*0.7)*0.5; var pw := 0.12
	if G.trap and G.trap.has_method("loza_state"):
		var s = G.trap.loza_state()
		if s is Dictionary: a = float(s.get("angle", a)); pw = float(s.get("power", pw))
	a = clampf(a,-1,1) + sin(G.t*17.0)*0.012 + sin(G.t*29.0)*0.008*(1.0+pw*2.0)
	_nang = lerpf(_nang, a, 1.0-exp(-7.0*d))
	_needle.rotation.z = -_nang*deg_to_rad(50.0)
	_lpow = lerpf(_lpow, pw, 1.0-exp(-4.0*d))
	_lph += d*lerpf(0.9, 9.0, _lpow*_lpow)
	var on := fmod(_lph, 1.0) < 0.35
	if G.trap and "tick_at" in G.trap and G.trap.loza_on: on = G.t-G.trap.tick_at < 0.09     # спалахує разом із тіканням
	_lamp_m.emission_energy_multiplier = lerpf(_lamp_m.emission_energy_multiplier, 4.5 if on else 0.05, 0.5)
