extends Node3D
# Земля, дорога, руїни, місто-тло, реквізит
const Kit := preload("res://src/world_kit.gd")
const House := preload("res://src/world_house.gd")
const MD := "res://assets/models/%s/%s.gltf"
const PR := "res://assets/people_creatures_props/%s.glb"
var cover_points: Array[Vector3] = []
var flank_points: Array[Vector3] = []
var player_cover: Array[Vector3] = [] # укриття на боці гравця (x < 24)
var K
var rng := RandomNumberGenerator.new()
var ntex: ImageTexture
var nimg: Image
var gmat: ShaderMaterial
var bricks := []; var chunks := []; var reeds := []
var bodies := {}

func _tk(n: String):
	if G.game and G.game.args.has("moment"): print("  world %s %d ms" % [n, Time.get_ticks_msec()-_t0])
	_t0 = Time.get_ticks_msec()
var _t0 := 0

func build():
	_t0 = Time.get_ticks_msec()
	rng.seed = 4711
	K = Kit.new(); K.rng.seed = 99
	_noise(); _mats(); _tk("mats")
	_ground(); _tk("ground")
	await get_tree().process_frame
	_road_props(); _trap_street(); _yard(); _meadow(); _tk("props")
	await get_tree().process_frame
	_ruins(); _tk("ruins")
	_town_props(); _tk("town")
	await get_tree().process_frame
	K.commit(self, ["wire", "glass", "cage", "dark", "paint", "rust"])
	_tk("commit"); _multi(); _tk("multi")
	await get_tree().process_frame
	House.new().build(self); _tk("houses")

func enter(_m: int, _jumped: bool): pass

func _noise():
	var n := FastNoiseLite.new(); n.seed = 5; n.frequency = 0.018; n.fractal_octaves = 4
	nimg = n.get_seamless_image(256, 256)
	nimg.convert(Image.FORMAT_L8); nimg.generate_mipmaps()
	ntex = ImageTexture.create_from_image(nimg)

func wmat(tex: String, tile: float, tint := Color.WHITE, streak := .6, rust := 0.0, damp := .8, wet := .35, metal := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://src/world_wall.gdshader")
	var d := "res://assets/textures/%s/" % tex
	m.set_shader_parameter("tc", load(d+"color.jpg")); m.set_shader_parameter("tn", load(d+"normal.jpg"))
	m.set_shader_parameter("ta", load(d+"arm.jpg")); m.set_shader_parameter("tz", ntex)
	for q in [["s", 1.0/tile], ["tint", tint], ["streak", streak], ["rust", rust], ["damp", damp], ["wet", wet], ["metal", metal]]:
		m.set_shader_parameter(q[0], q[1])
	return m

func smat(c: Color, r := .8, me := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; m.metallic = me
	m.vertex_color_use_as_albedo = true
	return m

func _mats():
	var M: Dictionary = K.mats
	M["brick"] = wmat("brick_4", 1.7, Color(.82, .76, .70), .5, 0.0, .8)
	M["brick"].set_shader_parameter("sat", .62)
	M["conc"] = wmat("cracked_concrete_wall", 2.6, Color(.80, .77, .71), .45, .2, .6)
	M["conc2"] = wmat("concrete_wall_008", 2.4, Color(.80, .77, .71), .45, .25, .6)
	M["conc2"].set_shader_parameter("sat", .45); M["conc"].set_shader_parameter("sat", .7)
	M["dirtc"] = wmat("dirty_concrete", 1.8, Color(.80, .77, .71), .35, .1, .55)
	M["plaster"] = wmat("painted_plaster_wall", 2.2, Color(.74, .72, .64), .45, .1, .9)
	M["iron"] = wmat("corrugated_iron", 2.0, Color(.72, .70, .68), .5, .8, .5, .4, .7)
	M["gmetal"] = wmat("green_metal_rust", 1.8, Color(.75, .78, .72), .6, .6, .7, .4, .4)
	M["rust"] = wmat("green_metal_rust", 0.9, Color(.42, .27, .19), .5, .9, .4, .3, .3)
	M["wood"] = wmat("bark_brown_02", 1.1, Color(1.0, .92, .82)*1.7, .3, 0.0, .8, .4)
	M["plank"] = wmat("bark_brown_02", 2.6, Color(1.0, .92, .82)*1.9, .4, 0.0, .8, .4)
	M["dark"] = smat(Color(.02, .021, .02), .9)
	M["wire"] = smat(Color(.03, .03, .03), .7)
	M["shadow"] = smat(Color.BLACK)
	M["glass"] = smat(Color(1, 1, 1), .08)
	M["paint"] = smat(Color(1, 1, 1), .55)
	# сітка-рабиця
	var im := Image.create(64, 64, true, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var a: float = absf(fposmod(x+y, 64.0)-32.0); var b: float = absf(fposmod(x-y, 64.0)-32.0)
			var d: float = minf(a, b)
			var al := clampf(1.0-(d-2.6)/1.4, 0, 1)
			im.set_pixel(x, y, Color(.30+.1*(4-d)/4, .26, .22, al))
	im.generate_mipmaps()
	var c := StandardMaterial3D.new(); c.albedo_texture = ImageTexture.create_from_image(im)
	c.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; c.cull_mode = BaseMaterial3D.CULL_DISABLED
	c.uv1_scale = Vector3(9, 9, 1); c.roughness = .6; c.metallic = .3; c.vertex_color_use_as_albedo = true
	c.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	M["cage"] = c

# ---------- земля
func _axis(r: float, out: float, st: float, so: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	var x := -out
	while x < -r-0.01: a.append(x); x += so
	x = -r
	while x < r-0.01: a.append(x); x += st
	x = r
	while x <= out: a.append(x); x += so
	return a

func _ground():
	var xs := _axis(68, 188, 2.0, 7.5); var zs := _axis(98, 218, 2.0, 7.5)
	var nx := xs.size(); var nz := zs.size()
	var hs := PackedFloat32Array(); hs.resize(nx*nz)
	for j in nz:
		for i in nx: hs[j*nx+i] = G.h(xs[i], zs[j])
	gmat = ShaderMaterial.new(); gmat.shader = load("res://src/world_ground.gdshader"); gmat.render_priority = 100   # після трави й стін: закрите не малюється
	var T := "res://assets/textures/%s/%s.jpg"
	for q in [["c_forest", "forest_ground_04", "color"], ["c_leaf", "forest_leaves_02", "color"], ["c_mud", "brown_mud_leaves_01", "color"], ["c_road", "asphalt_02", "color"], ["n_forest", "forest_ground_04", "normal"], ["n_mud", "brown_mud_leaves_01", "normal"], ["n_road", "asphalt_02", "normal"]]:
		gmat.set_shader_parameter(q[0], load(T % [q[1], q[2]]))
	gmat.set_shader_parameter("tz", ntex)
	var faces := PackedVector3Array()
	# плитки меша, щоб працювало відсікання
	var stx := 28; var stz := 36
	var j0 := 0
	while j0 < nz-1:
		var j1 := mini(j0+stz, nz-1); var i0 := 0
		while i0 < nx-1:
			var i1 := mini(i0+stx, nx-1)
			var v := PackedVector3Array(); var n := PackedVector3Array(); var t := PackedFloat32Array(); var uv := PackedVector2Array(); var id := PackedInt32Array()
			var w := i1-i0+1
			for j in range(j0, j1+1):
				for i in range(i0, i1+1):
					var x := xs[i]; var z := zs[j]
					v.append(Vector3(x, hs[j*nx+i], z)); uv.append(Vector2(x, z))
					n.append(Vector3(G.h(x-.5, z)-G.h(x+.5, z), 1.0, G.h(x, z-.5)-G.h(x, z+.5)).normalized())
					t.append(1); t.append(0); t.append(0); t.append(1)
			for j in j1-j0:
				for i in i1-i0:
					var a := j*w+i; var b := a+1; var c := a+w+1; var d := a+w
					id.append_array([a, b, c, a, c, d])
					faces.append_array(PackedVector3Array([v[a], v[b], v[c], v[a], v[c], v[d]]))
			var ar := []; ar.resize(Mesh.ARRAY_MAX)
			ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = n; ar[Mesh.ARRAY_TANGENT] = t; ar[Mesh.ARRAY_TEX_UV] = uv; ar[Mesh.ARRAY_INDEX] = id
			var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); am.surface_set_material(0, gmat)
			var mi := MeshInstance3D.new(); mi.mesh = am; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = "Ground"
			add_child(mi)
			i0 = i1
		j0 = j1
	var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0; b.set_meta("surf", "mud"); b.name = "GroundBody"
	var sh := ConcavePolygonShape3D.new(); sh.set_faces(faces); var cs := CollisionShape3D.new(); cs.shape = sh; b.add_child(cs); add_child(b)
	# тверда дорога (для звуку кроків і куль)
	var rf := PackedVector3Array()
	for r in [[-2.9, 2.9, -96.0, 96.0], [3.0, 60.0, -27.4, -22.6], [-20.0, -3.0, -27.4, -22.6]]:
		var x0: float = r[0]
		while x0 < r[1]-.01:
			var x1: float = minf(x0+2.9, r[1]); var z0: float = r[2]
			while z0 < r[3]-.01:
				var z1: float = minf(z0+2.4, r[3])
				var q := [Vector3(x0, G.h(x0, z0)+.012, z0), Vector3(x1, G.h(x1, z0)+.012, z0), Vector3(x1, G.h(x1, z1)+.012, z1), Vector3(x0, G.h(x0, z1)+.012, z1)]
				rf.append_array(PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]]))
				z0 = z1
			x0 = x1
	K.col["concrete"] = [rf]

