extends CharacterBody3D
# Гравець: рух, погляд, шишки, ліхтар, взаємодія, «вчорашок», смерть
const WEAPONS := preload("res://src/weapons.gd")
const EYE := 1.66
const EYE_C := 1.02
var sens := 0.0022
var fov_base := 62.0
var hp := 100.0
var max_hp := 100.0
var rad := 0.0
var stamina := 100.0
var cones := 12
var medkits := 2
var has_find := false
var light_on := false
var frozen := false
var dead := false
var crouch := false
var sprinting := false
var weapon_name := ""
var ammo_mag := -1
var ammo_reserve := 0
var aim_amount := 0.0
var rewinding := false
var cam: Camera3D
var head: Node3D
var w: Node3D
var pitch := 0.0
var look_vel := Vector2.ZERO
var bob := 0.0
var bob_amp := 0.0
var _cap: CollisionShape3D
var _shape: CapsuleShape3D
var _eye := EYE
var _land := 0.0
var _land_v := 0.0
var _step_d := 0.0
var _air := 0.0
var _fall_v := 0.0
var _roll := 0.0
var _punch := Vector2.ZERO
var _punch_v := Vector2.ZERO
var _hurt_roll := 0.0
var _dead_t := 0.0
var _buf := []
var _buf_n := 0
var _rw := {}
var _rw_layer: CanvasLayer
var _rw_mat: ShaderMaterial
var _light: SpotLight3D
var _light_fill: OmniLight3D
var _light_node: Node3D
var _use_t := 0.0
var _use_target = null
var _hint_on := false
var _heal_t := -1.0
var _act := ""
var _act_t := -1.0
var _acts := []
var _act_clock := 0.0
var _act_ms := 0
var _hold := []
var _breath_t := 0.0
var _heart_t := 0.0
var _gg_t := 0.0
var _cone_mesh: ArrayMesh
var _cone_mat: StandardMaterial3D
var _ice: StandardMaterial3D
var _thrown := []
var _rad_warn := 0.0
var _exhaust := false
var _kick := Vector3.ZERO
var _regen_t := 0.0
var _last_stuck := Vector3.ZERO

class Cone extends RigidBody3D:
	var pl
	var landed := false
	var age := 0.0
	var caught := false
	func _ready():
		contact_monitor = true; max_contacts_reported = 2
		body_entered.connect(_hit)
	func _hit(b):
		var sp := linear_velocity.length()
		if landed and sp < 1.2: return
		if G.sfx: G.sfx.play("cone_land", global_position, -4.0 if landed else 2.0, randf_range(0.9,1.15))
		if not landed:
			landed = true
			G.make_noise(global_position, 12.0)
			linear_damp = 1.6; angular_damp = 2.5
			if b and str(b.get_meta("surf","")) == "water" and G.fx: G.fx.splash(global_position)
	func _physics_process(d):
		age += d
		if caught: return
		var gy: float = G.h(global_position.x, global_position.z)
		if global_position.y < gy - 6.0: queue_free()
		if landed and age > 1.5 and pl and pl.global_position.distance_to(global_position) < 1.0 and pl.cones < 12 and not pl.dead:
			pl.cones += 1
			if G.sfx: G.sfx.play("pickup", null, -10.0, 1.3)
			queue_free()
	func trap_freeze():
		if caught: return
		caught = true; freeze = true
		for c in get_children():
			if c is MeshInstance3D: c.material_override = pl._ice
	func trap_shatter():
		queue_free()     # друзки, пару й спалах робить trap.gd

func build():
	collision_layer = 2; collision_mask = 1 | 4
	floor_snap_length = 0.35; floor_max_angle = deg_to_rad(50); safe_margin = 0.02
	_shape = CapsuleShape3D.new(); _shape.radius = 0.32; _shape.height = 1.78
	_cap = CollisionShape3D.new(); _cap.shape = _shape; _cap.position.y = 0.89; add_child(_cap)
	head = Node3D.new(); head.position.y = EYE; add_child(head)
	cam = Camera3D.new(); cam.near = 0.02; cam.far = 160; cam.fov = fov_base; head.add_child(cam); cam.make_current()
	_mk_cone()
	_mk_light()
	_mk_rewind()
	w = WEAPONS.new(); w.p = self; cam.add_child(w)
	await w.build()
	add_to_group("player")

func enter(m: int, jumped: bool):
	visible = true
	if G.game and G.game.shot_mode:
		_act = G.game.args.get("act", ""); _act_t = 1.2; _acts.clear()
		if _act.contains(":"):    # послідовність «дія:секунда+дія:секунда»
			for a in _act.split("+"): _acts.append([a.get_slice(":",0), float(a.get_slice(":",1))])
			_act = ""; _act_t = -1.0; _act_ms = Time.get_ticks_msec()
		if _act == "rewind": has_find = true
		_ar_t = -1.0
	if m == 6: light(false)

func teleport(pos: Vector3, yaw_deg: float):
	var y: float = G.h(pos.x, pos.z)
	global_position = Vector3(pos.x, maxf(pos.y, y) + 0.05, pos.z)
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP*1.2, global_position + Vector3.DOWN*3.0, 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q) if is_inside_tree() else {}
	if h: global_position.y = h.position.y + 0.03
	rotation = Vector3(0, deg_to_rad(yaw_deg), 0); pitch = 0.0
	velocity = Vector3.ZERO; _punch = Vector2.ZERO; _punch_v = Vector2.ZERO; _buf.clear()
	reset_physics_interpolation()

