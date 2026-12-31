extends RefCounted
# Панельні багатоповерхівки: злиті меші-варіанти, 5-6 поверхонь на будинок
const Kit := preload("res://src/world_kit.gd")
const BW := 3.2
const FH := 2.8
const DP := 11.0
var W
var rng := RandomNumberGenerator.new()

func build(world):
	W = world; rng.seed = 21
	var A := make(5, 12, 0); var B := make(4, 8, 1); var C := make(9, 6, 2)
	put(A, Vector2(30, -61), 0); put(A, Vector2(-45, -82), 0); put(B, Vector2(56, 34), PI); put(A, Vector2(-31, 71), PI/2)
	put(B, Vector2(36, 83), PI); put(B, Vector2(57, -61), PI/2); put(B, Vector2(-14, -78), PI/2)
	put(C, Vector2(96, -8), -PI/2); put(C, Vector2(100, 40), -PI/2); put(C, Vector2(-98, -34), PI/2); put(A, Vector2(16, -128), 0); put(C, Vector2(-24, -132), 0)
	put(A, Vector2(-92, 18), PI/2); put(C, Vector2(26, 128), PI)

func put(h: Array, p: Vector2, yaw: float):
	var mi := MeshInstance3D.new(); mi.mesh = h[0]
	mi.position = Vector3(p.x, W.gy(p.x, p.y).y, p.y); mi.rotation.y = yaw
	mi.visibility_range_end = 66.0
	# у тумані — спрощений двійник; далі 130 м туман уже суцільний
	var fr := MeshInstance3D.new(); fr.mesh = h[3]; fr.transform = mi.transform; fr.visibility_range_begin = 66.0; fr.visibility_range_end = 132.0
	fr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; W.add_child(fr)
	W.add_child(mi)
	if absf(p.x) < 70 and absf(p.y) < 100:
		var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0; b.set_meta("surf", "concrete")
		var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(h[1]*BW, h[2]*FH+2, DP); c.shape = s; c.position.y = s.size.y*.5-.5
		b.add_child(c); mi.add_child(b)
	else: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func make(fl: int, bays: int, v: int) -> Array:
	var K = Kit.new(); K.chunk = 0.0
	var tints := [Color(.98, .95, .88), Color(.86, .90, .88), Color(.92, .86, .78)]
	K.mats = {"p": W.wmat("concrete_wall_008", 3.2, tints[v], .5, .28, .8, .4), "t": W.wmat("cracked_concrete_wall", 2.4, Color(.62, .62, .58), .8, .4, .8, .4),
		"g": W.K.mats["glass"], "f": W.K.mats["paint"], "i": W.K.mats["iron"], "d": W.K.mats["dark"]}
	K.mats["p"].set_shader_parameter("sat", .4); K.mats["t"].set_shader_parameter("sat", .6)
	var L := bays*BW; var H := fl*FH; var y0 := .95
	var U := Vector3.UP
	# цоколь, дах, парапет
	K.bx("t", Vector3(0, y0*.5-1.5, 0), Vector3(L-.1, y0+3.0, DP-.12), Color(.62, .62, .6))
	K.bx("t", Vector3(0, y0+H+.12, 0), Vector3(L+.24, .28, DP+.24), Color(.6, .6, .58))
	K.bx("d", Vector3(0, y0+H+.30, 0), Vector3(L-.3, .1, DP-.3))
	var x := -L*.5+BW*1.5
	while x < L*.5-1:
		K.bx("t", Vector3(x, y0+H+.9, rng.randf_range(-2, 2)), Vector3(1.4, 1.4, .8), Color(.7, .7, .7))
		K.beam("d", Vector3(x+2, y0+H, 1), Vector3(x+2.05, y0+H+rng.randf_range(2.2, 3.4), 1), .05)
		K.beam("d", Vector3(x+1.5, y0+H+2.0, 1), Vector3(x+2.6, y0+H+2.0, 1), .035)
		x += BW*3
	for s in [1.0, -1.0]:
		var R := Vector3(s, 0, 0); var N := Vector3(0, 0, s)
		for b in bays:
			var stair: bool = s > 0 and b % 4 == 1
			var balc: bool = (b % 4 != 1) and (b % 2 == 0 or b % 4 == 3) if s > 0 else (b % 3 != 1)
			for f in fl:
				var o := R*(-L*.5+b*BW)+N*DP*.5+U*(y0+f*FH)
				var c := Color.WHITE*rng.randf_range(.84, 1.08); c.a = 1
				if stair: _bay(K, o, R, N, c, [.95, 2.25, 1.75 if f < fl-1 else .9, 2.75 if f < fl-1 else 2.0], false)
				elif balc:
					_bay(K, o, R, N, c, [.55, 2.65, .12, 2.3], true); _balcony(K, o, R, N, f)
				else: _bay(K, o, R, N, c, [.8, 2.4, .85, 2.3], true)
			if stair:
				var o2 := R*(-L*.5+b*BW)+N*DP*.5
				K.quad("d", o2+R*.9+N*.03, o2+R*2.3+N*.03, o2+R*2.3+N*.03+U*2.2, o2+R*.9+N*.03+U*2.2)
				K.box("t", Transform3D(Basis(R, U, N), o2+R*1.6+N*.9+U*2.4), Vector3(2.8, .16, 1.9), Color(.7, .7, .68))
				for q in [.35, 2.85]: K.box("t", Transform3D(Basis(R, U, N), o2+R*q+N*.9+U*1.0), Vector3(.18, 2.7, 1.6), Color(.75, .75, .72))
				K.box("t", Transform3D(Basis(R, U, N), o2+R*1.6+N*1.1+U*.1), Vector3(3.0, .3, 2.2), Color(.6, .6, .6))
		# шви
		var z := N*(DP*.5+.012)
		for f in fl+1: K.quad("d", z-R*L*.5+U*(y0+f*FH-.022), z+R*L*.5+U*(y0+f*FH-.022), z+R*L*.5+U*(y0+f*FH+.022), z-R*L*.5+U*(y0+f*FH+.022), Color(3, 3, 2.8))
		for b in bays+1:
			var q := z+R*(-L*.5+b*BW)
			K.quad("d", q-R*.02+U*y0, q+R*.02+U*y0, q+R*.02+U*(y0+H), q-R*.02+U*(y0+H), Color(3, 3, 2.8))
	# торці
	for s in [1.0, -1.0]:
		var N := Vector3(s, 0, 0); var R := N.cross(U)*-1.0
		for k in 4:
			for f in fl:
				var o := N*L*.5+R*(-DP*.5+k*DP*.25)+U*(y0+f*FH); var c := Color.WHITE*rng.randf_range(.82, 1.06); c.a = 1
				K.quad("p", o, o+R*DP*.25, o+R*DP*.25+U*FH, o+U*FH, c)
				var e := N*.012
				K.quad("d", o+e-U*.022, o+e+R*DP*.25-U*.022, o+e+R*DP*.25+U*.022, o+e+U*.022, Color(3, 3, 2.8))
				K.quad("d", o+e-R*.02, o+e+R*.02, o+e+R*.02+U*FH, o+e-R*.02+U*FH, Color(3, 3, 2.8))
	return [K.mesh(), bays, fl, _far(fl, bays, K.mats)]