func surf_at(p: Vector3) -> String:
	if puddle_at(p.x, p.z): return "water"
	if absf(p.x) < 3.0 or (absf(p.z+25.0) < 2.5 and p.x > -20 and p.x < 60): return "concrete"
	if p.x < -27 and p.z > 2 and p.z < 42: return "grass"
	return "mud"

func _ns(u: float, v: float) -> float:
	var x := fposmod(u, 1.0)*256.0-.5; var y := fposmod(v, 1.0)*256.0-.5
	var xi := floori(x); var yi := floori(y); var fx := x-xi; var fy := y-yi
	var a := nimg.get_pixel(posmod(xi, 256), posmod(yi, 256)).r; var b := nimg.get_pixel(posmod(xi+1, 256), posmod(yi, 256)).r
	var c := nimg.get_pixel(posmod(xi, 256), posmod(yi+1, 256)).r; var d := nimg.get_pixel(posmod(xi+1, 256), posmod(yi+1, 256)).r
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)

func puddle_at(x: float, z: float) -> bool:
	# та сама формула, що в шейдері землі
	var n1 := _ns(x*.0117, z*.0117); var n2 := _ns(x*.053+.37, z*.053+.11); var n3 := _ns(x*.27+.13, z*.27+.71)
	var meadow := smoothstep(-4.0, 4.0, minf(minf(x+62, -27-x), minf(z-2, 42-z)))
	var ruins := smoothstep(-2.5, 2.5, minf(minf(x-21, 58-x), minf(z+19, 18-z)))
	var yard := smoothstep(7.5, 4.0, Vector2(x+14, z-26).length()+(n2-.5)*3.0)
	var road := 1.0 if absf(x) < 3.0 or (absf(z+25.0) < 2.5 and x > -20 and x < 60) else 0.0
	var th := .715-meadow*.135-ruins*.05-road*.03-smoothstep(1.2, 0.0, absf(absf(x)-2.3))*.075+yard*.12
	return n2*.72+n3*.13+n1*.15 > th+.01

# ---------- помічники
func gy(x: float, z: float, y := 0.0) -> Vector3: return Vector3(x, G.h(x, z)+y, z)

func body(sz: Vector3, xf: Transform3D, surf: String):
	if not bodies.has(surf):
		var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0; b.set_meta("surf", surf); add_child(b); bodies[surf] = b
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = sz; c.shape = s; c.transform = xf
	bodies[surf].add_child(c)

func prop(path: String, pos: Vector3, yaw := 0.0, sc := 1.0, vis := 60.0, sz := Vector3.ZERO, surf := "metal", shadow := true, tilt := Vector3.ZERO) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var n: Node3D = G.model(path)
	var b := Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(yaw), deg_to_rad(tilt.z)))
	n.transform = Transform3D(b.scaled(Vector3.ONE*sc), pos)
	add_child(n)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		m.lod_bias = .45
		if vis > 0: m.visibility_range_end = vis
		if not shadow: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if sz != Vector3.ZERO: body(sz, Transform3D(b, pos+b*Vector3(0, sz.y*.5, 0)), surf)
	return n

func car(x: float, z: float, yaw: float):
	var n := prop(MD % ["covered_car", "covered_car"], gy(x, z), yaw, 1.0, 90.0)
	if n:
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var o = m.mesh.surface_get_material(0)
			if not _bm_cache.has(o):
				var d = o.duplicate(); d.albedo_color = Color(1.42, 1.36, 1.24); d.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED; d.metallic = 0.0; d.metallic_specular = 0.3; _bm_cache[o] = d   # брудний темний брезент
			m.material_override = _bm_cache[o]
			if m.mesh.get_aabb().size.z < 1.2: m.visibility_range_end = 40.0; m.lod_bias = .2; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # колеса
	var b := Basis(Vector3.UP, deg_to_rad(yaw)); var p := gy(x, z)
	body(Vector3(1.75, .85, 4.3), Transform3D(b, p+Vector3(0, .45, 0)), "metal")
	body(Vector3(1.45, .55, 2.2), Transform3D(b, p+b*Vector3(0, 1.1, 0)), "metal")

var _bm_cache := {}
func grime(n: Node3D, k: String, tint: Color, sat: float, rust: float):
	# бруд та іржа поверх рідної текстури моделі
	if not n: return
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var key := k+m.name
		if not _bm_cache.has(key):
			var o = m.mesh.surface_get_material(0)
			if not (o is BaseMaterial3D) or not o.albedo_texture: continue
			var w := ShaderMaterial.new(); w.shader = load("res://src/world_wall.gdshader")
			w.set_shader_parameter("tc", o.albedo_texture); w.set_shader_parameter("tn", o.normal_texture)
			w.set_shader_parameter("ta", o.roughness_texture); w.set_shader_parameter("tz", ntex)
			for q in [["s", 1.0], ["tint", tint], ["sat", sat], ["streak", .5], ["rust", rust], ["damp", .5], ["wet", .4], ["metal", .3], ["ns", 6.0]]: w.set_shader_parameter(q[0], q[1])
			_bm_cache[key] = w
		m.material_override = _bm_cache[key]

func barrel(x: float, z: float, k := 0, lying := false):
	var nm: String = ["Barrel_01", "barrel_03"][k % 2]
	var n: Node3D
	if lying:
		n = prop(MD % [nm, nm], gy(x, z, .3), rng.randf()*360, 1.0, 55.0, Vector3.ZERO, "metal", true, Vector3(90, 0, 0))
		body(Vector3(.8, .55, .8), Transform3D(Basis(), gy(x, z, .28)), "metal")
	else: n = prop(MD % [nm, nm], gy(x, z, -.02), rng.randf()*360, 1.0, 55.0, Vector3(.52, .9, .52), "metal")
	grime(n, nm, [Color(.40, .44, .42), Color(.46, .34, .28)][k % 2], .38, 1.0)

func tyre(x: float, z: float, y := .08, flat := true):
	prop(MD % ["old_tyre", "old_tyre"], gy(x, z, y if flat else .29), rng.randf()*360, 1.0, 40.0, Vector3.ZERO, "mud", false, Vector3(90, 0, 0) if flat else Vector3(8, 0, 0))