func set_loadout(m: int):
	dead = false; frozen = false; rewinding = false; _dead_t = 0.0; _rw = {}; _rw_layer.visible = false; _cap.disabled = false
	max_hp = 100.0; hp = 100.0; rad = 0.0; stamina = 100.0; cones = 12; medkits = 2; _heal_t = -1.0; crouch = false; _exhaust = false
	has_find = m >= 3; _hurt_roll = 0.0; _roll = 0.0
	head.rotation = Vector3.ZERO; head.position = Vector3(0, EYE, 0); _eye = EYE
	for c in _thrown: if is_instance_valid(c): c.queue_free()
	_thrown.clear(); _buf.clear()
	light(m == 4, true)
	w.refill()
	match m:
		2: w.select("loza", true)
		3: w.select("rifle", true)
		_: w.select("shotgun", true)
	if G.hud and G.hud.has_method("fade"): pass

# ---------- меші ----------
func _mk_cone():
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var H := 0.075; var R := 0.027
	# осердя
	for i in 8:
		for j in 6:
			var a0 := TAU*i/8; var a1 := TAU*(i+1)/8
			var y0 := float(j)/6; var y1 := float(j+1)/6
			var r0 := R*0.72*sin(PI*clampf(y0*0.9+0.08,0,1)); var r1 := R*0.72*sin(PI*clampf(y1*0.9+0.08,0,1))
			var q := [Vector3(cos(a0)*r0,(y0-0.5)*H,sin(a0)*r0), Vector3(cos(a1)*r0,(y0-0.5)*H,sin(a1)*r0), Vector3(cos(a1)*r1,(y1-0.5)*H,sin(a1)*r1), Vector3(cos(a0)*r1,(y1-0.5)*H,sin(a0)*r1)]
			st.set_color(Color(0.13,0.075,0.04))
			for k in [0,2,1,0,3,2]: st.add_vertex(q[k])
	# луски по спіралі
	for i in 84:
		var f := float(i)/84.0
		var a := i*2.39996
		var y := (f-0.5)*H*0.98
		var r := R*(0.35+0.75*sin(PI*clampf(f*0.86+0.1,0,1)))
		var o := Vector3(cos(a),0,sin(a)); var t := Vector3(-sin(a),0,cos(a))
		var wd := 0.0085*(0.6+0.6*sin(PI*f)); var up := Vector3.UP
		var b := o*r*0.45 + up*(y-0.003)
		var l := b + o*r*0.42 + t*wd + up*0.004; var rr := b + o*r*0.42 - t*wd + up*0.004
		var tip := b + o*r*0.68 + up*(0.011 if f > 0.25 else 0.004); var und := b + o*r*0.5 - up*0.0035
		var cb := Color(0.23,0.135,0.07); var ct := Color(0.42,0.29,0.17)
		for tri in [[b,l,tip],[b,tip,rr],[und,tip,l],[und,rr,tip]]:
			for v in tri:
				st.set_color(ct if v == tip else cb); st.add_vertex(v)
	st.generate_normals()
	_cone_mesh = st.commit()
	_cone_mat = StandardMaterial3D.new(); _cone_mat.vertex_color_use_as_albedo = true; _cone_mat.roughness = 0.8; _cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone_mesh.surface_set_material(0, _cone_mat)
	_ice = StandardMaterial3D.new(); _ice.albedo_color = Color(0.82,0.92,0.97,0.75); _ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _ice.roughness = 0.06
	_ice.emission_enabled = true; _ice.emission = Color(0.4,0.55,0.62); _ice.emission_energy_multiplier = 0.4

func _mk_light():
	_light_node = Node3D.new(); cam.add_child(_light_node); _light_node.top_level = false
	_light = SpotLight3D.new(); _light.spot_range = 30.0; _light.spot_angle = 29.0; _light.spot_attenuation = 0.7; _light.light_energy = 7.0
	_light.light_color = Color(1.0,0.93,0.8); _light.shadow_enabled = true; _light.shadow_bias = 0.05; _light.spot_angle_attenuation = 0.8
	_light.position = Vector3(0.16,-0.12,-0.05); _light.visible = false
	var S := 128; var im := Image.create(S,S,false,Image.FORMAT_RGB8)
	var n := FastNoiseLite.new(); n.frequency = 0.05; n.seed = 5
	for y in S:
		for x in S:
			var u := (x+0.5)/S*2-1; var v := (y+0.5)/S*2-1; var r := sqrt(u*u+v*v)
			var c := exp(-r*r*7.0)*0.95 + 0.3*smoothstep(0.98,0.6,r) + 0.16*exp(-pow((r-0.66)*11.0,2)) - 0.1*exp(-pow((r-0.45)*12.0,2))
			c *= 1.0 + n.get_noise_2d(x,y)*0.22; c *= smoothstep(1.0,0.9,r)
			im.set_pixel(x,y,Color(clampf(c,0,1),clampf(c*0.985,0,1),clampf(c*0.95,0,1)))
	_light.light_projector = ImageTexture.create_from_image(im)
	_light_node.add_child(_light)
	_light_fill = OmniLight3D.new(); _light_fill.omni_range = 3.2; _light_fill.light_energy = 0.32; _light_fill.light_color = Color(1,0.94,0.84); _light_fill.position = Vector3(-0.1,0.45,0.35); _light_fill.visible = false; _light_node.add_child(_light_fill)

func light(on: bool, quiet := false):
	if on == light_on and _light.visible == on: return
	light_on = on; _light.visible = on; _light_fill.visible = on
	if not quiet and G.sfx: G.sfx.play("flashlight", null, -4.0)