# той самий будинок десятком площин на поверх: для туману
func _far(fl: int, bays: int, mats: Dictionary) -> ArrayMesh:
	var K = Kit.new(); K.chunk = 0.0; K.mats = mats
	var g := RandomNumberGenerator.new(); g.seed = 77
	var L := bays*BW; var H := fl*FH; var y0 := .95; var U := Vector3.UP
	K.bx("t", Vector3(0, y0*.5-1.5, 0), Vector3(L-.1, y0+3.0, DP-.12), Color(.62, .62, .6))
	K.bx("t", Vector3(0, y0+H+.12, 0), Vector3(L+.24, .28, DP+.24), Color(.6, .6, .58))
	K.bx("p", Vector3(0, y0+H*.5, 0), Vector3(L, H, DP), Color(.95, .95, .95))
	var x := -L*.5+BW*1.5
	while x < L*.5-1: K.bx("t", Vector3(x, y0+H+.9, 0), Vector3(1.4, 1.4, .8), Color(.7, .7, .7)); x += BW*3
	for s in [1.0, -1.0]:
		var R := Vector3(s, 0, 0); var N := Vector3(0, 0, s)
		for b in bays:
			var stair: bool = s > 0 and b % 4 == 1
			var balc: bool = (b % 4 != 1) and (b % 2 == 0 or b % 4 == 3) if s > 0 else (b % 3 != 1)
			for f in fl:
				var o := R*(-L*.5+b*BW)+N*(DP*.5+.03)+U*(y0+f*FH)
				var x0 := .95 if stair else (.55 if balc else .8); var x1 := 2.25 if stair else (2.65 if balc else 2.4)
				var a := .85 if not stair else 1.75; var e := 2.3 if not stair else 2.75
				var gc := Color(.03, .036, .038)*g.randf_range(.5, 1.6); gc.a = 1
				K.quad("g", o+R*x0+U*a, o+R*x1+U*a, o+R*x1+U*e, o+R*x0+U*e, gc)
				if balc: K.box("t", Transform3D(Basis(R, U, N), o+R*BW*.5+N*.55+U*.55), Vector3(2.9, 1.1, 1.15), Color.WHITE*g.randf_range(.5, .85)+Color(0, 0, 0, 1))
	return K.mesh()