func crate(x: float, z: float, y := 0.0, yaw := 0.0, sc := 1.0):
	prop(MD % ["wooden_crate_01", "wooden_crate_01"], gy(x, z, y), yaw, sc, 40.0, Vector3(.82, .34, .4)*sc, "wood")

# бетонний блок-відбійник власним профілем
func barrier(x: float, z: float, yaw: float, L := 2.0, tilt := 0.0):
	var b := Basis(Vector3.UP, deg_to_rad(yaw))*Basis(Vector3.RIGHT, deg_to_rad(tilt))
	var o := gy(x, z, -.03)
	var pr := [Vector2(.30, 0), Vector2(.30, .12), Vector2(.14, .36), Vector2(.10, .85), Vector2(-.10, .85), Vector2(-.14, .36), Vector2(-.30, .12), Vector2(-.30, 0)]
	var c := Color.WHITE*rng.randf_range(.82, 1.05); c.a = 1
	for i in pr.size()-1:
		var p: Vector2 = pr[i]; var q: Vector2 = pr[i+1]
		K.quad("dirtc", o+b*Vector3(L*.5, p.y, -p.x)*1.0, o+b*Vector3(-L*.5, p.y, -p.x), o+b*Vector3(-L*.5, q.y, -q.x), o+b*Vector3(L*.5, q.y, -q.x), c, "concrete")
	for s in [1.0, -1.0]:
		for i in 3:
			var p0: Vector2 = pr[i]; var p1: Vector2 = pr[i+1]
			K.quad("dirtc", o+b*Vector3(L*.5*s, p0.y, p0.x*s), o+b*Vector3(L*.5*s, p0.y, -p0.x*s), o+b*Vector3(L*.5*s, p1.y, -p1.x*s), o+b*Vector3(L*.5*s, p1.y, p1.x*s), c, "concrete")

func fence(a: Vector2, b: Vector2, h := 2.0, holes := []):
	var L := a.distance_to(b); var n := maxi(1, int(round(L/2.5)))
	for i in n+1:
		var p := a.lerp(b, float(i)/n)
		var lean := Vector3(rng.randf_range(-.06, .06), 0, rng.randf_range(-.06, .06))
		var g := gy(p.x, p.y)
		K.cyl("rust", g-Vector3(0, .3, 0), g+Vector3(0, h+.1, 0)+lean, .035, .035, 6)
		if i < n and not (i in holes):
			var q := a.lerp(b, float(i+1)/n); var g2 := gy(q.x, q.y)
			var sag := rng.randf_range(0, .12)
			var u := Vector3.UP
			K.quad("cage", g+u*.03, g2+u*.03, g2+u*(h-sag*.3), g+u*(h-sag), Color(1, 1, 1)*rng.randf_range(.7, 1.0)+Color(0, 0, 0, 1))
			K.beam("rust", g+u*h, g2+u*h, .03)
			K.beam("rust", g+u*.06, g2+u*.06, .015)
			var d := q-p
			body(Vector3(d.length(), h, .06), Transform3D(Basis(Vector3.UP, -atan2(d.y, d.x)), (g+g2)*.5+u*h*.5), "metal")

func wires(a: Vector3, b: Vector3, sag := .9, w := .022):
	var prev := a
	for i in range(1, 9):
		var t := i/8.0
		var p := a.lerp(b, t)-Vector3(0, sag*4.0*t*(1.0-t), 0)
		var d := (p-prev).normalized(); var s := d.cross(Vector3.UP).normalized()*w; var u := Vector3.UP*w
		K.quad("wire", prev-u, p-u, p+u, prev+u); K.quad("wire", p-u, prev-u, prev+u, p+u)
		K.quad("wire", prev+s, p+s, p-s, prev-s); K.quad("wire", p+s, prev+s, prev-s, p-s)
		prev = p

func pole(x: float, z: float, lamp := false, yaw := 0.0) -> Array:
	var g := gy(x, z); var h := 8.2
	var top := g+Vector3(rng.randf_range(-.12, .12), h, rng.randf_range(-.12, .12))
	if lamp:
		K.cyl("conc2", g-Vector3(0, .4, 0), top, .15, .085, 8, Color.WHITE)
		var b := Basis(Vector3.UP, yaw); var e := top+b*Vector3(1.6, .55, 0)
		K.cyl("rust", top-Vector3(0, .3, 0), top+b*Vector3(.5, .4, 0), .035, .035, 6); K.cyl("rust", top+b*Vector3(.5, .4, 0), e, .035, .03, 6)
		K.beam("gmetal", e-b*Vector3(.05, .03, 0), e+b*Vector3(.55, .02, 0), .2, Color(.7, .7, .7), "", .11)
	else:
		K.cyl("wood", g-Vector3(0, .4, 0), top, .15, .10, 8, Color(.9, .88, .85))
		K.cyl("conc2", g-Vector3(0, .4, 0)+Vector3(.2, 0, 0), g+Vector3(.17, 2.1, 0), .1, .09, 6)
	body(Vector3(.3, 4, .3), Transform3D(Basis(), g+Vector3(0, 2, 0)), "concrete" if lamp else "wood")
	var out := []
	K.beam("wood" if not lamp else "rust", top+Vector3(-.8, -.35, 0), top+Vector3(.8, -.35, 0), .09)
	for dx in [-.7, 0.0, .7]:
		var q := top+Vector3(dx, -.3 if dx != 0 else .02, 0)
		K.cyl("paint", q, q+Vector3(0, .14, 0), .045, .03, 6, Color(.35, .33, .28))
		out.append(q+Vector3(0, .13, 0))
	return out

# купа уламків: пагорб + цеглини + шматки бетону
func rubble(x: float, z: float, r: float, h: float, brick := true, dens := 1.0):
	var o := gy(x, z); var n := 12; var rn := 4
	var m := "brick" if brick else "dirtc"
	var ring := []
	for j in rn+1:
		var row := []
		var f := float(j)/rn
		for i in n:
			var a := TAU*i/n; var rr := r*f*(1.0+rng.randf_range(-.16, .16))
			var y := h*pow(1.0-f, 1.25)*rng.randf_range(.8, 1.15)
			if j == rn: y = -.12
			row.append(o+Vector3(cos(a)*rr, y if j > 0 else h, sin(a)*rr))
		ring.append(row)
	for j in rn:
		for i in n:
			var i2 := (i+1) % n
			var sh := Color.WHITE*rng.randf_range(.55, .85); sh.a = 1
			K.quad("dirtc", ring[j+1][i2], ring[j+1][i], ring[j][i], ring[j][i2], sh, "concrete")
	for k in int(34*r*dens):
		var a := rng.randf()*TAU; var f := pow(rng.randf(), .7)*1.35
		var p := Vector3(x+cos(a)*r*f, 0, z+sin(a)*r*f)
		var y := h*pow(maxf(0.0, 1.0-f), 1.25)+.03
		var b := Basis.from_euler(Vector3(rng.randf_range(-.6, .6), rng.randf()*TAU, rng.randf_range(-.6, .6)))
		var c := Color.WHITE*rng.randf_range(.5, 1.0); c.a = 1
		if rng.randf() < (.72 if brick else .25): bricks.append([Transform3D(b, p+Vector3(0, G.h(p.x, p.z)+y, 0)), c])
		else:
			var s := rng.randf_range(.10, .42)
			chunks.append([Transform3D(b.scaled(Vector3(s*rng.randf_range(.7, 1.6), s*.6, s)), p+Vector3(0, G.h(p.x, p.z)+y, 0)), c])

func scatter(x0: float, z0: float, x1: float, z1: float, n: int):
	for k in n:
		var x := rng.randf_range(x0, x1); var z := rng.randf_range(z0, z1)
		var b := Basis.from_euler(Vector3(rng.randf_range(-.2, .2), rng.randf()*TAU, rng.randf_range(-.2, .2)))
		var c := Color.WHITE*rng.randf_range(.45, .95); c.a = 1
		if rng.randf() < .6: bricks.append([Transform3D(b, gy(x, z, .02)), c])
		else:
			var s := rng.randf_range(.06, .24)
			chunks.append([Transform3D(b.scaled(Vector3(s*1.3, s*.6, s)), gy(x, z, .01)), c])