func _mk_rewind():
	_rw_layer = CanvasLayer.new(); _rw_layer.layer = 3; _rw_layer.visible = false; add_child(_rw_layer)
	var r := ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := Shader.new()
	s.code = """shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float k = 0.0;
uniform float t = 0.0;
float h(float n){ return fract(sin(n*91.7)*43758.5); }
void fragment(){
	vec2 u = SCREEN_UV; vec2 c = u - vec2(0.5);
	float r = length(c*vec2(1.6,1.0));
	float an = atan(c.y,c.x);
	float wob = sin(r*26.0 + t*34.0)*0.012*k*smoothstep(0.05,0.7,r);
	float tw = k*0.16*(1.0-smoothstep(0.0,0.95,r));
	vec2 d = mat2(vec2(cos(tw),sin(tw)),vec2(-sin(tw),cos(tw)))*c;
	vec3 col = vec3(0.0); float wsum = 0.0;
	for(int i=0;i<7;i++){
		float f = float(i)/6.0;
		vec2 p = d*(1.0 - f*0.20*k*smoothstep(0.0,0.6,r)) + normalize(c+vec2(1e-4))*wob;
		vec3 s = vec3(texture(scr,p+0.5+c*0.012*k).r, texture(scr,p+0.5).g, texture(scr,p+0.5-c*0.016*k).b);
		float w = 1.0 - f*0.6; col += s*w; wsum += w;
	}
	col /= wsum;
	float g = dot(col,vec3(0.3,0.59,0.11));
	vec3 amber = vec3(1.18,0.83,0.46)*g*1.35;
	col = mix(col, amber, 0.72*k);
	float ray = h(floor(an*26.0)+floor(t*22.0));
	col += vec3(1.0,0.72,0.35)*step(0.86,ray)*smoothstep(0.35,1.0,r)*0.22*k;
	col += vec3(1.0,0.8,0.5)*smoothstep(0.018,0.0,abs(r-(1.0-fract(t*2.6))*1.1))*0.22*k;
	col *= 1.0 - 0.55*k*smoothstep(0.55,1.1,r);
	COLOR = vec4(col,1.0);
}"""
	_rw_mat = ShaderMaterial.new(); _rw_mat.shader = s; r.material = _rw_mat; _rw_layer.add_child(r)

# ---------- керування ----------
func _can() -> bool:
	return not frozen and not dead and not rewinding and not (G.game and G.game.shot_mode)

func _key(k: int) -> bool: return Input.is_physical_key_pressed(k)

func _input(e):
	if e is InputEventMouseMotion:
		if dead or rewinding or frozen or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return
		var k := sens*lerpf(1.0, 0.55, aim_amount)
		rotation.y -= e.relative.x*k
		pitch = clampf(pitch - e.relative.y*k, -1.48, 1.48)
		look_vel += e.relative*0.0011
		return
	if not _can():
		if dead and has_find and e is InputEventKey and e.pressed and e.physical_keycode == KEY_Q: rewind()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1: w.select("shotgun")
			KEY_2: w.select("rifle")
			KEY_3: w.select("pistol")
			KEY_4: w.select("loza")
			KEY_R: w.reload()
			KEY_G: w.throw_cone()
			KEY_F: light(not light_on)
			KEY_E: _use()
			KEY_H: use_medkit()
			KEY_Q: rewind()
			KEY_C: crouch = not crouch
			KEY_SPACE: jump()
	elif e is InputEventMouseButton and e.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return
		match e.button_index:
			MOUSE_BUTTON_LEFT: w.trigger()
			MOUSE_BUTTON_WHEEL_UP: w.cycle(-1)
			MOUSE_BUTTON_WHEEL_DOWN: w.cycle(1)

func jump():
	if is_on_floor() and stamina > 8.0:
		if crouch: crouch = false; return
		velocity.y = 4.3; stamina -= 8.0
		if G.sfx: G.sfx.play("cloth", null, -8.0)

func _physics_process(d):
	if rewinding: return
	var wish := Vector3.ZERO
	var can := _can()
	if can:
		var f := float(_key(KEY_W)) - float(_key(KEY_S)); var s := float(_key(KEY_D)) - float(_key(KEY_A))
		wish = (global_basis*Vector3(s,0,-f)); wish.y = 0; wish = wish.normalized() if wish.length() > 0.1 else Vector3.ZERO
		var cr := crouch or _key(KEY_CTRL)
		sprinting = _key(KEY_SHIFT) and f > 0 and not cr and wish != Vector3.ZERO and not _exhaust and aim_amount < 0.3
		_set_crouch(cr)
		if sprinting: wish *= 5.7
		elif cr: wish *= 1.55
		else: wish *= 3.3
		wish *= lerpf(1.0, 0.55, aim_amount)
		if s != 0 and f <= 0: wish *= 0.88
		if _heal_t >= 0.0: wish *= 0.6
	else:
		sprinting = false
		if _act == "walk" and not dead: wish = -global_basis.z*3.3
		elif _act == "runto" and not dead and not frozen: wish = _auto_run(d)
		elif _act.begins_with("hunt") and not dead and not frozen: wish = _auto_hunt(d)
	if sprinting:
		stamina = maxf(0.0, stamina - d*13.0); _regen_t = 0.9
		if stamina <= 0.0: _exhaust = true
	else:
		_regen_t -= d
		if _regen_t <= 0.0: stamina = minf(100.0, stamina + d*(17.0 if wish.length() < 0.1 else 11.0))
		if stamina > 25.0: _exhaust = false
	var g := is_on_floor()
	var hv := Vector3(velocity.x,0,velocity.z)
	var acc := (11.0 if wish != Vector3.ZERO else 13.0) if g else 2.5
	hv = hv.lerp(wish, 1.0-exp(-acc*d*0.75)).move_toward(wish, d*2.0)
	velocity.x = hv.x + _kick.x; velocity.z = hv.z + _kick.z
	_kick = Vector3.ZERO
	if not g:
		velocity.y -= 11.5*d; _air += d; _fall_v = velocity.y
	var was := g
	if g and hv.length() > 0.4: _step_up(hv, d)
	move_and_slide()
	velocity.x = hv.x if get_slide_collision_count() == 0 else velocity.x - 0.0; velocity.z = hv.z if get_slide_collision_count() == 0 else velocity.z
	# запасна підлога, якщо світ ще не має тіла
	if G.world == null and global_position.y < G.h(global_position.x, global_position.z):
		global_position.y = G.h(global_position.x, global_position.z); velocity.y = 0; apply_floor_snap()
	if global_position.y < -14.0: teleport(global_position*Vector3(1,0,1), rotation_degrees.y)
	if is_on_floor() and not was and _air > 0.12:
		_land_v -= clampf(-_fall_v*0.16, 0.2, 1.6)
		_step_sound(1.0, "land")
		if _fall_v < -9.0: hurt((-_fall_v-9.0)*11.0, global_position, "fall")
	if is_on_floor(): _air = 0.0
	_steps(d, Vector2(velocity.x, velocity.z).length())
	_record()

