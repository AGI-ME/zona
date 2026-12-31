extends RefCounted
# Збирач злитих мешів: квадрати/коробки/циліндри -> один меш на матеріал і клітинку + колізія за поверхнею
class Srf:
	var mat
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array()
	var c := PackedColorArray(); var t := PackedFloat32Array(); var i := PackedInt32Array()
var mats := {}
var srf := {}
var col := {}
var chunk := 48.0
var rng := RandomNumberGenerator.new()

func _s(m: String, p: Vector3) -> Srf:
	var k := m
	if chunk > 0.0: k = "%s|%d|%d" % [m, floori(p.x/chunk), floori(p.z/chunk)]
	var s: Srf = srf.get(k)
	if s == null:
		s = Srf.new(); s.mat = mats[m]; srf[k] = s
	return s

# a низ-ліво, b низ-право, c верх-право, d верх-ліво (дивлячись спереду)
func quad(m: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, cl := Color.WHITE, surf := "", cb = null):
	if m != "":
		var s := _s(m, a)
		var t := (b-a).normalized()
		var n := (b-a).cross(d-a)
		if n.length_squared() < 1e-12: n = (c-a).cross(d-a)
		n = n.normalized()
		if t == Vector3.ZERO: t = (c-d).normalized()
		var bt := n.cross(t)
		var k := s.v.size()
		var low: Color = cl if cb == null else cb
		s.v.append(a); s.v.append(b); s.v.append(c); s.v.append(d)
		s.c.append(low); s.c.append(low); s.c.append(cl); s.c.append(cl)
		for p in [a, b, c, d]:
			s.n.append(n); s.uv.append(Vector2(p.dot(t), -p.dot(bt)))
			s.t.append(t.x); s.t.append(t.y); s.t.append(t.z); s.t.append(1.0)
		s.i.append(k); s.i.append(k+3); s.i.append(k+2); s.i.append(k); s.i.append(k+2); s.i.append(k+1)
	if surf != "":
		if not col.has(surf): col[surf] = [PackedVector3Array()]
		col[surf][0].append_array(PackedVector3Array([a, d, c, a, c, b]))

func box(m: String, xf: Transform3D, sz: Vector3, cl := Color.WHITE, surf := ""):
	var x := xf.basis.x*sz.x*0.5; var y := xf.basis.y*sz.y*0.5; var z := xf.basis.z*sz.z*0.5
	var o := xf.origin
	for f in [[x, y, z], [-x, y, -z], [-z, y, x], [z, y, -x], [x, -z, y], [x, z, -y]]:
		var c: Vector3 = o+f[2]
		quad(m, c-f[0]-f[1], c+f[0]-f[1], c+f[0]+f[1], c-f[0]+f[1], cl, surf)

func bx(m: String, p: Vector3, sz: Vector3, cl := Color.WHITE, surf := "", yaw := 0.0):
	box(m, Transform3D(Basis(Vector3.UP, yaw), p), sz, cl, surf)

func beam(m: String, a: Vector3, b: Vector3, w: float, cl := Color.WHITE, surf := "", h := -1.0):
	var d := b-a
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	var x := d.cross(up).normalized()
	var y := x.cross(d.normalized())
	box(m, Transform3D(Basis(x, y, -d.normalized()), (a+b)*0.5), Vector3(w, w if h < 0 else h, d.length()), cl, surf)

func cyl(m: String, a: Vector3, b: Vector3, r1: float, r2: float, n := 8, cl := Color.WHITE, surf := "", caps := true):
	var d := (b-a).normalized()
	var up := Vector3.FORWARD if absf(d.y) > 0.9 else Vector3.UP
	var x := up.cross(d).normalized(); var z := x.cross(d)
	for i in n:
		var a0 := TAU*i/n; var a1 := TAU*(i+1)/n
		var e0 := x*cos(a0)-z*sin(a0); var e1 := x*cos(a1)-z*sin(a1)
		quad(m, a+e0*r1, a+e1*r1, b+e1*r2, b+e0*r2, cl, surf)
		if caps:
			if r2 > 0.01: quad(m, b+e0*r2, b+e1*r2, b, b, cl, surf)
			if r1 > 0.01: quad(m, a+e1*r1, a+e0*r1, a, a, cl, surf)
	# гладкі нормалі для боків
	if m != "" and n >= 7:
		var s := _s(m, a)
		if s.v.size() < 4: return

static func _sub(sp: Array, y0: float, y1: float) -> Array:
	var r := []
	for s in sp:
		if y1 <= s[0] or y0 >= s[1]: r.append(s); continue
		if y0 > s[0]+0.01: r.append([s[0], y0])
		if y1 < s[1]-0.01: r.append([y1, s[1]])
	return r