func rebar(p: Vector3, dir: Vector3, n := 5, spread := .5, L := .8):
	for i in n:
		var a := p+Vector3(rng.randf_range(-1, 1)*spread, rng.randf_range(-.05, .05), rng.randf_range(-1, 1)*spread)
		var m := a+(dir+Vector3(rng.randf_range(-.3, .3), rng.randf_range(-.2, .2), rng.randf_range(-.3, .3)))*L*.55
		var e := m+(dir+Vector3(rng.randf_range(-.6, .6), rng.randf_range(-.8, .3), rng.randf_range(-.6, .6)))*L*.55
		K.beam("rust", a, m, .016); K.beam("rust", m, e, .016)

func _multi():
	var bmt := wmat("brick_4", .9, Color(.85, .76, .70), 0.0, 0.0, 0.0); bmt.set_shader_parameter("sat", .55)
	_mm(bricks, _bm(Vector3(.25, .065, .12), 0.0), bmt, 45.0)
	var gc := []
	for c in chunks: gc.append(c)
	_mm(gc, _bm(Vector3.ONE, .28), wmat("dirty_concrete", .8, Color(.85, .84, .8), 0.0, 0.0, 0.0), 50.0)
	if not reeds.is_empty():
		var rm := smat(Color(1, 1, 1), .9); rm.cull_mode = BaseMaterial3D.CULL_DISABLED; rm.vertex_color_is_srgb = true
		_mm(reeds, _reed(), rm, 60.0)

func _bm(s: Vector3, jit: float) -> ArrayMesh:
	var k = Kit.new(); k.chunk = 0.0; k.mats["a"] = null
	var r := RandomNumberGenerator.new(); r.seed = 3
	var p := []
	for i in 8:
		var v := Vector3(-.5 if i & 1 else .5, -.5 if i & 2 else .5, -.5 if i & 4 else .5)
		p.append((v+Vector3(r.randf_range(-jit, jit), r.randf_range(-jit, jit), r.randf_range(-jit, jit)))*s)
	# p[0]=+++ 1=-++ 2=+-+ 3=--+ 4=++- 5=-+- 6=+-- 7=---
	for f in [[3, 2, 0, 1], [6, 7, 5, 4], [2, 6, 4, 0], [7, 3, 1, 5], [1, 0, 4, 5], [7, 6, 2, 3]]:
		k.quad("a", p[f[0]], p[f[1]], p[f[2]], p[f[3]])
	return k.mesh()

func _reed() -> ArrayMesh:
	var k = Kit.new(); k.chunk = 0.0; k.mats["a"] = null
	var r := RandomNumberGenerator.new(); r.seed = 8
	for i in 13:
		var a := r.randf()*TAU; var o := Vector3(cos(a), 0, sin(a))*r.randf()*.38
		var h := r.randf_range(1.0, 2.1); var ln := Vector3(r.randf_range(-.3, .3), 0, r.randf_range(-.3, .3))
		var s := Vector3(cos(a+1.2), 0, sin(a+1.2))*.008
		var c := Color(.50, .43, .27).lerp(Color(.34, .35, .19), r.randf())
		var m := o+ln*.3+Vector3(0, h*.55, 0); var t := o+ln+Vector3(0, h, 0)
		k.quad("a", o-s, o+s, m+s, m-s, c, "", c*.35); k.quad("a", m-s, m+s, t+s*.25, t-s*.25, c)
		if i % 4 == 0:
			var q := t-Vector3(0, .02, 0); var sw := s*1.7
			for e in 2:
				k.quad("a", q-sw, q+sw, q+sw+Vector3(0, .17, 0), q-sw+Vector3(0, .17, 0), Color(.26, .17, .10)); sw = Vector3(-sw.z, 0, sw.x)
	return k.mesh()

func _mm(list: Array, mesh: Mesh, mat: Material, vis: float):
	# ділимо на клітинки 24 м заради відсікання
	var cells := {}
	for e in list:
		var o: Vector3 = e[0].origin; var k := Vector2i(floori(o.x/24.0), floori(o.z/24.0))
		if not cells.has(k): cells[k] = []
		cells[k].append(e)
	for k in cells:
		var l: Array = cells[k]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = l.size()
		var ctr := Vector3((k.x+.5)*24.0, 0, (k.y+.5)*24.0)
		for i in l.size():
			mm.set_instance_transform(i, Transform3D(l[i][0].basis, l[i][0].origin-ctr)); mm.set_instance_color(i, l[i][1])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.position = ctr
		mi.visibility_range_end = vis+12.0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

# ---------- дорога
func _road_props():
	var bs := prop(PR % "bus_shelter", gy(7, 80)+Vector3(0, 0, 7.2), -90.0, 1.0, 0.0)
	if bs:
		for m in bs.find_children("*", "MeshInstance3D", true, false):
			var bm = m.mesh.surface_get_material(0)
			if bm is BaseMaterial3D: bm = bm.duplicate(); bm.albedo_color = Color(.66, .62, .54, bm.albedo_color.a); m.material_override = bm
	body(Vector3(.12, 2.3, 3.3), Transform3D(Basis(), gy(7.85, 80, 1.15)), "metal"); body(Vector3(.5, .5, 2.2), Transform3D(Basis(), gy(7.5, 80, .25)), "metal")
	for q in [78.4, 81.6]: body(Vector3(1.5, 2.3, .1), Transform3D(Basis(), gy(7.2, q, 1.15)), "metal")
	var prev := []
	var z := 92.0
	while z > -96.0:
		var c := pole(-5.6, z)
		if not prev.is_empty():
			for i in 3: wires(prev[i], c[i], rng.randf_range(.6, 1.1))
		prev = c; z -= 27.0
	for q in [70.0, 33.0, 6.0, -34.0, -70.0]: pole(5.2, q, true, PI)
	pole(22, -28.6, true, -PI/2); pole(46, -28.6, true, -PI/2)
	# бордюр рваними шматками
	for s in [-1.0, 1.0]:
		z = 94.0
		while z > -94.0:
			var L := 1.0
			if rng.randf() < .62 and absf(z+25.0) > 4.0:
				var b := Basis.from_euler(Vector3(rng.randf_range(-.03, .03), rng.randf_range(-.05, .05), rng.randf_range(-.12, .12)))
				K.box("dirtc", Transform3D(b, Vector3(s*3.28, rng.randf_range(.0, .05), z)), Vector3(.15, .22, L-.02), Color(.8, .8, .8))
			z -= L
	tyre(4.4, 86); tyre(-4.1, 76); barrel(9.6, 78.2, 0); barrel(9.9, 77.4, 1, true)
	car(-5.2, 71.0, 8)
	# дорожній знак із назвою містечка
	var g := gy(4.6, 73.5)
	K.cyl("rust", g, g+Vector3(-.05, 2.6, 0), .035, .035, 6); K.cyl("rust", g+Vector3(1.5, 0, 0), g+Vector3(1.48, 2.55, 0), .035, .035, 6)
	K.box("paint", Transform3D(Basis(Vector3(0, 0, 1), -.03), g+Vector3(.72, 2.2, .05)), Vector3(1.9, .55, .03), Color(.50, .50, .46), "metal")
	var l := Label3D.new(); l.text = "МОКРИЙ КУТ"; l.font_size = 64; l.pixel_size = .0042; l.modulate = Color(.04, .045, .05, .85); l.outline_size = 0
	l.position = g+Vector3(.72, 2.2, .07); l.rotation.z = -.03; l.shaded = true; l.visibility_range_end = 50; add_child(l)
	l.double_sided = false