func _set_crouch(c: bool):
	var want := 1.15 if c else 1.78
	if not c and _shape.height < 1.7:
		var q := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.27; q.shape = sp; q.collision_mask = 1
		q.transform = Transform3D(Basis(), global_position + Vector3.UP*1.46)
		if get_world_3d().direct_space_state.intersect_shape(q, 1): want = 1.15
	if absf(_shape.height - want) > 0.01: _shape.height = want; _cap.position.y = want*0.5

func is_crouched() -> bool: return _shape.height < 1.5

func _step_up(hv: Vector3, d: float):
	var mv := hv.normalized()*maxf(hv.length()*d, 0.06)
	if not test_move(global_transform, mv): return
	var up := global_transform.translated(Vector3.UP*0.36)
	if test_move(global_transform, Vector3.UP*0.36) or test_move(up, mv*1.5): return
	var r := PhysicsTestMotionParameters3D.new(); r.from = up.translated(mv*1.5); r.motion = Vector3.DOWN*0.36
	var res := PhysicsTestMotionResult3D.new()
	if PhysicsServer3D.body_test_motion(get_rid(), r, res):
		if res.get_collision_normal().y > 0.7:
			var dy := 0.36 - res.get_travel().length()
			if dy > 0.03:
				global_position += Vector3.UP*(dy + 0.01) + mv*0.5
				head.position.y -= dy

func _surf() -> String:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP*0.4, global_position + Vector3.DOWN*0.6, 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h:
		if h.collider.has_method("surf_at"): return h.collider.surf_at(h.position)
		if h.collider.has_meta("surf"): return str(h.collider.get_meta("surf"))
	return "mud"

func _steps(d: float, sp: float):
	if not is_on_floor() or sp < 0.4: _step_d = minf(_step_d, 0.5); return
	_step_d += sp*d
	var stride := 0.95 if is_crouched() else (1.95 if sprinting else 1.42)
	if _step_d > stride:
		_step_d = 0.0
		_step_sound(sp, "")

func _step_sound(sp: float, extra: String):
	var s := _surf()
	var n := "mud"; var c := 4
	match s:
		"concrete","brick","tile": n = "concrete"
		"metal": n = "metal"; c = 2
		"wood": n = "wood"; c = 2
		"grass": n = "grass"
		"water": n = "water"; c = 2
	var quiet := is_crouched()
	if G.sfx:
		G.sfx.play("step_%s%d" % [n, randi_range(1,c)], null, -20.0 if quiet else (-6.0 if sprinting else -11.0), randf_range(0.92,1.08))
		if extra != "": G.sfx.play(extra, null, -6.0)
		elif not quiet and randf() < 0.3: G.sfx.play("cloth", null, -20.0, randf_range(0.9,1.2))
	if s == "water" and G.fx and G.fx.has_method("splash") and sp > 2.0: G.fx.splash(global_position - global_basis.z*0.25)
	G.make_noise(global_position, 1.5 if quiet else (14.0 if sprinting else 5.0))