func _bay(K, o: Vector3, R: Vector3, N: Vector3, c: Color, w: Array, frame: bool):
	var U := Vector3.UP
	var x0: float = w[0]; var x1: float = w[1]; var y0: float = w[2]; var y1: float = w[3]
	K.quad("p", o, o+R*x0, o+R*x0+U*FH, o+U*FH, c); K.quad("p", o+R*x1, o+R*BW, o+R*BW+U*FH, o+R*x1+U*FH, c)
	K.quad("p", o+R*x0, o+R*x1, o+R*x1+U*y0, o+R*x0+U*y0, c); K.quad("p", o+R*x0+U*y1, o+R*x1+U*y1, o+R*x1+U*FH, o+R*x0+U*FH, c)
	var a := o+R*x0+U*y0; var b := o+R*x1+U*y0; var d := o+R*x1+U*y1; var e := o+R*x0+U*y1; var I := -N*.18
	var dk := Color(.6, .6, .6)
	K.quad("p", a, b, b+I, a+I, dk); K.quad("p", e+I, d+I, d, e, dk); K.quad("p", a, a+I, e+I, e, dk); K.quad("p", b+I, b, d, d+I, dk)
	var r := rng.randf()
	if r < .24:
		K.quad("d", a+I, b+I, d+I, e+I)
		if r < .10: return
	elif r < .32: K.quad("t", a+I*.6, b+I*.6, d+I*.6, e+I*.6, Color(.5, .42, .34))
	else:
		var gc := Color(.035, .042, .045)*rng.randf_range(.6, 1.5); gc.a = 1
		if r > .86: gc = Color(.13, .12, .10)
		K.quad("g", a+I, b+I, d+I, e+I, gc)
	# рама
	var fc := Color(.40, .39, .35)*rng.randf_range(.55, 1.1); fc.a = 1
	if rng.randf() < .3: fc = Color(.20, .13, .09)
	var J := -N*.15; var t := .06
	K.quad("f", a+J, b+J, b+J+U*t, a+J+U*t, fc); K.quad("f", e+J-U*t, d+J-U*t, d+J, e+J, fc)
	K.quad("f", a+J, a+J+R*t, e+J+R*t, e+J, fc); K.quad("f", b+J-R*t, b+J, d+J, d+J-R*t, fc)
	var m := (x1-x0)*(.62 if rng.randf() < .5 else .5)
	K.quad("f", a+J+R*(m-.04), a+J+R*(m+.04), e+J+R*(m+.04), e+J+R*(m-.04), fc)
	if frame and y1-y0 > 1.2: K.quad("f", a+J+R*m+U*(y1-y0)*.72, b+J+U*(y1-y0)*.72, b+J+U*((y1-y0)*.72+.05), a+J+R*m+U*((y1-y0)*.72+.05), fc)
	# підвіконня
	if y0 > .5: K.box("i", Transform3D(Basis(R, U, N), (a+b)*.5+N*.03), Vector3(x1-x0+.1, .025, .14), Color(.7, .7, .7))

func _balcony(K, o: Vector3, R: Vector3, N: Vector3, _f: int):
	var U := Vector3.UP; var B := Basis(R, U, N); var c := o+R*BW*.5
	var w := 2.9; var d := 1.15
	K.box("t", Transform3D(B, c+N*d*.5+U*.02), Vector3(w, .15, d), Color(.72, .72, .7))
	var r := rng.randf(); var col := Color.WHITE*rng.randf_range(.55, 1.0); col.a = 1
	var m := "t" if r < .5 else "i"
	if r > .9: # лишилися самі прути
		for i in 9: K.beam("d", c+R*(-w*.5+i*w/8.0)+N*(d-.04)+U*.1, c+R*(-w*.5+i*w/8.0)+N*(d-.04)+U*1.05, .025, Color(4, 2.6, 2))
		K.beam("d", c-R*w*.5+N*(d-.04)+U*1.05, c+R*w*.5+N*(d-.04)+U*1.05, .05, Color(4, 2.6, 2)); return
	K.box(m, Transform3D(B, c+N*(d-.04)+U*.6), Vector3(w, .95, .06), col)
	for s in [-1.0, 1.0]: K.box(m, Transform3D(B, c+R*s*(w*.5-.03)+N*d*.5+U*.6), Vector3(.06, .95, d-.08), col)
	if rng.randf() < .34: # засклений
		var gc := Color(.04, .046, .048); var z := c+N*(d-.05)
		K.quad("g", z-R*w*.5+U*1.07, z+R*w*.5+U*1.07, z+R*w*.5+U*2.6, z-R*w*.5+U*2.6, gc)
		for s in [-1.0, 1.0]:
			var p: Vector3 = c+R*s*w*.5
			if s > 0: K.quad("g", p+N*d+U*1.07, p+U*1.07, p+U*2.6, p+N*d+U*2.6, gc)
			else: K.quad("g", p+U*1.07, p+N*d+U*1.07, p+N*d+U*2.6, p+U*2.6, gc)
		var fc := Color(.36, .34, .29)*rng.randf_range(.5, 1.1); fc.a = 1
		for i in 5: K.box("f", Transform3D(B, z+R*(-w*.5+i*w/4.0)+U*1.83), Vector3(.06, 1.55, .06), fc)
		for y in [1.09, 2.2, 2.6]: K.box("f", Transform3D(B, z+U*y), Vector3(w, .05, .07), fc)