func _trap_street():
	# вузьке місце: сітка вздовж дороги, машини й відбійники стискають прохід
	fence(Vector2(-6.4, 35), Vector2(-6.4, 60), 2.1); fence(Vector2(6.4, 35), Vector2(6.4, 60), 2.1, [])
	fence(Vector2(-24, 60.4), Vector2(-6.4, 60), 2.1); fence(Vector2(6.4, 60), Vector2(20, 61), 2.1); fence(Vector2(20, 61), Vector2(20, 76), 2.1)
	car(-5.25, 45.2, 4); car(5.35, 42.6, 176); car(5.3, 52.5, -14)
	barrier(-4.6, 58.4, 62); barrier(4.7, 58.0, -58); barrier(-4.9, 52.6, 86); barrier(-4.8, 50.3, 94); barrier(-5.0, 40.0, 82)
	barrier(5.0, 37.4, 97); barrier(-5.0, 36.6, 100, 2.0); barrier(4.9, 47.6, 84)
	barrel(-5.4, 54.9, 0); barrel(-5.9, 55.6, 1); barrel(5.7, 49.3, 1, true); barrel(-5.5, 48.7, 1)
	tyre(-4.2, 55.5); tyre(-4.25, 55.4, .24); tyre(4.4, 55.6); tyre(5.6, 39.0, 0, false); tyre(-4.6, 38.2)
	crate(5.5, 56.0, 0, 20); crate(5.4, 56.4, 0, 100)

func _yard():
	var c := Vector2(-14, 26)
	# колоди-лави
	for a in [0.4, 2.35, 4.35]:
		var p := c+Vector2(cos(a), sin(a))*2.35; var t := Vector2(-sin(a), cos(a))*1.05
		var g := gy(p.x, p.y, .24)
		K.cyl("wood", g-Vector3(t.x, 0, t.y), g+Vector3(t.x, .02, t.y), .22, .19, 10, Color(.9, .85, .8), "wood")
		for s in [-.7, .7]: K.cyl("wood", gy(p.x+t.x*s, p.y+t.y*s, -.1), gy(p.x+t.x*s, p.y+t.y*s, .1), .15, .15, 7, Color(.6, .6, .6))
	# навіс
	var o := Vector3(-16.5, 0, 32.4)
	for q in [Vector3(-2.6, 2.45, -1.4), Vector3(2.6, 2.4, -1.4), Vector3(-2.6, 2.95, 1.4), Vector3(2.6, 2.9, 1.4)]:
		var p := o+Vector3(q.x, G.h(o.x+q.x, o.z+q.z), q.z)
		K.cyl("wood", p-Vector3(0, .3, 0), p+Vector3(0, q.y, 0), .08, .07, 7, Color.WHITE, "wood")
	K.beam("wood", o+Vector3(-2.9, 2.45, -1.4), o+Vector3(2.9, 2.42, -1.4), .1); K.beam("wood", o+Vector3(-2.9, 2.95, 1.4), o+Vector3(2.9, 2.92, 1.4), .1)
	for i in 5:
		var x := -2.65+i*1.32
		K.box("iron", Transform3D(Basis(Vector3.RIGHT, -.18+rng.randf_range(-.015, .015)), o+Vector3(x, 2.78+rng.randf_range(0, .03), 0)), Vector3(1.38, .02, 3.6), Color.WHITE*rng.randf_range(.7, 1.0)+Color(0, 0, 0, 1), "metal")
	for i in 7: K.box("plank", Transform3D(Basis(Vector3.UP, 0)*Basis(Vector3.RIGHT, rng.randf_range(-.02, .02)), o+Vector3(rng.randf_range(-.06, .06), .28+i*.3, 1.45)), Vector3(5.2, .27, .03), Color.WHITE*rng.randf_range(.6, 1.0)+Color(0, 0, 0, 1), "wood")
	# дрова
	for i in 26:
		var r := i/7; var x := o.x+.5+(i % 7)*.23+(.11 if r % 2 else 0.0)
		var p := Vector3(x, .12+r*.19+G.h(x, o.z+.7), o.z+.75)
		K.cyl("wood", p-Vector3(0, 0, .32), p+Vector3(rng.randf_range(-.02, .02), 0, .32), .1, .1, 7, Color.WHITE*rng.randf_range(.7, 1.2)+Color(0, 0, 0, 1), "wood")
	prop(MD % ["barrel_stove", "barrel_stove"], gy(-18.4, 24.2), 60, 1.0, 45.0, Vector3(.55, .85, .55))
	var s := gy(-18.4, 24.2)
	K.cyl("rust", s+Vector3(.0, .8, 0), s+Vector3(0.02, 2.3, 0), .06, .06, 8)
	crate(-18.0, 31.6, 0, 12, 1.2); crate(-18.05, 31.65, .42, 24, 1.1); crate(-17.0, 31.5, 0, -8, 1.2); crate(-11.0, 29.3, 0, 40, 1.1)
	barrel(-19.0, 28.6, 1); barrel(-19.5, 29.2, 0); tyre(-10.6, 30.3); tyre(-10.55, 30.35, .24)
	prop(MD % ["SchoolChair_01", "SchoolChair_01"], gy(-17.4, 26.8), 105, 1.0, 40.0)