func _process(d):
	if rewinding: _rewind_step(d); return
	d = minf(d, 0.05)
	if _act_t > 0.0 and G.game and G.game.shot_mode:
		_act_t -= d
		if _act_t <= 0.0: _do_act()
	if not _acts.is_empty():
		_act_clock = (Time.get_ticks_msec() - _act_ms)/1000.0
		if _act_clock >= _acts[0][1]: _act = _acts[0][0]; _acts.pop_front(); _act_t = -1.0; _do_act()
	var sp := Vector2(velocity.x, velocity.z).length() if is_on_floor() else 0.0
	bob_amp = lerpf(bob_amp, clampf(sp/3.3, 0.0, 1.45), 1.0-exp(-8.0*d))
	var stride := 0.95 if is_crouched() else (1.95 if sprinting else 1.42)
	bob += sp*d*PI/stride
	# очі, присід, приземлення
	_eye = lerpf(_eye, EYE_C if is_crouched() else EYE, 1.0-exp(-9.0*d))
	_land_v += (-_land*130.0 - _land_v*15.0)*d; _land += _land_v*d
	var k := bob_amp*(1.0-aim_amount*0.75)
	var by := -absf(sin(bob))*0.030*k + 0.012*k
	var bx := cos(bob)*0.016*k
	if dead: _death(d); return
	head.position = head.position.lerp(Vector3(bx, _eye + by + _land, 0), 1.0-exp(-22.0*d))
	# віддача: пружина
	_punch_v += (-_punch*90.0 - _punch_v*13.0)*d; _punch += _punch_v*d
	_hurt_roll = lerpf(_hurt_roll, 0.0, 1.0-exp(-5.0*d))
	var strafe := (global_basis.inverse()*velocity).x if not frozen else 0.0
	_roll = lerpf(_roll, -strafe*0.0045, 1.0-exp(-7.0*d))
	var br := sin(G.t*1.1)*0.0016 + sin(G.t*0.63)*0.001
	head.rotation = Vector3(clampf(pitch + _punch.x + br*(1.0-aim_amount), -1.54, 1.54), _punch.y, _roll + _hurt_roll + cos(bob)*0.0035*k)
	look_vel = look_vel.lerp(Vector2.ZERO, 1.0-exp(-11.0*d))
	var want_aim := 0.0
	if _can() and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not sprinting: want_aim = 1.0
	if _act == "aim" and _act_t <= 0.0 and G.game.shot_mode: want_aim = 1.0
	if _act.begins_with("fight") and _act_t <= 0.0 and G.game.shot_mode: want_aim = _auto_fight(d)
	if not w.can_aim(): want_aim = 0.0
	aim_amount = move_toward(aim_amount, want_aim, d*(4.6 if want_aim > 0 else 5.5))
	var e := aim_amount*aim_amount*(3.0-2.0*aim_amount)
	cam.fov = lerpf(cam.fov, lerpf(fov_base + (5.0 if sprinting else 0.0), w.aim_fov(), e), 1.0-exp(-14.0*d))
	if _hold.is_empty(): w.tick(d)
	else:      # лише для знімків: застигла поза дії
		for i in 8:
			w.set(_hold[0], _hold[1]); w.set("st", _hold[2]); w.tick(0.04)
			if _hold[2] == "reload" or _hold[2] == "cycle": w.set("stt", _hold[1])
	# ліхтар трохи відстає від погляду
	if light_on:
		_light_node.rotation = _light_node.rotation.lerp(Vector3(-look_vel.y*0.5 - _punch.x*0.6, -look_vel.x*0.5, 0), 1.0-exp(-10.0*d))
		_light.light_energy = 7.0*(1.0 - 0.06*sin(G.t*31.0)*float(fmod(G.t, 7.3) < 0.25))
	_use_scan(d)
	_vitals(d)

func add_recoil(p: float, y: float):
	_punch_v += Vector2(p*17.0, y*17.0); pitch = clampf(pitch + p*0.28, -1.48, 1.48)

func _vitals(d):
	if _heal_t >= 0.0:
		_heal_t += d
		if _heal_t > 1.5: _heal_t = -1.0; heal(55.0); rad = maxf(0.0, rad - 12.0)
	if rad > 60.0 and G.moment != 6:
		hp -= d*(0.25 + (rad-60.0)*0.03)
		if hp <= 0.0: _die()
	if rad > 25.0:
		_gg_t -= d
		if _gg_t <= 0.0: _gg_t = randf_range(0.2, 9.0)/(1.0+rad*0.05); if G.sfx: G.sfx.play("geiger%d" % randi_range(1,3), null, -16.0)
	if hp < 35.0 and not dead:
		_heart_t -= d
		if _heart_t <= 0.0: _heart_t = 0.95; if G.sfx: G.sfx.play("heart", null, -6.0)
	if stamina < 35.0:
		_breath_t -= d
		if _breath_t <= 0.0: _breath_t = 2.1; if G.sfx: G.sfx.play("breath_run", null, -10.0)

# ---------- здоров'я ----------
func hurt(dmg: float, from_pos = null, kind := "bullet"):
	if dead or rewinding or hp <= 0.0 or G.moment == 6: return
	hp -= dmg
	if G.hud and from_pos is Vector3: G.hud.damage(from_pos)
	if G.sfx and dmg > 1.0: G.sfx.play("hurt%d" % randi_range(1,2), null, -5.0, randf_range(0.95,1.05))
	if G.game and dmg > 1.0: G.game.shake(clampf(dmg*0.025, 0.15, 1.0))
	if dmg > 1.0:
		_hurt_roll += randf_range(-1,1)*0.05 + signf(randf()-0.5)*0.03; _punch_v += Vector2(randf_range(-0.6,0.9), randf_range(-0.8,0.8))
	if from_pos is Vector3 and kind in ["trap","claw"]:
		var v: Vector3 = global_position - from_pos; v.y = 0
		_kick = (v.normalized() if v.length() > 0.05 else global_basis.z)*(8.0 if kind == "trap" else 4.5)
	if hp <= 0.0: _die()

func heal(x: float): hp = minf(max_hp, hp + x)
func add_rad(x: float): rad = clampf(rad + x, 0.0, 100.0)

func use_medkit():
	if medkits <= 0 or _heal_t >= 0.0 or dead: 
		if medkits <= 0 and G.hud: G.hud.hint("Аптечок більше нема", 1.6)
		return
	if hp >= max_hp - 0.5 and rad < 5.0:
		if G.hud: G.hud.hint("Поки що цілий", 1.4)
		return
	medkits -= 1; _heal_t = 0.0; w.medkit()
	if G.sfx: G.sfx.play("bandage", null, -2.0)