# Зруйнована стіна. opens: [u0,u1,y0,y1] прямокутний отвір або [uc,yc,r] пролом. prof: частки висоти вздовж
func wall(a: Vector3, b: Vector3, h: float, th: float, m: String, mb: String, opens := [], prof := [1.0], jag := 0.25, surf := "brick"):
	var L := a.distance_to(b)
	var al := (b-a)/L
	var nn := al.cross(Vector3.UP).normalized()
	var us := []
	var st := 0.32
	var k := int(L/st)
	for i in k+1: us.append(L*i/k)
	for o in opens:
		if o.size() == 4:
			us.append(clampf(o[0], 0, L)); us.append(clampf(o[1], 0, L))
	us.sort()
	var uu := [0.0]
	for u in us:
		if u-uu[-1] > 0.03: uu.append(u)
	uu[-1] = L
	var cols := []
	for i in uu.size()-1:
		var um: float = (uu[i]+uu[i+1])*0.5
		var f: float = prof[0]
		if prof.size() > 1:
			var q := um/L*(prof.size()-1); var qi := mini(int(q), prof.size()-2)
			f = lerpf(prof[qi], prof[qi+1], q-qi)
		var top := h*f
		if f < 0.995: top = snappedf(top + rng.randf_range(-jag, jag), 0.075)
		top = clampf(top, 0.0, h)
		var sp := []
		if top > 0.05: sp = [[0.0, top]]
		for o in opens:
			if o.size() == 4:
				if um > o[0] and um < o[1]: sp = _sub(sp, o[2], o[3])
			else:
				var dx: float = (um-o[0])/o[2]
				if absf(dx) < 1.0:
					var r: float = o[2]*sqrt(1.0-dx*dx)
					sp = _sub(sp, snappedf(o[1]-r+rng.randf_range(-.15, .15), .075), snappedf(o[1]+r+rng.randf_range(-.15, .15), .075))
		cols.append(sp)
	var hf := nn*th*0.5
	for i in cols.size():
		var p0: Vector3 = a+al*uu[i]; var p1: Vector3 = a+al*uu[i+1]
		var y := Vector3.UP
		for s in cols[i]:
			var lo: float = s[0]; var hi: float = s[1]
			var dn := -0.25 if lo <= 0.0 else lo
			quad(m, p0+hf+y*dn, p1+hf+y*dn, p1+hf+y*hi, p0+hf+y*hi, Color.WHITE, surf)
			quad(mb, p1-hf+y*dn, p0-hf+y*dn, p0-hf+y*hi, p1-hf+y*hi, Color.WHITE, surf)
			quad(m, p0+hf+y*hi, p1+hf+y*hi, p1-hf+y*hi, p0-hf+y*hi, Color(.8, .8, .8), surf)
			if lo > 0.0: quad(m, p0-hf+y*lo, p1-hf+y*lo, p1+hf+y*lo, p0+hf+y*lo, Color(.6, .6, .6), surf)
			for side in 2:
				var nb: Array = []
				if side == 0 and i > 0: nb = cols[i-1]
				if side == 1 and i < cols.size()-1: nb = cols[i+1]
				var rest := [[lo, hi]]
				for q in nb: rest = _sub(rest, q[0], q[1])
				for q in rest:
					var q0: float = -0.25 if q[0] <= 0.0 else q[0]
					if side == 0: quad(m, p0-hf+y*q0, p0+hf+y*q0, p0+hf+y*q[1], p0-hf+y*q[1], Color(.85, .85, .85), surf)
					else: quad(m, p1+hf+y*q0, p1-hf+y*q0, p1-hf+y*q[1], p1+hf+y*q[1], Color(.85, .85, .85), surf)

func mesh() -> ArrayMesh:
	var am := ArrayMesh.new()
	for k in srf: _add(am, srf[k])
	return am

func _add(am: ArrayMesh, s: Srf):
	var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = s.v; ar[Mesh.ARRAY_NORMAL] = s.n; ar[Mesh.ARRAY_TEX_UV] = s.uv
	ar[Mesh.ARRAY_COLOR] = s.c; ar[Mesh.ARRAY_TANGENT] = s.t; ar[Mesh.ARRAY_INDEX] = s.i
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	am.surface_set_material(am.get_surface_count()-1, s.mat)

func commit(parent: Node3D, noshadow := []):
	for k in srf:
		var am := ArrayMesh.new(); _add(am, srf[k])
		var mi := MeshInstance3D.new(); mi.mesh = am
		var nm: String = k.split("|")[0]
		mi.name = "M_"+nm+str(parent.get_child_count())
		# дрібне в тумані не видно: далекі клітинки не малюємо (високі щогли лишаємо)
		var tall: bool = am.get_aabb().size.y > 10.0
		mi.visibility_range_end = 150.0 if tall else (104.0 if nm in ["rust", "plank", "paint", "cage", "gmetal", "glass", "dark", "wood"] else 122.0)
		if nm in noshadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if nm == "shadow": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		parent.add_child(mi)
	commit_col(parent)

func commit_col(parent: Node3D, xf := Transform3D.IDENTITY):
	for s in col:
		var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0
		b.set_meta("surf", s); b.transform = xf
		var sh := ConcavePolygonShape3D.new(); sh.set_faces(col[s][0]); sh.backface_collision = false
		var cs := CollisionShape3D.new(); cs.shape = sh; b.add_child(cs)
		parent.add_child(b)