func _meadow():
	# очерет купами біля води
	for k in 60:
		var cx := rng.randf_range(-60, -28); var cz := rng.randf_range(5, 40)
		if absf(cz-22) < 2.6 and cx > -44: continue
		var ok := true
		for q in [Vector2(-52, 12), Vector2(-46, 33), Vector2(-56, 26), Vector2(-38, 8)]:
			if q.distance_to(Vector2(cx, cz)) < 2.6: ok = false
		if not ok: continue
		var r := rng.randf_range(.8, 2.4)
		for i in int(r*5):
			var a := rng.randf()*TAU; var d := sqrt(rng.randf())*r
			var x := cx+cos(a)*d*1.5; var z := cz+sin(a)*d
			var s := rng.randf_range(.65, 1.15)
			var c := Color.WHITE*rng.randf_range(.65, 1.1); c.a = 1
			reeds.append([Transform3D(Basis(Vector3.UP, rng.randf()*TAU).scaled(Vector3(s, s*rng.randf_range(.8, 1.1), s)), gy(x, z, -.05)), c])
	# гойдалка
	var g := gy(-35, 15.5)
	for sx in [-1.5, 1.5]:
		K.cyl("rust", g+Vector3(sx, -.2, -.9), g+Vector3(sx*.93, 2.3, 0), .04, .04, 7, Color.WHITE, "metal"); K.cyl("rust", g+Vector3(sx, -.2, .9), g+Vector3(sx*.93, 2.3, 0), .04, .04, 7, Color.WHITE, "metal")
	K.cyl("rust", g+Vector3(-1.5, 2.3, 0), g+Vector3(1.5, 2.28, 0), .045, .045, 7, Color.WHITE, "metal")
	for q in [[-.75, .45, 0.0], [.45, .52, .35]]:
		for dx in [-.2, .2]: K.beam("rust", g+Vector3(q[0]+dx, 2.28, 0), g+Vector3(q[0]+dx+q[2]*.3, q[1], q[2]*.5), .014)
	K.box("plank", Transform3D(Basis(Vector3(0, 0, 1), .1), g+Vector3(-.75, .45, 0)), Vector3(.5, .035, .22), Color(.8, .8, .8))
	K.box("plank", Transform3D(Basis(Vector3(0, 0, 1), 1.1), g+Vector3(.55, .48, .17)), Vector3(.5, .035, .22), Color(.7, .7, .7))
	# іржава гірка
	g = gy(-41, 28)
	for sz in [-.3, .3]:
		K.beam("rust", g+Vector3(0, -.2, sz), g+Vector3(.25, 2.0, sz), .06, Color.WHITE, "metal"); K.beam("rust", g+Vector3(1.0, -.2, sz), g+Vector3(1.0, 2.0, sz), .06, Color.WHITE, "metal")
		K.beam("rust", g+Vector3(.25, 2.0, sz), g+Vector3(.3, 2.8, sz), .035); K.beam("rust", g+Vector3(1.0, 2.0, sz), g+Vector3(1.0, 2.8, sz), .035); K.beam("rust", g+Vector3(.3, 2.8, sz), g+Vector3(1.0, 2.8, sz), .035)
		K.beam("gmetal", g+Vector3(1.0, 2.12, sz), g+Vector3(3.6, .42, sz), .03, Color(.9, .7, .6), "metal", .2)
	for i in 7: K.beam("rust", g+Vector3(.03+i*.032, .2+i*.27, -.3), g+Vector3(.03+i*.032, .2+i*.27, .3), .035)
	K.box("rust", Transform3D(Basis(), g+Vector3(.62, 2.0, 0)), Vector3(.8, .04, .62), Color.WHITE, "metal")
	K.beam("iron", g+Vector3(1.0, 2.0, 0), g+Vector3(3.6, .3, 0), .6, Color(.9, .75, .65), "metal", .02)
	K.beam("iron", g+Vector3(3.55, .31, 0), g+Vector3(4.2, .26, 0), .6, Color(.9, .75, .65), "metal", .02)
	# човен, витягнутий у багно
	g = gy(-49.5, 19.5, .02); var b := Basis(Vector3.UP, .7)*Basis(Vector3.RIGHT, .22)
	var N := 9; var ribs := []
	for i in N+1:
		var t := float(i)/N; var w := .62*sin(clampf(t*1.15+.12, 0, 1)*PI*.98)+.05; var x := (t-.5)*3.7; var ry := .16*pow(absf(t*2-1), 2.5)
		ribs.append([Vector3(x, .5+ry*1.4, -w), Vector3(x, .06+ry, -w*.62), Vector3(x, .0+ry, 0), Vector3(x, .06+ry, w*.62), Vector3(x, .5+ry*1.4, w)])
	for i in N:
		for j in 4:
			var q0: Vector3 = g+b*ribs[i][j]; var q1: Vector3 = g+b*ribs[i+1][j]; var q2: Vector3 = g+b*ribs[i+1][j+1]; var q3: Vector3 = g+b*ribs[i][j+1]
			K.quad("plank", q0, q1, q2, q3, Color(.75, .72, .66), "wood"); K.quad("plank", q3, q2, q1, q0, Color(.45, .47, .42), "wood")
		for j in [0, 4]: K.beam("plank", g+b*ribs[i][j], g+b*ribs[i+1][j], .05, Color(.7, .7, .65))
	for i in [3, 6]: K.beam("plank", g+b*(ribs[i][0]*Vector3(1, .85, 1)), g+b*(ribs[i][4]*Vector3(1, .85, 1)), .22, Color(.8, .78, .7), "", .035)
	K.beam("plank", g+Vector3(-.4, .55, -1.0), g+Vector3(1.6, .1, 1.3), .05, Color(.8, .8, .75))
	# місток-кладка з дощок від подвір'я
	for i in 9: K.box("plank", Transform3D(Basis.from_euler(Vector3(rng.randf_range(-.04, .04), rng.randf_range(-.12, .12), rng.randf_range(-.05, .05))), gy(-28.5-i*1.5, 22+sin(i*.8)*.35, .05)), Vector3(1.45, .045, .32), Color.WHITE*rng.randf_range(.6, .95)+Color(0, 0, 0, 1), "wood")
	# паркан-штахетник рештками
	for i in 26:
		var z := 6.0+i*.42
		if i % 9 > 6: continue
		var p := gy(-26.6+sin(i*.4)*.1, z)
		K.box("plank", Transform3D(Basis.from_euler(Vector3(rng.randf_range(-.12, .12), 0, rng.randf_range(-.1, .1))), p+Vector3(0, .5, 0)), Vector3(.025, rng.randf_range(.8, 1.25), .11), Color.WHITE*rng.randf_range(.5, .9)+Color(0, 0, 0, 1), "wood")

# ---------- руїни
func low_wall(x: float, z: float, L: float, h: float, m := "brick", yaw := 0.0, pts := 1, ex := .85):
	# укриття: фронт дивиться на захід, точки зі сходу
	var d := Vector3(sin(yaw), 0, cos(yaw))
	var o := gy(x, z)
	K.wall(o-d*L*.5, o+d*L*.5, h, .38 if m == "brick" else .3, m, m, [], [.96, 1.0, .93, .99, .82], .06, "brick" if m == "brick" else "concrete")
	rubble(x-.3, z-L*.5, .7, .3, m == "brick", 1.2)
	for i in pts:
		var t := 0.0 if pts == 1 else lerpf(-.32, .32, float(i)/(pts-1))
		var p := o+d*L*t+Vector3(ex, 0, 0); p.y = G.h(p.x, p.z); cover_points.append(p)

func fbs(x: float, z: float, yaw := 0.0, rows := 2, L := 2.35):
	# фундаментні блоки 0.58 м заввишки
	for r in rows:
		var b := Basis(Vector3.UP, yaw+rng.randf_range(-.06, .06))
		K.box("dirtc", Transform3D(b, gy(x, z, .27+r*.53)+Vector3(rng.randf_range(-.05, .05), 0, rng.randf_range(-.12, .12))), Vector3(.5, .52, L), Color.WHITE*rng.randf_range(.8, 1.05)+Color(0, 0, 0, 1), "concrete")
	cover_points.append(gy(x+.95, z))

func scan(path: String, pos: Vector3, yaw: float, sc: float, tint := Color(.86, .82, .74)):
	var n := prop(path, pos, yaw, sc, 0.0, Vector3.ZERO, "brick", false)
	if not n: return
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var o = m.mesh.surface_get_material(0)
		if o is BaseMaterial3D:
			var d: BaseMaterial3D = o.duplicate(); d.albedo_color = tint; d.roughness = .75; d.metallic = 0.0; m.material_override = d
		m.lod_bias = .25
		if path.contains("brick_hut"): m.visibility_range_end = 78.0   # 50 тис. трикутників у тумані ні до чого

func solid(p: Vector3, sz: Vector3, surf: String):
	body(sz, Transform3D(Basis(), p), surf)
	K.bx("shadow", p, sz*Vector3(.96, .98, .96))