func _die():
	if dead: return
	hp = 0.0; dead = true; _dead_t = 0.0; aim_amount = 0.0
	if G.sfx: G.sfx.play("hurt2", null, 0.0, 0.8); G.sfx.play("land", null, 0.0, 0.8)
	if G.hud and has_find: G.hud.hint("Q — вчорашок: повернутися", 2.4)

func _death(d):
	var a := _dead_t; _dead_t += d
	var f := clampf(_dead_t/0.75, 0, 1); f = f*f*(3.0-2.0*f)
	var b := maxf(0.0, sin(clampf((_dead_t-0.75)/0.35,0,1)*PI))*0.05
	head.position = Vector3(0.25*f, lerpf(_eye, 0.24, f) + b, -0.1*f)
	head.rotation = Vector3(lerpf(pitch, 0.12, f), 0, lerpf(0, -1.25, f) + b*0.6)
	w.tick(d); w.position.y = -f*0.25
	cam.fov = lerpf(cam.fov, fov_base, 0.1)
	var T := 2.7 if has_find else 2.0
	if a < 0.7 and _dead_t >= 0.7 and G.hud: G.hud.fade(0.94, T-0.9)
	if a < T and _dead_t >= T and G.game: G.game.jump(G.moment)

# ---------- «вчорашок» ----------
func _record():
	_buf_n += 1
	if _buf_n % 3 != 0 or dead or frozen: return
	_buf.append([global_position, rotation.y, pitch, hp, is_crouched()])
	if _buf.size() > 100: _buf.pop_front()

func rewind():
	if rewinding or not has_find: return
	if _buf.size() < 12: return
	rewinding = true; dead = false
	_rw = {"t": 0.0, "last": Time.get_ticks_usec(), "s": _buf.duplicate(), "hr": head.rotation, "hp": hp, "gh": 0.0}
	_cap.disabled = true; velocity = Vector3.ZERO; _punch = Vector2.ZERO; _punch_v = Vector2.ZERO
	Engine.time_scale = 0.12
	_rw_layer.visible = true
	if G.sfx: G.sfx.play("rewind", null, 2.0)
	if G.hud:
		G.hud.hint("", 0.0)
		if _dead_t > 0.0: G.hud.fade(0.0, 0.05)
	w.stone(true)

func _rewind_step(_d):
	var now := Time.get_ticks_usec(); var d := minf((now - int(_rw.last))/1e6, 0.05); _rw.last = now
	_rw.t += d
	var hold := 0.16; var T := 0.78
	var x := clampf((_rw.t-hold)/T, 0, 1); var e := x*x*x*(x*(x*6.0-15.0)+10.0)
	var b: Array = _rw.s
	var fi := (1.0-e)*(b.size()-1); var i := int(fi); var fr := fi-i
	var A: Array = b[i]; var B: Array = b[mini(i+1, b.size()-1)]
	global_position = A[0].lerp(B[0], fr)
	rotation.y = lerp_angle(A[1], B[1], fr); pitch = lerpf(A[2], B[2], fr)
	_eye = lerpf(_eye, EYE_C if A[4] else EYE, 0.2)
	head.position = head.position.lerp(Vector3(0,_eye + sin(e*46.0)*0.018,0), 0.35); head.rotation = Vector3(lerp_angle(head.rotation.x, pitch, 0.4), 0, lerpf(_rw.hr.z*(1.0-e), sin(e*PI)*0.10, 0.6))
	var k := smoothstep(0.0, hold, _rw.t)*(1.0-smoothstep(hold+T-0.05, hold+T+0.28, _rw.t))
	cam.fov = lerpf(fov_base, 104.0, k*sin(clampf(x*1.05,0,1)*PI)) - 6.0*smoothstep(0.0,hold,_rw.t)*(1.0-x)
	_rw_mat.set_shader_parameter("k", k); _rw_mat.set_shader_parameter("t", _rw.t)
	hp = lerpf(maxf(_rw.hp, 1.0), b[0][3], e)
	w.tick(d)
	if _rw.t > hold+T+0.28: _rewind_end(b[0])
	elif x >= 1.0 and Engine.time_scale < 1.0: Engine.time_scale = 1.0; _cap.disabled = false

func _rewind_end(s0):
	rewinding = false; Engine.time_scale = 1.0; _rw_layer.visible = false; _cap.disabled = false; _dead_t = 0.0; _rw = {}
	max_hp = maxf(20.0, max_hp - 10.0); hp = clampf(s0[3], 1.0, max_hp); add_rad(18.0)
	velocity = Vector3.ZERO; _buf.clear(); w.stone(false); w.position.y = 0.0
	if G.sfx: G.sfx.play("geiger2", null, -6.0)
	if G.hud and not (G.story and G.story.get("find_free") == true): G.hud.hint("П'ять секунд повернуто. Ціна: мінус 10 міцності, +18 радіації", 4.0)
	reset_physics_interpolation()

# ---------- взаємодія ----------
func _use_scan(d):
	_use_t -= d
	if _use_t > 0.0: return
	_use_t = 0.12
	var best = null
	if _can() or _act.begins_with("hunt"):
		var sp := get_world_3d().direct_space_state
		var a := cam.global_position; var f := -cam.global_basis.z
		var q := PhysicsRayQueryParameters3D.create(a, a + f*2.4, 1|16); q.collide_with_areas = true; q.exclude = [get_rid()]
		var h := sp.intersect_ray(q)
		if h and h.collider.collision_layer & 16: best = h.collider
		if best == null:
			var sq := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = 0.85; sq.shape = s
			sq.transform = Transform3D(Basis(), a + f*1.45); sq.collision_mask = 16; sq.collide_with_areas = true
			var bd := 0.72
			for r in sp.intersect_shape(sq, 8):
				var c = r.collider
				var v: Vector3 = c.global_position - a
				var dt := v.normalized().dot(f)
				if v.length() < 2.9 and dt > bd:
					var wq := PhysicsRayQueryParameters3D.create(a, c.global_position, 1)
					var wh := sp.intersect_ray(wq)
					if wh and wh.position.distance_to(c.global_position) > 0.6: continue
					bd = dt; best = c
	if best and not _user(best): best = null
	_use_target = best
	if best:
		var u = _user(best)
		var pr: String = str(best.get_meta("prompt", u.get_meta("prompt", "взяти")))
		if G.hud: G.hud.hint(pr if pr.begins_with("E") or pr.begins_with("[") else "E — " + pr, 0.35)

func _user(n):
	while n and n != self:
		if n.has_method("use"): return n
		n = n.get_parent()
	return null

func _use():
	_use_t = 0.0; _use_scan(0.0)
	if _use_target and is_instance_valid(_use_target):
		var u = _user(_use_target)
		if u: u.use(); w.nudge()

# ---------- шишка ----------
func spawn_cone():
	if cones <= 0: return
	cones -= 1
	var c := Cone.new(); c.pl = self
	c.collision_layer = 8; c.collision_mask = 1; c.mass = 0.08; c.continuous_cd = true; c.gravity_scale = 1.0; c.linear_damp = 0.05
	var pm := PhysicsMaterial.new(); pm.bounce = 0.32; pm.friction = 0.9; c.physics_material_override = pm
	var cs := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = 0.035; cs.shape = s; c.add_child(cs)
	var m := MeshInstance3D.new(); m.mesh = _cone_mesh; m.scale = Vector3.ONE*1.7; c.add_child(m)
	c.add_to_group("thrown")
	(G.game if G.game else get_parent()).add_child(c)
	var f := -cam.global_basis.z
	c.global_position = cam.global_position + cam.global_basis*Vector3(-0.12, 0.04, -0.45)
	c.linear_velocity = f*13.6 + Vector3.UP*3.5 + velocity*0.7     # дуга: з 13 м влітає просто в серце завмерті
	c.angular_velocity = Vector3(randf_range(-9,9),randf_range(-9,9),randf_range(-14,-4))
	_thrown.append(c)
	if _thrown.size() > 24:
		var o = _thrown.pop_front()
		if is_instance_valid(o): o.queue_free()
	if G.sfx: G.sfx.play("throw", null, -5.0)

func _do_act():
	if _act.begins_with("hold_"):    # hold_<cycle|reload|thr|med>_<час>
		var q := _act.split("_"); var t := float(q[2])
		w._reset_parts(); w._hideprops(); w.thr = -1.0; w.med = -1.0
		if q[1] in ["thr","med"]: _hold = [q[1], t, ""]
		else:
			_hold = ["stt", t, q[1]]; w.rl = {"n": 3, "i": 0, "empty": true, "stop": false}
		return
	_hold = []
	match _act:
		"fire": w.trigger()
		"reload": w.spend(3); w.reload()
		"throw": w.throw_cone()
		"light": light(true)
		"pos", "walk": print("гравець: ", global_position, " v=", velocity, " підлога=", is_on_floor(), " поверхня=", _surf(), " присів=", is_crouched())
		"rewind":
			has_find = true
			_buf.clear()
			for i in 100: _buf.append([global_position + global_basis.z*(100-i)*0.06, rotation.y + (100-i)*0.004, 0.0, 100.0, false])
			rewind()
		"medkit": hp = 40.0; use_medkit()
		"take": if G.trap: G.trap.take_find()
		"dead": hurt(500.0, global_position + Vector3.FORWARD, "bullet")
		"rifle","pistol","loza","shotgun": w.select(_act, true)

# лише для знімків (--act=runto): сам біжить у сховище з витривалістю гравця
var _ar := PackedVector3Array()
var _ar_i := 0
# автобій для знімків: --act=fight | fight_shotgun | fight_pistol (сам цілиться, стріляє, перезаряджає)
var _af_t := 0.0
func _auto_fight(d: float) -> float:
	var want := _act.get_slice("_", 1) if _act.contains("_") else "rifle"
	if w.cur != want and w.next == "": w.select(want)
	if G.squad == null: return 0.0
	var o := cam.global_position; var best = null; var bd := INF
	for m in G.squad.men:
		if not m.h.alive: continue
		var c: Vector3 = m.h.chest_pos(); var q := PhysicsRayQueryParameters3D.create(o, c, 1)
		var v := c-o; var k: float = v.length()+absf(wrapf(atan2(-v.x, -v.z)-rotation.y, -PI, PI))*14.0
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty() and k < bd: bd = k; best = m
	if best == null: _af_t = 0.0; if w.st == "" and w.mag.get(w.cur, 9) < 3: w.reload()
	if best == null: return 0.0
	var t: Vector3 = best.h.chest_pos()-o
	var yw := wrapf(atan2(-t.x, -t.z)-rotation.y, -PI, PI); var pt := atan2(t.y, Vector2(t.x,t.z).length())
	rotation.y += yw*(1.0-exp(-5.0*d)); pitch = lerpf(pitch, pt, 1.0-exp(-5.0*d)); look_vel += Vector2(-yw, pt-pitch)*d*0.6
	_af_t = _af_t+d if absf(yw) < 0.02 else 0.0
	if _af_t > 0.3 and aim_amount > 0.95: w.trigger()
	return 1.0