func _ruins():
	# --- вузлові скани
	scan(PR % "old_building", Vector3(50.0, .12, -11.0), -90, 1.0, Color(.80, .70, .56))
	solid(Vector3(50.0, 2.6, -10.5), Vector3(10.6, 5.6, 14.2), "brick")
	scan(PR % "substation", Vector3(49.0, .15, 11.0), 90, 1.0, Color(1.0, .88, .72))
	solid(Vector3(49.0, 2.0, 10.3), Vector3(5.6, 4.2, 9.6), "brick")
	scan(PR % "brick_hut", Vector3(33.0, .72, -14.5), 180, .01)
	var hc := Vector3(32.6, 0, -14.6)
	solid(hc+Vector3(0, 1.6, -2.75), Vector3(5.6, 3.2, .35), "brick"); solid(hc+Vector3(0, 1.6, 2.75), Vector3(5.6, 3.2, .35), "brick")
	solid(hc+Vector3(2.7, 1.6, 0), Vector3(.35, 3.2, 5.6), "brick"); solid(hc+Vector3(-2.7, 1.6, 0), Vector3(.35, 3.2, 5.6), "brick"); solid(hc+Vector3(0, 3.1, 0), Vector3(5.6, .2, 5.6), "concrete")
	# --- цегляна коробка А (x 27..37, z -5..6), два поверхи, розвалена
	var A := Vector3(27, 0, -5.5); var B := Vector3(27, 0, 6); var C := Vector3(37.5, 0, 6); var D := Vector3(37.5, 0, -5.5)
	K.wall(A, B, 6.4, .5, "brick", "plaster", [[1.4, 2.8, .95, 2.4], [3.9, 5.2, 0.0, 2.2], [6.3, 7.7, .95, 2.4], [1.4, 2.8, 4.0, 5.4], [6.3, 7.7, 4.0, 5.4], [9.6, 1.0, 1.3]], [.95, 1.0, .98, .72, .55, .30], .3)
	K.wall(B, C, 6.4, .5, "brick", "plaster", [[2.6, 4.0, .95, 2.4], [6.2, 1.2, 1.7]], [.30, .52, .46, .30, .22, .5, .62], .3)
	K.wall(C, D, 6.4, .5, "brick", "plaster", [[1.6, 3.0, .95, 2.4], [4.8, 6.4, 0.0, 2.3], [8.2, 9.6, .95, 2.4], [8.2, 9.6, 4.0, 5.4]], [.62, .48, .40, .62, .90, 1.0], .3)
	K.wall(D, A, 6.4, .5, "brick", "plaster", [[1.6, 3.0, .95, 2.4], [6.6, 8.0, .95, 2.4], [6.6, 8.0, 4.0, 5.4], [4.6, 1.4, 1.6]], [1.0, .92, .70, .52, .80, .95], .3)
	# перемички
	for q in [[A, B, 1.4, 2.8, 2.4], [A, B, 3.9, 5.2, 2.2], [A, B, 6.3, 7.7, 2.4], [A, B, 1.4, 2.8, 5.4], [C, D, 4.8, 6.4, 2.3], [C, D, 8.2, 9.6, 2.4], [D, A, 1.6, 3.0, 2.4], [D, A, 6.6, 8.0, 2.4]]:
		var dr: Vector3 = (q[1]-q[0]).normalized()
		K.beam("conc", q[0]+dr*(q[2]-.2)+Vector3(0, q[4]+.09, 0), q[0]+dr*(q[3]+.2)+Vector3(0, q[4]+.09, 0), .54, Color(.8, .8, .8), "concrete", .2)
	# підвіконня
	for q in [[A, B, 1.4, 2.8], [A, B, 6.3, 7.7], [C, D, 1.6, 3.0], [C, D, 8.2, 9.6]]:
		var dr2: Vector3 = (q[1]-q[0]).normalized()
		K.beam("conc", q[0]+dr2*(q[2]-.08)+Vector3(0, .93, 0), q[0]+dr2*(q[3]+.08)+Vector3(0, .93, 0), .62, Color(.75, .75, .75), "concrete", .07)
	# залишок перекриття й похила плита
	K.box("conc", Transform3D(Basis(), Vector3(29.4, 3.35, -2.9)), Vector3(4.4, .22, 4.8), Color(.8, .8, .78), "concrete")
	K.box("conc", Transform3D(Basis(Vector3(0, 0, 1), -.62), Vector3(33.2, 1.85, -3.3)), Vector3(4.6, .22, 3.0), Color(.85, .85, .82), "concrete")
	rebar(Vector3(31.6, 3.35, -2.6), Vector3(1, -.25, 0), 12, .9, .9); rebar(Vector3(35.0, .75, -3.3), Vector3(.8, .5, 0), 8, .8, .7)
	K.beam("conc", Vector3(27.2, 3.12, -.6), Vector3(31.8, 3.12, -.6), .3, Color(.7, .7, .7), "concrete", .35)
	K.cyl("conc", Vector3(31.6, -.2, -.6), Vector3(31.6, 3.0, -.6), .22, .22, 4, Color(.85, .85, .85), "concrete")
	rubble(34.6, 2.9, 2.3, 1.05); rubble(28.4, 5.2, 1.6, .8); rubble(24.8, 4.2, 2.0, .75); rubble(36.6, -4.6, 1.5, .8); rubble(31.6, 7.2, 1.7, .55); rubble(25.6, -6.3, 1.4, .45)
	cover_points.append(Vector3(28.0, 0, -3.4)); cover_points.append(Vector3(28.0, 0, 1.5))
	# --- бетонний каркас Б (x 38..45, z -3..4) з обваленим дахом
	for x in [40.0, 44.5]:
		for z in [-2.0, 2.2]:
			var h := 3.1 if not (x < 41 and z > 0) else 1.7
			K.bx("conc", Vector3(x, h*.5-.1, z), Vector3(.4, h+.2, .4), Color(.9, .9, .88), "concrete")
			if h < 3: rebar(Vector3(x, h, z), Vector3(0, 1, 0), 6, .14, .8)
	K.bx("conc", Vector3(43.0, 3.2, -.6), Vector3(4.6, .24, 4.4), Color(.8, .8, .78), "concrete")
	K.box("conc", Transform3D(Basis(Vector3(1, 0, 0), .55)*Basis(Vector3(0, 0, 1), .12), Vector3(41.6, 1.45, 3.1)), Vector3(4.2, .22, 3.6), Color(.85, .85, .82), "concrete")
	rebar(Vector3(41.2, 3.2, 1.5), Vector3(0, -.1, 1), 12, 1.2, .8)
	rubble(41.8, 4.6, 2.0, .7, false)
	# --- південний ряд: обгризена стіна з вікнами + під'їзд
	K.wall(Vector3(24, 0, 15.2), Vector3(41.5, 0, 15.2), 5.2, .45, "conc2", "brick", [[2.2, 3.7, .9, 2.3], [5.6, 7.1, .9, 2.3], [9.0, 1.3, 1.5], [14.2, 15.6, .9, 2.3]], [.35, .7, .95, 1.0, .62, .35, .5, .42, .7, .55], .25, "concrete")
	K.wall(Vector3(24, 0, 10.6), Vector3(24, 0, 15.2), 5.2, .45, "conc2", "plaster", [[1.6, 3.0, .9, 2.3]], [.2, .4, .55, .36], .25, "concrete")
	scan(PR % "soviet_entrance", Vector3(36.6, 2.1, 12.4), 0, .15)
	solid(Vector3(36.6, 1.2, 13.4), Vector3(4.2, 2.4, 2.6), "concrete")
	rubble(26.5, 13.0, 1.9, .8); rubble(32.6, 14.0, 1.8, .9, false); rubble(41.2, 14.6, 1.7, .9)
	# --- північний ряд
	K.wall(Vector3(41.5, 0, -18.4), Vector3(23, 0, -18.4), 4.2, .45, "brick", "plaster", [[2, 3.4, .9, 2.3], [5.4, 6.8, .9, 2.3], [15.0, 16.4, .9, 2.3]], [.9, 1, .7, .35, .5, .3, .22, .5, .7], .25)
	rubble(26.6, -17.2, 1.7, .7); rubble(39.4, -15.6, 1.9, .8)
	# --- укриття
	low_wall(24.2, -9.6, 3.4, 1.05, "brick", 0.0, 2); low_wall(23.6, .6, 3.0, 1.0, "conc2"); low_wall(39.2, -7.6, 3.6, 1.15, "brick", .1, 2)
	low_wall(39.6, 8.2, 3.2, 1.1, "conc2", -.08, 2); low_wall(31.0, 9.9, 3.0, 1.0, "brick"); low_wall(18.6, -4.6, 2.6, 1.05, "brick"); low_wall(19.2, 5.4, 2.8, 1.0, "conc2")
	fbs(35.6, -9.4, .08); fbs(29.2, -10.2, -.1); fbs(44.4, 5.6, .05); fbs(21.6, 9.4, .12); fbs(42.4, -5.4, 0.0)
	barrier(21.4, -2.4, 84); barrier(22.0, -13.4, 95); cover_points.append(gy(22.9, -13.4))
	car(16.6, -10.5, 24); car(28.2, 12.7, 82)
	var ec: Array[Vector3] = []
	for p in cover_points:
		if p.x >= 24.0: ec.append(p)
		else: player_cover.append(p)
	cover_points = ec
	flank_points = [gy(22, -16.0), gy(25.4, -15.6), gy(37.6, -12.6), gy(21, 12.4), gy(26, 8.4), gy(17.4, 8.6), gy(18.5, -13.5), gy(38.6, 11.0)]
	# бетонні кільця, труби
	for q in [[22.8, 5.8, 0.0], [23.9, 6.3, 0.0], [23.3, 6.0, .92]]:
		var o := gy(q[0], q[1], .46+q[2]*.86)
		K.cyl("dirtc", o-Vector3(.0, 0, 1.4), o+Vector3(0, 0, 1.4), .46, .46, 14, Color(.85, .85, .85), "concrete", false)
		for i in 14:
			var a0 := TAU*i/14; var a1 := TAU*(i+1)/14
			for s in [-1.4, 1.4]:
				var e0 := Vector3(cos(a0), sin(a0), 0); var e1 := Vector3(cos(a1), sin(a1), 0); var c := o+Vector3(0, 0, s)
				if s > 0: K.quad("dirtc", c+e0*.37, c+e0*.46, c+e1*.46, c+e1*.37, Color(.8, .8, .8))
				else: K.quad("dirtc", c+e0*.46, c+e0*.37, c+e1*.37, c+e1*.46, Color(.8, .8, .8))
			var f0 := Vector3(cos(a0), sin(a0), 0)*.37; var f1 := Vector3(cos(a1), sin(a1), 0)*.37
			K.quad("dirtc", o+f1-Vector3(0, 0, 1.4), o+f0-Vector3(0, 0, 1.4), o+f0+Vector3(0, 0, 1.4), o+f1+Vector3(0, 0, 1.4), Color(.35, .35, .35))
	barrel(30.2, -7.4, 0); barrel(30.8, -7.1, 1); barrel(38.6, -.4, 1, true); barrel(20.2, 2.2, 0); tyre(20.0, -8.2); tyre(20.05, -8.15, .24); tyre(25.4, 8.6)
	crate(35.0, 7.6, 0, 30, 1.3); crate(28.9, -1.9, 0, 80, 1.2); crate(28.95, -1.85, .45, 70, 1.1); crate(43.2, -1.0, 0, 10, 1.3)
	scatter(20, -17, 46, 15, 700); scatter(26, -6, 39, 8, 380)
	# дошки й балки
	for i in 22:
		var p := gy(rng.randf_range(23, 46), rng.randf_range(-16, 14), .07)
		K.box("plank", Transform3D(Basis.from_euler(Vector3(rng.randf_range(-.06, .06), rng.randf()*TAU, rng.randf_range(-.08, .08))), p), Vector3(rng.randf_range(.9, 2.6), .04, .15), Color.WHITE*rng.randf_range(.5, .95)+Color(0, 0, 0, 1))
	for q in [[Vector3(27.9, .1, 4.4), Vector3(30.6, 3.0, 2.6)], [Vector3(35.8, .1, 1.2), Vector3(37.2, 2.9, -.4)], [Vector3(30.4, .5, 2.4), Vector3(34.4, 1.2, 4.6)]]: K.beam("wood", q[0], q[1], .16, Color(.7, .68, .62), "wood")