var _ar_t := -1.0
var _ar_d := 0.0
func _auto_run(d: float) -> Vector3:
	if _ar_t < 0.0:
		_ar = G.path(global_position, Vector3(39.0, 0.1, 58)); _ar.append(Vector3(43.4, 0.1, 58)); _ar.append(Vector3(48.8, 0.1, 58.2)); _ar_i = 0; _ar_t = 0.0; _ar_d = 0.0
	if _ar_i >= _ar.size():
		rotation.y = lerp_angle(rotation.y, deg_to_rad(70.0 if G.t - _ar_d < 4.0 else -75.0), 1.0-exp(-3.0*d)); return Vector3.ZERO
	_ar_t += d
	var v := _ar[_ar_i]-global_position; v.y = 0.0
	if v.length() < 0.55:
		_ar_i += 1
		if _ar_i >= _ar.size(): print("добіг за %.1f с, пройшов %.0f м, буря %.1f" % [_ar_t, _ar_d, G.weather.storm_t if G.weather else 0.0]); _ar_d = G.t
		return Vector3.ZERO
	if fmod(_ar_t, 2.0) < d: print("біг %.0f с: %s v=%.1f сили=%.0f" % [_ar_t, global_position, Vector2(velocity.x, velocity.z).length(), stamina])
	rotation.y = lerp_angle(rotation.y, atan2(-v.x, -v.z), 1.0-exp(-5.0*d))
	sprinting = not _exhaust; _ar_d += Vector2(velocity.x, velocity.z).length()*d
	return v.normalized()*(5.7 if sprinting else 3.3)

# для зйомки: сам повільно йде коридором до ключа й назад; hunt — лише дивиться, huntfire — відстрілюється, huntrun — тікає
var _ht := 0.0
var _hr := 0.0
var _hs := 0
var _hp := PackedVector3Array()
func _auto_hunt(d: float) -> Vector3:
	if _acts.is_empty() and _ar_t < 0.0: _ar_t = 0.0; _ht = 0.0; _hs = 0; _hp = PackedVector3Array(); w.select("shotgun", true)
	_ht += d; _hr -= d
	if G.game.args.has("hs"): _hsheet()
	var to := Vector3(-47.0, 0.1, -56.2) if _hs == 0 else Vector3(-21.0, 0.1, -50)
	if _hp.is_empty() or _hr <= 0.0:
		_hr = 1.0; _hp = G.path(global_position, to)
	while _hp.size() > 0 and Vector2(_hp[0].x-global_position.x, _hp[0].z-global_position.z).length() < 0.4: _hp.remove_at(0)
	var v := (_hp[0] if _hp.size() > 0 else to)-global_position; v.y = 0.0
	var l = G.beasts.luna if G.beasts else null
	var aim := v; var see := false
	if l and l.visible and l.los:
		see = true; aim = l.global_position+Vector3.UP*0.35-cam.global_position
	elif _hs == 0 and Vector2(to.x-global_position.x, to.z-global_position.z).length() < 1.2:
		aim = Vector3(-47.0, 0.94, -57.05)-cam.global_position
		if _hr > 0.9: _use()
		if G.interior and G.interior.has_key: _hs = 1; _hp = PackedVector3Array(); print("ключ узято %.1f" % _ht)
	if aim.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-aim.x, -aim.z), 1.0-exp(-(6.0 if see else 3.0)*d))
		var pt := atan2(aim.y, Vector2(aim.x, aim.z).length()) if aim != v else -0.10
		pitch = lerpf(pitch, pt, 1.0-exp(-6.0*d))
	if see and _act == "huntfire" and l.lit > 0.45 and l.state != 7: w.trigger()
	if _act == "huntrun" and l and l.shown: _hs = 1; sprinting = true; return v.normalized()*5.7
	if see and _act == "hunt": return -v.normalized()*0.6 if l.state == 5 else Vector3.ZERO
	return v.normalized()*(1.6 if _hs == 0 else 3.3)

# аркуш 4×5 кадрів за часом гри: --hs=початок:крок
var _himg: Image
var _hn := 0
var _hev := {}
func _hsheet():
	var q: PackedStringArray = G.game.args.hs.split(":")
	var l = G.beasts.luna; var ev := ""
	if l.state == 2 and l.st > 0.45: ev = "show"
	if l.state == 5: ev = "leap" if not l.clawed and l.hop > 0.45 else ("claw" if l.clawed and l.st > 1.66 else "")
	if ev != "" and not _hev.has(ev) and _hn < 20: _hev[ev] = get_viewport().get_texture().get_image()
	if _hn >= 20 or _ht < float(q[0])+_hn*float(q[1]): return
	if _himg == null: _himg = Image.create(1920, 1350, false, Image.FORMAT_RGB8)
	var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(480, 270, Image.INTERPOLATE_BILINEAR)
	_himg.blit_rect(im, Rect2i(0, 0, 480, 270), Vector2i(_hn%4*480, _hn/4*270)); _hn += 1
	print("кадр %d: %.1f с луна=%s hp=%.0f" % [_hn, _ht, G.beasts.luna.state if G.beasts else -1, hp])
	if _hn == 20: for e in _hev: _hev[e].save_png("res://%s_%s.png" % [G.game.args.get("out", "shots/h"), e])
	if _hn == 20: _himg.save_png("res://%s_sheet.png" % G.game.args.get("out", "shots/h"))