# ---------- решта містечка
func garage(x: float, z: float, yaw: float, k: int):
	var b := Basis(Vector3.UP, yaw); var o := gy(x, z); var c := Color.WHITE*rng.randf_range(.75, 1.05); c.a = 1
	K.box("gmetal" if k % 3 else "brick", Transform3D(b, o+Vector3(0, 1.2, 0)), Vector3(3.4, 2.7, 6.0), c, "metal" if k % 3 else "brick")
	K.box("iron", Transform3D(b*Basis(Vector3.RIGHT, .04), o+Vector3(0, 2.62, 0)), Vector3(3.7, .06, 6.5), Color(.7, .7, .7), "metal")
	for s in [-1.0, 1.0]:
		K.box("rust" if k % 2 else "gmetal", Transform3D(b, o+b*Vector3(s*.72, 1.1, 3.02)), Vector3(1.4, 2.15, .05), Color(1.2, 1.1, 1.0))
		K.box("rust", Transform3D(b, o+b*Vector3(s*1.38, .6+.1, 3.06)), Vector3(.05, .3, .05))
	K.box("rust", Transform3D(b, o+b*Vector3(0, 1.15, 3.07)), Vector3(.35, .06, .04))

func _town_props():
	for i in 5: garage(14.5+i*3.7, -36.5, 0, i)
	for i in 4: garage(44.5+i*3.7, -37.0, 0, i+2)
	tyre(20, -31.5); tyre(20.05, -31.6, .24); barrel(27.2, -32.4, 1)
	car(33.5, -29.5, 80); car(-12.5, -21.2, 95); car(3.9, -52, -6); car(-4.2, -8.0, 12)
	barrier(-3.0, -31.5, 60); barrier(9.0, -29.2, 10)
	fence(Vector2(-22, -30.5), Vector2(-7, -30.5), 1.9, [2, 4]); fence(Vector2(8, 22), Vector2(8, 34), 1.9, [2]); fence(Vector2(10.5, -31), Vector2(10.5, -44), 1.9, [3])
	# теплотраса на опорах
	for i in 9:
		var x := 62.0; var z := -22.0+i*7.0
		K.bx("conc2", gy(x, z, .7), Vector3(1.6, 1.8, .4), Color(.8, .8, .8), "concrete")
	for dx in [-.42, .42]: K.cyl("iron", gy(62+dx, -26, 1.95), gy(62+dx, 38, 1.95), .3, .3, 10, Color(.85, .83, .8), "metal")
	# водонапірна вежа
	var w := gy(-61, -14)
	K.cyl("brick", w-Vector3(0, .5, 0), w+Vector3(0, 15, 0), 2.1, 1.75, 16, Color(.9, .85, .8), "brick")
	K.cyl("conc", w+Vector3(0, 14.6, 0), w+Vector3(0, 15.4, 0), 2.0, 3.1, 16, Color(.8, .8, .8))
	K.cyl("rust", w+Vector3(0, 15.4, 0), w+Vector3(0, 19.6, 0), 3.1, 3.1, 16, Color(1.1, .9, .8)); K.cyl("rust", w+Vector3(0, 19.6, 0), w+Vector3(0, 21.0, 0), 3.3, .3, 16, Color(.8, .7, .65))
	for i in 4: K.bx("dark", w+Vector3(1.95, 3.0+i*3.2, 0), Vector3(.12, 1.0, .5))
	for s in [-.2, .2]: K.beam("rust", w+Vector3(s, 0, 2.3), w+Vector3(s, 19.6, 3.2), .04)
	# ЛЕП
	var P := [Vector2(74, 84), Vector2(78, 24), Vector2(82, -36), Vector2(86, -96)]
	var tops := []
	for p in P: tops.append(_pylon(gy(p.x, p.y)))
	for i in 3:
		for j in 6: wires(tops[i][j], tops[i+1][j], 3.2, .035)

func _pylon(o: Vector3) -> Array:
	var H := 23.0; var lv := [0.0, 5.0, 9.5, 13.5, 17.0, 20.0, 23.0]
	var w := func(y: float) -> float: return lerpf(2.3, .35, y/H)
	var cs := [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, -1)]
	for i in lv.size()-1:
		var y0: float = lv[i]; var y1: float = lv[i+1]
		for k in 4:
			var a: Vector3 = cs[k]; var b: Vector3 = cs[(k+1) % 4]
			var u := Vector3.UP
			K.beam("rust", o+a*w.call(y0)+u*(y0-(.5 if i == 0 else 0.0)), o+a*w.call(y1)+u*y1, .13, Color(.8, .85, .9))
			K.beam("rust", o+a*w.call(y0)+u*y0, o+b*w.call(y1)+u*y1, .07, Color(.8, .85, .9)); K.beam("rust", o+b*w.call(y0)+u*y0, o+a*w.call(y1)+u*y1, .07, Color(.8, .85, .9))
	var out := []
	for q in [[14.5, 3.6], [18.2, 2.8], [21.6, 2.0]]:
		for s in [-1.0, 1.0]:
			var e: Vector3 = o+Vector3(s*q[1], q[0], 0)
			K.beam("rust", o+Vector3(0, q[0], .3), e, .09); K.beam("rust", o+Vector3(0, q[0]+1.0, 0), e, .07); K.beam("rust", o+Vector3(0, q[0], -.3), e, .09)
			K.cyl("paint", e, e-Vector3(0, 1.1, 0), .08, .08, 6, Color(.25, .2, .15)); out.append(e-Vector3(0, 1.1, 0))
	return out
