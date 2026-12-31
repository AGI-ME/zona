extends Node3D
# Завмерті (невидимі пастки), знахідка-вчорашок і логіка приладу «Лоза»
signal found
signal caught(what: Node, pos: Vector3)
signal shattered(pos: Vector3)

const HOLD := 1.6
const COOL := 1.2
const TRAPS_A := [[Vector3(0, 1.2, 50), 1.7], [Vector3(-2.6, 1.2, 45), 1.5], [Vector3(2.4, 1.2, 43.5), 1.6], [Vector3(0.2, 1.2, 39), 1.5]]
const TRAPS_B := [[Vector3(-34, 1.2, 19), 1.6], [Vector3(-44, 1.2, 22), 1.7], [Vector3(-48, 1.2, 29.5), 1.5]]
const FIND_POINTS := [Vector3(-52, 0, 12), Vector3(-46, 0, 33), Vector3(-56, 0, 26), Vector3(-38, 0, 8)]
const N_LEAF := 7
const N_DROP := 26
const N_SHARD := 280

var traps := []          # {pos,r,set,state,t,vict,mat,leaf0,wob}
var find: Node3D         # сама знахідка
var find_pos := Vector3.ZERO
var find_taken := true
var active := false
var loza_on := false

var _leaf_mm: MultiMesh
var _drop_mm: MultiMesh
var _leaf_base := []
var _leaf_vel := []
var _bursts := []
var _bi := 0
var _lens := []
var _shocks := []
var _light: OmniLight3D
var _light_e := 0.0
var _hums := []
var _find_mat: ShaderMaterial
var _find_light: OmniLight3D
var _find_core: Node3D
var _up_mm: MultiMesh
var _up_dat := []
var _up_node: MultiMeshInstance3D
var _reveal := 0.0
var _tick_t := 0.0
var tick_at := -9.0
var _take_t := -1.0
var _halo: MeshInstance3D
var _tone: Node
var _tone_at: Node3D
var _find_hum
var _pl_hold := -1.0
var _pl_trap := {}
var _pl_imm := 0.0
var _mounds: Node3D
var _last_find := -1
var _rng := RandomNumberGenerator.new()

const GLASS := "
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, specular_schlick_ggx;
uniform vec3 origin; uniform float prog = 0.0; uniform float strain = 0.0;
varying vec3 wp;
vec3 h3(vec3 p){ p = vec3(dot(p,vec3(127.1,311.7,74.7)),dot(p,vec3(269.5,183.3,246.1)),dot(p,vec3(113.5,271.9,124.6))); return fract(sin(p)*43758.5453); }
void vertex(){ VERTEX += NORMAL*0.0; wp = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
	float d = distance(wp, origin);
	float e = 1.0 - smoothstep(prog-0.22, prog, d);
	float band = smoothstep(prog-0.35, prog-0.05, d)*e;
	vec3 q = wp*7.0; vec3 ip = floor(q); vec3 fp = fract(q);
	float a = 9.0, b = 9.0;
	for(int x=-1;x<=1;x++) for(int y=-1;y<=1;y++) for(int z=-1;z<=1;z++){
		vec3 g = vec3(float(x),float(y),float(z)); vec3 r = g + h3(ip+g) - fp; float l = dot(r,r);
		if(l<a){ b=a; a=l; } else if(l<b) b=l; }
	float crack = 1.0 - smoothstep(0.0, 0.05+strain*0.06, sqrt(b)-sqrt(a));
	float fr = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0), 2.2);
	ALBEDO = mix(vec3(0.62,0.72,0.74), vec3(0.92,0.97,1.0), clamp(fr+crack*0.7,0.0,1.0));
	ROUGHNESS = 0.06; SPECULAR = 0.9; METALLIC = 0.0;
	EMISSION = vec3(0.65,0.82,0.86)*(band*0.9 + crack*(0.10+0.55*strain) + fr*0.16);
	ALPHA = e*clamp(0.52 + fr*0.40 + crack*(0.25+0.3*strain) + band*0.3, 0.0, 0.97);
}"

const LENS := "
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D scr : hint_screen_texture, repeat_disable, filter_linear;
uniform float amt = 0.0; uniform float thin = 0.0;
void fragment(){
	float f = clamp(dot(NORMAL,VIEW),0.0,1.0);
	float rim = pow(1.0-f, mix(1.6, 3.0, thin));
	float body = mix(1.0, smoothstep(0.75, 0.1, f), thin);
	vec2 o = NORMAL.xy*vec2(1.0,-1.0)*rim*0.055*amt;
	vec3 c = vec3(texture(scr, SCREEN_UV-o*1.05).r, texture(scr, SCREEN_UV-o).g, texture(scr, SCREEN_UV-o*0.95).b);
	float edge = smoothstep(0.0, mix(0.75, 0.30, thin), f);
	ALBEDO = c*(1.0 + rim*0.35*amt) + vec3(0.04,0.055,0.06)*rim*amt;
	ALPHA = clamp(amt*body*edge, 0.0, 1.0);
}"

const HAZE := "
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D scr : hint_screen_texture, repeat_disable, filter_linear;
varying vec3 lp;
void vertex(){ lp = VERTEX; }
void fragment(){
	// саме лише тремтіння повітря: до краю кулі зсув і видимість сходять на нуль
	float f = clamp(dot(NORMAL,VIEW),0.0,1.0);
	float m = smoothstep(0.35,1.0,f); m *= m*(1.0-smoothstep(8.0,14.0,length(VERTEX)));
	vec2 o = vec2(sin(lp.y*15.0+TIME*5.1+sin(lp.x*7.0+TIME*2.3)*1.7), cos(lp.x*12.0-TIME*4.3+lp.y*5.0))*0.0026*m;
	ALBEDO = texture(scr, SCREEN_UV+o).rgb;
	ALPHA = smoothstep(0.0,0.25,m);
}"

const MIST := "
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float amt = 0.0; uniform float sd = 0.0; uniform float fl = -99.0;
varying float wy;
float h(vec2 p){ return fract(sin(dot(p,vec2(12.98,78.23)))*43758.54); }
float n2(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void vertex(){ MODELVIEW_MATRIX = VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*length(MODEL_MATRIX[0].xyz),INV_VIEW_MATRIX[1]*length(MODEL_MATRIX[1].xyz),INV_VIEW_MATRIX[2],MODEL_MATRIX[3]); wy = (INV_VIEW_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.0)).y; }
void fragment(){
	vec2 p = UV*2.0-1.0; float r = length(p);
	float n = n2(p*3.0+sd)*0.6+n2(p*7.5-sd)*0.4;
	ALBEDO = vec3(0.80,0.88,0.90);
	ALPHA = amt*smoothstep(1.0,0.1,r+n*0.45-0.15)*n*smoothstep(fl,fl+0.7,wy);
}"

const STONE := "
shader_type spatial;
uniform float glow = 0.0;
varying vec3 lp;
float h(vec3 p){ return fract(sin(dot(p,vec3(12.98,78.23,37.71)))*43758.54); }
float n3(vec3 p){ vec3 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),
		mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z); }
void vertex(){ lp = VERTEX; }
void fragment(){
	vec3 p = lp*24.0;
	float a = abs(n3(p)-0.5)*2.0; float b = abs(n3(p*2.1+7.0)-0.5)*2.0;
	float vein = pow(1.0-a, 11.0) + 0.4*pow(1.0-b, 14.0);
	float core = pow(clamp(dot(NORMAL,VIEW),0.0,1.0), 2.5);
	float pulse = 0.75 + 0.25*sin(TIME*2.2) + 0.12*sin(TIME*5.3);
	ALBEDO = vec3(0.05,0.043,0.038)*(0.6+n3(p*3.0)*0.8);
	ROUGHNESS = 0.28; SPECULAR = 0.6;
	EMISSION = (vec3(1.0,0.38,0.09)*vein*2.0 + vec3(0.95,0.32,0.08)*core*0.34)*pulse*glow;
}"

func build():
	_rng.seed = 4242
	for s in 2:
		for a in [TRAPS_A, TRAPS_B][s]:
			var p: Vector3 = a[0]; p.y += G.h(p.x, p.z)
			traps.append({pos=p, r=a[1], set=s, state=0, t=0.0, vict=[], mat=null, leaf0=0, wob=0.0, haze=null, on=false})
	_make_leaves()
	_make_haze()
	_make_bursts()
	_make_spikes()
	_light = OmniLight3D.new(); _light.omni_range = 11.0; _light.light_color = Color(0.80, 0.93, 1.0)
	_light.light_energy = 0.0; _light.visible = false; _light.shadow_enabled = false; add_child(_light)
	_make_find()
	_tone_at = Node3D.new(); add_child(_tone_at)
	enter(-1, false)

func _leaf_mesh(size: float) -> ArrayMesh:
	# листок: шість граней уздовж вигнутої жилки
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [[0.0, 0.02, 0.0], [0.22, 0.30, 0.05], [0.5, 0.40, 0.07], [0.78, 0.22, 0.02], [1.0, 0.0, -0.09]]
	for i in rows.size()-1:
		var a = rows[i]; var b = rows[i+1]
		for sx in [-1.0, 1.0]:
			var p0 := Vector3(0, a[2], a[0]-0.5)*size; var p1 := Vector3(0, b[2], b[0]-0.5)*size
			var q0 := Vector3(sx*a[1], a[2]+a[1]*0.35, a[0]-0.5)*size; var q1 := Vector3(sx*b[1], b[2]+b[1]*0.35, b[0]-0.5)*size
			var tri := [p0, q0, q1, p0, q1, p1]
			if sx > 0: tri = [p0, q1, q0, p0, p1, q1]
			for v in tri:
				var shade := 0.72 if absf(v.x) < 0.001 else 1.0
				st.set_color(Color(shade, shade, shade)); st.add_vertex(v)
	# черешок
	for v in [Vector3(-0.012, 0, -0.5), Vector3(0.012, 0, -0.5), Vector3(0, -0.06, -0.78)]:
		st.set_color(Color(0.5, 0.45, 0.4)); st.add_vertex(v*size)
	st.generate_normals()
	return st.commit()

# --- Памороззю назовні: крижані голки, що ростуть зі здобичі ---
const N_NEEDLE := 230
var _spikes := []
func _make_spikes():
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a := i*TAU/4.0; var b := (i+1)*TAU/4.0
		var q0 := Vector3(cos(a), 0, sin(a)); var q1 := Vector3(cos(b), 0, sin(b)); var tp := Vector3(0, 1, 0)
		var nn := (q0+q1).normalized()
		var fc := 1.0 if i%2 == 0 else 0.62     # грані різної ясності — кристал, а не папір
		for v in [q0, tp, q1]:
			st.set_normal(nn); st.set_color(Color(fc, fc, fc) if v == tp else Color(0.42, 0.50, 0.55)*fc); st.add_vertex(v)
	var mesh := st.commit()
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.72, 0.79, 0.81); m.vertex_color_use_as_albedo = true; m.roughness = 0.10; m.metallic_specular = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true; m.emission = Color(0.13, 0.16, 0.17); m.rim_enabled = true; m.rim = 0.6
	mesh.surface_set_material(0, m)
	for i in 3:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = N_NEEDLE
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.visible = false; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-100, -20, -100), Vector3(200, 60, 200)); add_child(mi)
		_spikes.append({n=mi, mm=mm, tr=null, at=[], k=0.0, view=false})

func _grow(tr, n: Node3D, o: Vector3):
	var s = null
	for q in _spikes: if q.tr == null: s = q; break
	if s == null: return
	s.tr = tr; s.k = 0.0; s.at = []
	if n is RigidBody3D:
		for i in 96:
			var d := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
			var l := lerpf(0.05, 0.34, pow(randf(), 2.4))
			s.at.append([o+d*0.02, d, l, 0.0045+l*0.019, randf()*0.45])
	else:
		var c := _body_points(n)
		for i in mini(c.size(), N_NEEDLE):
			# назовні від осі тіла, трохи вгору та назад — наче здуло вітром
			var ax := Vector3(n.global_position.x, c[i].y, n.global_position.z)
			var d := ((c[i]-ax).normalized()*0.9 + Vector3(randf_range(-0.6, 0.6), randf_range(-0.25, 0.8), randf_range(-0.6, 0.6)) + n.global_transform.basis.z*0.35).normalized()
			var l := lerpf(0.05, 0.30, pow(randf(), 2.6))
			s.at.append([c[i].lerp(ax, 0.15), d, l, 0.007+l*0.035, c[i].distance_to(o)/3.2+0.12+randf()*0.25])
	s.mm.visible_instance_count = s.at.size(); _spike_step(s, 0.0); s.n.visible = true

# паморозь по краях погляду, коли застиг сам Тиміш
func _grow_view(tr):
	var c = G.player.cam if "cam" in G.player else null
	var s = null
	for q in _spikes: if q.tr == null: s = q; break
	if s == null or c == null: return
	s.tr = tr; s.k = 0.0; s.at = []; s.view = true
	var h: float = 0.4*tan(deg_to_rad(c.fov*0.5)); var w := h*1.78
	for i in N_NEEDLE:
		var a := randf()*TAU
		var q := Vector2(cos(a), sin(a)); q /= maxf(absf(q.x), absf(q.y))
		var o := Vector3(q.x*w*1.03, q.y*h*1.05, -0.4)
		var dir := (Vector3(randf_range(-0.3, 0.3)*w, randf_range(-0.3, 0.3)*h, -0.4)-o + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.12, 0.05))).normalized()
		var l := lerpf(0.02, 0.15, pow(randf(), 2.4))
		s.at.append([o, dir, l, 0.0016+l*0.024, randf()*0.35])
	s.mm.visible_instance_count = s.at.size(); s.n.global_transform = c.global_transform; _spike_step(s, 0.0); s.n.visible = true

func _spike_step(s, d: float):
	if s.view and G.player: s.n.global_transform = G.player.cam.global_transform
	s.k += d
	if s.k > 1.3 and d > 0.0: return
	for i in s.at.size():
		var a = s.at[i]
		var g: float = clampf((s.k-a[4])/0.55, 0.0, 1.0); g = 1.0-pow(1.0-g, 3.0)
		var y: Vector3 = a[1]; var x := y.cross(Vector3(0.31, 0.2, 0.93)).normalized(); var z := x.cross(y)
		var w: float = maxf(0.0001, a[3]*minf(1.0, g*2.0))
		s.mm.set_instance_transform(i, Transform3D(Basis(x*w, y*maxf(0.0001, a[2]*g), z*w), a[0]))

func _drop_spikes(tr):
	for s in _spikes:
		if s.tr == tr: s.tr = null; s.n.visible = false; s.view = false; s.n.transform = Transform3D()

# Скляна крихта на асфальті під завмерттю — слід тих, хто влетів раніше
func _make_crumbs(mesh: Mesh):
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh
	var k := 0; mm.instance_count = TRAPS_A.size()*34
	for tr in traps:
		if tr.set != 0: continue
		for i in 34:
			var a := _rng.randf()*TAU; var q: float = tr.r*0.85*pow(_rng.randf(), 0.7)
			var x: float = tr.pos.x+cos(a)*q; var z: float = tr.pos.z+sin(a)*q; var sz := lerpf(0.012, 0.05, pow(_rng.randf(), 2.5))
			mm.set_instance_transform(k, Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), a*3.0, _rng.randf_range(-0.3, 0.3))).scaled(Vector3.ONE*sz), Vector3(x, G.h(x, z)+0.02, z)))
			mm.set_instance_color(k, Color(0.70, 0.80, 0.84, 0.8)); k += 1
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _leaf_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.38; m.metallic_specular = 0.55
	return m

func _leaf_col() -> Color:
	return [Color(0.74, 0.58, 0.22), Color(0.62, 0.42, 0.18), Color(0.78, 0.68, 0.30), Color(0.50, 0.34, 0.18), Color(0.58, 0.56, 0.26)][_rng.randi()%5]

func _make_leaves():
	_leaf_mm = MultiMesh.new(); _leaf_mm.transform_format = MultiMesh.TRANSFORM_3D; _leaf_mm.use_colors = true
	var lm := _leaf_mesh(0.105); lm.surface_set_material(0, _leaf_mat()); _leaf_mm.mesh = lm
	_leaf_mm.instance_count = traps.size()*N_LEAF
	_drop_mm = MultiMesh.new(); _drop_mm.transform_format = MultiMesh.TRANSFORM_3D
	var sm := SphereMesh.new(); sm.radius = 0.0045; sm.height = 0.013; sm.radial_segments = 6; sm.rings = 3
	var dm := StandardMaterial3D.new(); dm.albedo_color = Color(0.75, 0.82, 0.84); dm.roughness = 0.05; dm.metallic_specular = 1.0
	dm.emission_enabled = true; dm.emission = Color(0.30, 0.34, 0.35)
	sm.material = dm; _drop_mm.mesh = sm
	_drop_mm.instance_count = traps.size()*N_DROP
	var k := 0; var kd := 0
	for tr in traps:
		tr.leaf0 = k
		var n := _rng.randi_range(5, N_LEAF)
		for i in N_LEAF:
			var a := _rng.randf()*TAU; var rr: float = tr.r*sqrt(_rng.randf())*0.72
			var p: Vector3 = tr.pos + Vector3(cos(a)*rr, _rng.randf_range(-0.55, 0.75), sin(a)*rr)
			var b := Basis.from_euler(Vector3(_rng.randf()*TAU, _rng.randf()*TAU, _rng.randf()*TAU)).scaled(Vector3.ONE*_rng.randf_range(0.75, 1.2))
			if i >= n: b = b.scaled(Vector3.ONE*0.001)
			_leaf_base.append(Transform3D(b, p)); _leaf_vel.append(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)))
			_leaf_mm.set_instance_transform(k, _leaf_base[k]); _leaf_mm.set_instance_color(k, _leaf_col()); k += 1
		for i in N_DROP:
			var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.7, 0.8), _rng.randf_range(-1, 1))
			_drop_mm.set_instance_transform(kd, Transform3D(Basis(), tr.pos + d*tr.r*0.8)); kd += 1
	for mm in [_leaf_mm, _drop_mm]:
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _make_haze():
	var sph := SphereMesh.new(); sph.radius = 1.0; sph.height = 2.0; sph.radial_segments = 24; sph.rings = 12
	for tr in traps:
		var m := ShaderMaterial.new(); m.shader = _sh(HAZE)
		var mi := MeshInstance3D.new(); mi.mesh = sph; mi.material_override = m; mi.scale = Vector3.ONE*tr.r
		mi.position = tr.pos; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 15.0; mi.sorting_offset = -3.0
		add_child(mi); tr.haze = mi
	for i in 2:
		for thin in 2:
			var m := ShaderMaterial.new(); m.shader = _sh(LENS); m.set_shader_parameter("thin", float(thin))
			var mi := MeshInstance3D.new(); mi.mesh = sph; mi.material_override = m; mi.visible = false
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.sorting_offset = -2.0
			add_child(mi)
			(_lens if thin == 0 else _shocks).append({n=mi, m=m, t=-1.0, d=1.0, r=1.0})

var _shaders := {}
func _sh(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new(); s.code = code; _shaders[code] = s
	return _shaders[code]

func _make_bursts():
	# гострий тонкий осколок
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var P := [Vector3(-0.42, 0, -0.35), Vector3(0.55, 0, -0.18), Vector3(-0.08, 0, 0.62)]
	var h := Vector3(0, 0.06, 0)
	var faces := [[P[0]+h, P[1]+h, P[2]+h], [P[2]-h, P[1]-h, P[0]-h]]
	for i in 3:
		var a: Vector3 = P[i]; var b: Vector3 = P[(i+1)%3]
		faces.append([a-h, b-h, b+h]); faces.append([a-h, b+h, a+h])
	for f in faces:
		var nn: Vector3 = (f[2]-f[0]).cross(f[1]-f[0]).normalized()
		for v in f: st.set_normal(nn); st.add_vertex(v)
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.04; m.metallic_specular = 1.0; m.metallic = 0.15
	m.emission_enabled = true; m.emission = Color(0.09, 0.115, 0.12)
	m.rim_enabled = true; m.rim = 0.8
	mesh.surface_set_material(0, m)
	_make_crumbs(mesh)
	for i in 3:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
		mm.mesh = mesh; mm.instance_count = N_SHARD
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.visible = false
		mi.sorting_offset = 200.0     # поверх лінзи ударної хвилі: та бере текстуру екрана без прозорого
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-100, -20, -100), Vector3(200, 60, 200))
		add_child(mi)
		var qm := QuadMesh.new(); qm.size = Vector2(2, 2)
		var mm2 := ShaderMaterial.new(); mm2.shader = _sh(MIST); mm2.set_shader_parameter("sd", i*13.7)
		var mq := MeshInstance3D.new(); mq.mesh = qm; mq.material_override = mm2; mq.visible = false; mq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mq)
		_bursts.append({mist=mq, mk=1.0, n=mi, mm=mm, t=-1.0, p=PackedVector3Array(), v=PackedVector3Array(), ax=PackedVector3Array(), w=PackedFloat32Array(), s=PackedFloat32Array(), e=PackedVector3Array(), cnt=0, floor=0.0})

# --- Знахідка ---------------------------------------------------------------
class FindBody extends StaticBody3D:
	var owner_trap
	func use(): owner_trap.take_find()

func _make_find():
	# місця схованок: горбик із мокрим листям, гнилі корчі над ним
	_mounds = Node3D.new(); add_child(_mounds)
	var st := SurfaceTool.new()
	var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; sm.radial_segments = 18; sm.rings = 10
	st.create_from(sm, 0)
	var arr := st.commit_to_arrays(); var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nz := FastNoiseLite.new(); nz.seed = 5; nz.frequency = 0.9
	for i in vs.size(): vs[i] *= 1.0 + nz.get_noise_3dv(vs[i]*1.6)*0.45
	arr[Mesh.ARRAY_VERTEX] = vs
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st = SurfaceTool.new(); st.create_from(am, 0); st.generate_normals(); st.generate_tangents(); am = st.commit()
	am.surface_set_material(0, G.mat("brown_mud_leaves_01", 2.0, Color(0.62, 0.60, 0.55), 0.5))
	var cyl := CylinderMesh.new(); cyl.top_radius = 0.018; cyl.bottom_radius = 0.06; cyl.height = 1.0; cyl.radial_segments = 6; cyl.rings = 2
	cyl.material = G.mat("bark_brown_02", 1.0, Color(0.42, 0.40, 0.38), 0.6)
	for p in FIND_POINTS:
		var n := Node3D.new(); n.position = Vector3(p.x, G.h(p.x, p.z), p.z); _mounds.add_child(n); n.rotation.y = _rng.randf()*TAU
		for q in [[Vector3(-0.35, -0.05, 0), Vector3(0.75, 0.42, 0.6)], [Vector3(0.45, -0.08, 0.25), Vector3(0.5, 0.30, 0.45)]]:
			var mi := MeshInstance3D.new(); mi.mesh = am; mi.position = q[0]; mi.scale = q[1]; n.add_child(mi); mi.visibility_range_end = 60.0
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = cyl; mm.instance_count = 11
		for i in 11:
			var a := _rng.randf()*TAU; var b := Basis(Vector3.UP, a)*Basis(Vector3.RIGHT, _rng.randf_range(0.6, 1.25))
			var l := _rng.randf_range(0.35, 0.95)
			mm.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(l, l, l)), Vector3(cos(a)*0.1-0.2, 0.32, sin(a)*0.1) + b.y*l*0.35))
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.visibility_range_end = 45.0; n.add_child(mmi)
	# сам камінець
	find = FindBody.new(); find.owner_trap = self; find.collision_layer = 0; find.collision_mask = 0; add_child(find)
	find.set_meta("prompt", "Узяти теплий камінець")
	var cs := CollisionShape3D.new(); var ss := SphereShape3D.new(); ss.radius = 0.5; cs.shape = ss; cs.position.y = 0.45; find.add_child(cs)
	var core := MeshInstance3D.new(); var s2 := SphereMesh.new(); s2.radius = 0.075; s2.height = 0.13; s2.radial_segments = 20; s2.rings = 12
	var ar := s2.get_mesh_arrays(); var v2: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
	for i in v2.size(): v2[i] *= 1.0 + nz.get_noise_3dv(v2[i]*22.0)*0.38
	ar[Mesh.ARRAY_VERTEX] = v2
	var cm := ArrayMesh.new(); cm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	st = SurfaceTool.new(); st.create_from(cm, 0); st.generate_normals(); core.mesh = st.commit()
	_find_mat = ShaderMaterial.new(); _find_mat.shader = _sh(STONE); core.material_override = _find_mat
	core.layers = 1024     # власне світло не засвічує сам камінь
	find.add_child(core); _find_core = core
	_find_light = OmniLight3D.new(); _find_light.light_color = Color(1.0, 0.55, 0.22); _find_light.omni_range = 3.6; _find_light.light_energy = 0.0
	_find_light.light_cull_mask = 0xFFFFF & ~1024
	_find_light.position.y = 0.12; find.add_child(_find_light)
	var hq := QuadMesh.new(); hq.size = Vector2.ONE*1.5
	var hm := StandardMaterial3D.new(); hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; hm.disable_fog = true
	var hg := Gradient.new(); hg.set_color(0, Color(1.0, 0.62, 0.28, 0.75)); hg.set_color(1, Color(1.0, 0.3, 0.05, 0.0)); hg.add_point(0.22, Color(1.0, 0.45, 0.14, 0.3)); hg.add_point(0.55, Color(1.0, 0.36, 0.08, 0.07))
	var ht := GradientTexture2D.new(); ht.gradient = hg; ht.fill = GradientTexture2D.FILL_RADIAL; ht.fill_from = Vector2(0.5, 0.5); ht.fill_to = Vector2(1.0, 0.5); ht.width = 96; ht.height = 96
	hm.albedo_texture = ht; hq.material = hm
	_halo = MeshInstance3D.new(); _halo.mesh = hq; _halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _halo.visible = false; find.add_child(_halo)
	_up_mm = MultiMesh.new(); _up_mm.transform_format = MultiMesh.TRANSFORM_3D; _up_mm.use_colors = true
	var lm := _leaf_mesh(0.085); lm.surface_set_material(0, _leaf_mat()); _up_mm.mesh = lm; _up_mm.instance_count = 34
	for i in 34:
		_up_mm.set_instance_color(i, _leaf_col())
		_up_dat.append([_rng.randf()*TAU, _rng.randf_range(0.18, 0.95), _rng.randf(), _rng.randf_range(0.10, 0.24), _rng.randf_range(0.6, 1.8)])
	_up_node = MultiMeshInstance3D.new(); _up_node.multimesh = _up_mm; _up_node.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 5, 4)); find.add_child(_up_node)
	_up_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Для скриптованого виклику та тестів
func model_stone() -> Node3D:
	var m := MeshInstance3D.new(); m.mesh = _find_core.mesh; m.material_override = _find_mat; return m

func take_find():
	if find_taken: return
	find_taken = true
	find.collision_layer = 0
	if G.player and "has_find" in G.player: G.player.has_find = true
	if G.sfx: G.sfx.play("find_take", find.global_position)
	if G.story and G.story.has_method("say"): G.story.say("find_take")
	if G.hud and G.hud.has_method("hint"):
		G.hud.hint("Q — повернутися туди, де ти був п'ять секунд тому. Ціна: +18 радіації і мінус 10 до міцності тіла", 9.0)
	_stop_find_sounds()
	found.emit()
	if G.story and G.story.has_method("on_found"): G.story.on_found()
	# мить тиші: листя завмирає, тоді камінець летить у долоню, а листя злітає вгору
	_take_t = 0.0
	if G.game and G.game.has_method("shake"): G.game.shake(0.35)

func _take_step(d: float):
	_take_t += d
	var t := _take_t
	var cam = G.player.get("cam") if G.player else null
	var c0 := Vector3(0, 1.08, 0)
	var fly := smoothstep(0.35, 0.80, t)
	var c := c0
	if cam is Camera3D: c = c0.lerp(find.to_local(cam.global_position-cam.global_basis.z*0.45-cam.global_basis.y*0.12-cam.global_basis.x*0.12), fly*fly)
	_find_core.position = c; _halo.position = c
	_find_core.scale = Vector3.ONE*maxf(0.01, lerpf(1.25, 0.35, fly))
	_find_core.visible = t < 0.80
	_halo.visible = t < 0.95
	_halo.scale = Vector3.ONE*(1.0+1.6*smoothstep(0.0, 0.3, t)*(1.0-fly)-0.75*fly)
	_find_light.position = c; _find_light.omni_range = 9.0
	_find_light.light_energy = 6.0*smoothstep(0.0, 0.12, t)*(1.0-smoothstep(0.5, 1.7, t))
	if t >= 0.72 and t-d < 0.72 and G.player and G.player.get("w") and G.player.w.has_method("stone") and G.player.get("rewinding") != true: G.player.w.stone(true)
	if t >= 2.6 and t-d < 2.6 and G.player and G.player.get("w") and G.player.w.has_method("stone") and G.player.get("rewinding") != true: G.player.w.stone(false)
	var up := maxf(0.0, t-0.35)
	for i in _up_dat.size():
		var u = _up_dat[i]
		var k: float = fposmod(u[2] + _take_g*u[3], 1.0)
		var a: float = u[0] + k*2.6 + up*(2.0+u[4])
		var r: float = u[1]*(1.0+up*1.3)
		var p := Vector3(cos(a)*r, -0.1 + k*2.2 + up*up*(3.0+u[4]*2.5), sin(a)*r)
		var b := Basis.from_euler(Vector3(up*7.0*u[4]+u[0], a*1.3, up*5.0)).scaled(Vector3.ONE*maxf(1.35*(1.0-smoothstep(1.4, 2.3, t)), 0.001))
		_up_mm.set_instance_transform(i, Transform3D(b, p))
	if t > 2.7: _take_t = -1.0; find.visible = false; _find_core.visible = true
var _take_g := 0.0

func _stop_find_sounds():
	if _tone and is_instance_valid(_tone):
		if G.sfx and G.sfx.has_method("stop_loop"): G.sfx.stop_loop(_tone)
		else: _tone.queue_free()
	_tone = null
	if _find_hum and is_instance_valid(_find_hum):
		if G.sfx and G.sfx.has_method("stop_loop"): G.sfx.stop_loop(_find_hum)
		else: _find_hum.queue_free()
	_find_hum = null

func enter(m: int, jumped: bool):
	active = m >= 0 and m <= 2
	visible = active
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	var k := 0; var kd := 0
	for tr in traps:
		_release(tr)
		tr.on = (tr.set == 0 and m <= 2) or (tr.set == 1 and m == 2)
		tr.on = tr.on and active
		tr.state = 0; tr.t = 0.0; tr.wob = 0.0; tr.haze.visible = tr.on
		for i in N_LEAF:
			_leaf_mm.set_instance_transform(k, _leaf_base[k] if tr.on else Transform3D(Basis().scaled(Vector3.ONE*0.0001), Vector3(0, -50, 0))); k += 1
	for b in _bursts: b.t = -1.0; b.n.visible = false; b.mist.visible = false
	for l in _lens+_shocks: l.t = -1.0; l.n.visible = false
	_light.visible = false; _light_e = 0.0
	if _pl_hold >= 0.0 and G.player and "frozen" in G.player: G.player.frozen = false
	_pl_hold = -1.0; _pl_imm = 0.0
	for hn in _hums:
		if is_instance_valid(hn):
			if G.sfx and G.sfx.has_method("stop_loop"): G.sfx.stop_loop(hn)
	_hums.clear()
	if active and G.sfx and G.sfx.has_method("loop_at"):
		for tr in traps:
			if not tr.on: continue
			var s = G.sfx.loop_at("trap_hum", tr.pos, -17.0)
			if s is AudioStreamPlayer3D: s.max_distance = 7.0; s.unit_size = 1.6
			if s: _hums.append(s)
	# знахідка
	_stop_find_sounds()
	_mounds.visible = m == 1 or m == 2
	loza_on = m == 2
	find_taken = m != 2
	find.visible = m == 2
	find.collision_layer = 0
	_take_t = -1.0; _find_core.visible = true; _halo.visible = false; _find_light.omni_range = 5.0
	_reveal = 0.0; _find_light.light_energy = 0.0; _find_core.scale = Vector3.ONE*0.01; _find_mat.set_shader_parameter("glow", 0.0)
	if m == 2:
		var i := randi()%FIND_POINTS.size()
		if i == _last_find: i = (i+1)%FIND_POINTS.size()
		var bt := OS.get_environment("BT")
		if bt.begins_with("find"):     # лише для знімків: BT=find3 — за три метри від знахідки
			i = 3; var bd := maxf(float(bt.substr(4)), 1.8)
			if G.player and G.player.has_method("teleport"): G.player.teleport(FIND_POINTS[3]+Vector3(0.707, 0, 0.707)*bd, 45.0)
		if bt == "camp" and G.player and G.player.has_method("teleport"): G.player.teleport(Vector3(-12.9, 0.1, 30.2), 12.0)
		_last_find = i
		var p: Vector3 = FIND_POINTS[i]
		find_pos = Vector3(p.x, G.h(p.x, p.z)+0.18, p.z)
		find.position = find_pos
		if G.player and "has_find" in G.player: G.player.has_find = false
		if not jumped and G.player:
			for f in ["hold_loza", "equip_loza"]:
				if G.player.has_method(f): G.player.call(f, true); break

func loza_state() -> Dictionary:
	# angle: рад, >0 — знахідка праворуч від погляду; power 0..1; dist, м
	if find_taken or not loza_on or not G.player: return {angle=0.0, power=0.0, dist=999.0}
	var c: Node3D = G.player.cam if ("cam" in G.player and G.player.cam) else G.player
	var to := find_pos - c.global_position; to.y = 0.0
	var f := -c.global_transform.basis.z; f.y = 0.0
	if f.length() < 0.01 or to.length() < 0.01: return {angle=0.0, power=1.0, dist=to.length()}
	var a := -f.signed_angle_to(to, Vector3.UP)
	return {angle=a, power=clampf(1.0-to.length()/38.0, 0.04, 1.0), dist=to.length()}

func _find_process(d):
	var s := loza_state()
	# тіканка: що ближче, то частіше; тон вищий, коли стрілка по центру
	var align := clampf(1.0-absf(s.angle)/1.4, 0.0, 1.0)
	_tick_t -= d*(1.0 if align > 0.15 else 0.6)
	if _tick_t <= 0.0:
		_tick_t = lerpf(1.25, 0.07, pow(s.power, 1.5))*lerpf(1.5, 1.0, align)
		tick_at = G.t
		if G.sfx: G.sfx.play("loza_tick", null, lerpf(-16.0, -6.0, s.power), lerpf(0.85, 1.25, align))
	if G.player and "cam" in G.player and G.player.cam:
		_tone_at.global_position = G.player.cam.global_position - G.player.cam.global_transform.basis.z*0.5 - Vector3(0, 0.3, 0)
	if _tone == null and G.sfx and G.sfx.has_method("loop_at"): _tone = G.sfx.loop_at("loza_tone", _tone_at, -24.0)
	if _tone and is_instance_valid(_tone) and "pitch_scale" in _tone:
		_tone.pitch_scale = lerpf(_tone.pitch_scale, 0.6 + 0.75*align*align + 0.35*s.power, 1.0-exp(-d*8.0))
		_tone.volume_db = lerpf(_tone.volume_db, lerpf(-38.0, -17.0, pow(align, 1.5))+s.power*4.0, 1.0-exp(-d*8.0))
	# проявлення
	var near := false
	if G.player: near = Vector2(G.player.global_position.x-find_pos.x, G.player.global_position.z-find_pos.z).length() < 5.0
	if near and _reveal <= 0.0:
		_reveal = 0.001; find.collision_layer = 16
		if G.sfx and G.sfx.has_method("loop_at"): _find_hum = G.sfx.loop_at("find_hum", find, -6.0)
	if _reveal > 0.0: _reveal = minf(1.0, _reveal+d*0.9)
	var e := smoothstep(0.0, 1.0, _reveal)
	var hail := 1.0-smoothstep(9.0, 15.0, float(s.dist))     # листя над травою видно ще здалеку
	_take_g = G.t
	# ще не проявлений — лише ледь теплий відблиск між корчами
	_find_core.scale = Vector3.ONE*maxf(0.01, e*1.25)
	_find_core.position = Vector3(0, e*1.08 + sin(G.t*1.3)*0.03*e, 0)
	_find_core.rotation = Vector3(G.t*0.21, G.t*0.5, 0)
	_find_mat.set_shader_parameter("glow", e)
	_halo.visible = e > 0.02; _halo.position = _find_core.position; _halo.scale = Vector3.ONE*e*(0.92+0.10*sin(G.t*2.2)+0.04*sin(G.t*5.3))
	_find_light.position = Vector3(0, maxf(_find_core.position.y, 0.4), 0)
	_find_light.light_energy = (0.12 + hail*0.5 + e*2.2)*(0.88+0.12*sin(G.t*2.2))
	for i in _up_dat.size():
		var u = _up_dat[i]
		var k: float = fposmod(u[2] + G.t*u[3], 1.0)
		var on := smoothstep(0.0, 0.1, k)*(1.0-smoothstep(0.8, 1.0, k))
		on *= 1.35*(maxf(e, hail) if i < 16 else e)     # до проявлення вгору летить лише частина листя
		var a: float = u[0] + k*2.6
		var p := Vector3(cos(a)*u[1], -0.1 + k*(0.6+k*0.4)*3.4, sin(a)*u[1])
		var b := Basis.from_euler(Vector3(G.t*u[4]+u[0], a*1.3, G.t*u[4]*0.7)).scaled(Vector3.ONE*maxf(on, 0.001))
		_up_mm.set_instance_transform(i, Transform3D(b, p))

# --- Завмерть ---------------------------------------------------------------
func _physics_process(d):
	if not active: return
	if G.player and G.moment == 2 and not find_taken: _find_process(d)
	_pl_imm = maxf(0.0, _pl_imm-d)
	var thrown := get_tree().get_nodes_in_group("thrown")
	var bodies := get_tree().get_nodes_in_group("trappable")
	for tr in traps:
		if not tr.on: continue
		if tr.state == 2:
			tr.t -= d
			if tr.t <= 0.0: tr.state = 0
			continue
		for n in thrown: _test(tr, n, Vector3.ZERO)
		for n in bodies:
			if n != G.player: _test(tr, n, Vector3(0, 0.9, 0))
		if G.player and _pl_imm <= 0.0 and _pl_hold < 0.0:
			var p: Vector3 = G.player.global_position + Vector3(0, 0.9, 0)
			if p.distance_to(tr.pos) < tr.r*0.92 and not ("hp" in G.player and G.player.hp <= 0): _catch_player(tr)
		if tr.state == 1:
			tr.t -= d
			var k: float = HOLD - tr.t
			if tr.mat:
				tr.mat.set_shader_parameter("prog", k*3.4)
				tr.mat.set_shader_parameter("strain", smoothstep(0.7, HOLD, k))
			if tr.t <= 0.0: _shatter(tr)
	if _pl_hold >= 0.0:
		_pl_hold -= d
		if G.player and "velocity" in G.player: G.player.velocity = Vector3.ZERO
		if _pl_hold < 0.0: _free_player()

func _test(tr, n, off: Vector3):
	if not (n is Node3D) or not n.is_visible_in_tree() or n.has_meta("trapped"): return
	var p: Vector3 = n.global_position + off
	if p.distance_squared_to(tr.pos) > tr.r*tr.r: return
	_catch(tr, n, p)

func _start(tr, p: Vector3):
	if tr.state == 1: return
	tr.state = 1; tr.t = HOLD; tr.vict = []; tr.wob = 0.0
	tr.mat = ShaderMaterial.new(); tr.mat.shader = _sh(GLASS)
	tr.mat.set_shader_parameter("origin", p); tr.mat.set_shader_parameter("prog", 0.0)
	var l = _lens[0] if _lens[0].t < 0.0 else _lens[1]
	l.t = 0.0; l.d = HOLD; l.r = tr.r; l.n.position = tr.pos; l.n.visible = true
	_flash(p, 1.6)
	if G.sfx:
		G.sfx.play("trap_catch", p, 4.0)
		if G.sfx.has_method("duck"): G.sfx.duck(1.5)

func _catch(tr, n: Node3D, p: Vector3):
	_start(tr, p)
	if not (n is RigidBody3D) and tr.t < HOLD:     # тіло влетіло слідом за шишкою — застигання починається наново
		tr.t = HOLD; tr.mat.set_shader_parameter("origin", p); _lens[0].d = maxf(_lens[0].d, _lens[0].t+HOLD)
	n.set_meta("trapped", true)
	tr.vict.append(n)
	if n is RigidBody3D:
		n.linear_velocity = Vector3.ZERO; n.angular_velocity = Vector3.ZERO
		n.set_deferred("freeze", true)
	if n.has_method("trap_freeze"): n.trap_freeze()
	for mi in _meshes(n): mi.material_overlay = tr.mat
	_grow(tr, n, p)
	if G.game and G.game.shot_mode and G.game.args.has("trapseq") and _seq.is_empty(): _seq_start(p, n is RigidBody3D)
	caught.emit(n, p)

func _meshes(n: Node) -> Array:
	var r := []
	if n is MeshInstance3D: r.append(n)
	r.append_array(n.find_children("*", "MeshInstance3D", true, false))
	return r

func _release(tr):
	_drop_spikes(tr)
	for n in tr.vict:
		if is_instance_valid(n):
			n.remove_meta("trapped")
			for mi in _meshes(n): mi.material_overlay = null
	tr.vict = []; tr.mat = null

func _catch_player(tr):
	_start(tr, G.player.global_position + Vector3(0, 1.2, 0))
	_pl_trap = tr; _pl_hold = 0.9
	_grow_view(tr)
	tr.t = 0.9
	if "frozen" in G.player: G.player.frozen = true
	if G.game and G.game.has_method("shake"): G.game.shake(0.25)
	if G.game and G.game.shot_mode and G.game.args.get("trapseq", "") == "me" and _seq.is_empty(): _seq_start(tr.pos, false)
	caught.emit(G.player, tr.pos)

func _free_player():
	if not G.player: return
	if "frozen" in G.player: G.player.frozen = false
	_pl_imm = 1.6
	var away: Vector3 = G.player.global_position - _pl_trap.pos; away.y = 0.0
	if away.length() < 0.2: away = Vector3(0, 0, 1)
	away = away.normalized()
	if G.player.has_method("hurt"): G.player.hurt(45.0, _pl_trap.pos, "trap")
	if "velocity" in G.player: G.player.velocity = away*8.5 + Vector3(0, 3.2, 0)
	if _pl_trap.state == 1: _pl_trap.t = 0.0

func _shatter(tr):
	tr.state = 2; tr.t = COOL
	_drop_spikes(tr)
	var big := false
	var at: Vector3 = tr.pos
	for n in tr.vict:
		if not is_instance_valid(n): continue
		var small: bool = n is RigidBody3D
		var pts := PackedVector3Array()
		if small:
			at = n.global_position
			for i in 130: pts.append(at + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()*randf()*0.26)
		else:
			big = true; at = n.global_position + Vector3(0, 0.9, 0); pts = _body_points(n)
		_burst(pts, at, small)
		for mi in _meshes(n): mi.material_overlay = null
		if n.has_method("trap_shatter"): n.trap_shatter()
		elif small: n.visible = false; n.queue_free()
		if is_instance_valid(n): n.remove_meta("trapped")
	if tr.vict.is_empty():
		var pts := PackedVector3Array()
		for i in 60: pts.append(tr.pos + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()*tr.r*0.8)
		_burst(pts, tr.pos, true)
	tr.vict = []; tr.mat = null
	tr.wob = 1.0
	_flash(at, 9.0 if big else 5.5)
	var s = _shocks[0] if _shocks[0].t < 0.0 else _shocks[1]
	s.t = 0.0; s.d = 0.7 if big else 0.55; s.r = 7.5 if big else 5.0; s.n.position = at; s.n.visible = true
	if G.sfx:
		G.sfx.play("trap_shatter", at, 7.0 if big else 4.0, 0.88 if big else 1.0)
		G.sfx.play("glass1", at, 0.0, randf_range(0.8, 1.2))
		G.sfx.play("leaf_rustle", at, -4.0)
	if G.game and G.game.has_method("shake") and G.player:
		var dd: float = G.player.global_position.distance_to(at)
		G.game.shake(clampf(1.0-dd/18.0, 0.0, 1.0)*(0.9 if big else 0.45))
	G.make_noise(at, 25.0)
	shattered.emit(at)

func _body_points(n: Node3D) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var sks := n.find_children("*", "Skeleton3D", true, false)
	if n is Skeleton3D: sks = [n]
	if sks.size() > 0:
		var sk: Skeleton3D = sks[0]; var xf := sk.global_transform
		var segs := []
		for b in sk.get_bone_count():
			var par := sk.get_bone_parent(b)
			var nm := sk.get_bone_name(b)
			if par < 0 or nm.contains("IK") or nm.contains("Pole") or nm.contains("Index") or nm.contains("Middle") or nm.contains("Ring") or nm.contains("Pinky") or nm.contains("Thumb"): continue
			var a: Vector3 = xf*sk.get_bone_global_pose(par).origin; var c: Vector3 = xf*sk.get_bone_global_pose(b).origin
			var l := a.distance_to(c)
			if l < 0.03 or l > 0.9: continue
			var core := nm.contains("Spine") or nm.contains("Neck") or nm.contains("Shoulder")
			segs.append([a, c, l*(2.4 if core else 1.0), 0.17 if core else 0.075])
			if nm.contains("Head"): segs.append([c, c+(c-a).normalized()*0.20, 0.4, 0.10])
		if segs.size() > 4:
			while pts.size() < N_SHARD:
				var s = segs[randi()%segs.size()]
				if randf() < s[2]/0.8: pts.append(s[0].lerp(s[1], randf()) + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1))*s[3])
			return pts
	for i in N_SHARD: pts.append(n.global_position + Vector3(randf_range(-0.28, 0.28), randf_range(0.05, 1.75), randf_range(-0.2, 0.2)))
	return pts

func _burst(pts: PackedVector3Array, c: Vector3, small: bool):
	var b = _bursts[_bi]; _bi = (_bi+1)%_bursts.size()
	b.t = 0.0; b.cnt = mini(pts.size(), N_SHARD); b.floor = G.h(c.x, c.z)+0.02
	b.p = pts.duplicate(); b.v = PackedVector3Array(); b.ax = PackedVector3Array(); b.w = PackedFloat32Array(); b.s = PackedFloat32Array(); b.e = PackedVector3Array()
	for i in b.cnt:
		var d: Vector3 = (pts[i]-c)
		var dir := (d.normalized() + Vector3(randf_range(-0.5, 0.5), randf_range(-0.1, 0.8), randf_range(-0.5, 0.5)))
		b.v.append(dir*randf_range(0.8, 4.6)*(1.0 if small else 1.1))
		b.ax.append(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized())
		b.w.append(randf_range(-11.0, 11.0))
		var s := pow(randf(), 2.8)
		b.s.append(lerpf(0.018, 0.085, s) if small else lerpf(0.028, 0.21, s))
		b.e.append(Vector3(randf_range(0.35, 1.0), 1.0, randf_range(0.7, 1.9)))     # скалки, а не однакові трикутники
		var g := randf()
		var col := Color(0.72, 0.82, 0.85).lerp(Color(0.95, 1.0, 1.0), g)
		if not small and g < 0.45: col = Color(0.34, 0.13, 0.11).lerp(Color(0.40, 0.50, 0.54), randf()*0.7)     # застигла плоть
		if small and g < 0.3: col = Color(0.45, 0.36, 0.26).lerp(col, 0.4)
		col.a = randf_range(0.42, 0.90)
		b.mm.set_instance_color(i, col)
	b.mm.visible_instance_count = b.cnt
	b.n.visible = true; b.mist.visible = true; b.mist.position = c; b.mist.material_override.set_shader_parameter("fl", b.floor); b.mk = 0.5 if small else 1.0
	_burst_step(b, 0.0)

func _burst_step(b, d: float):
	b.t += d
	# мить скляної зависі, тоді розліт
	var sp := lerpf(0.16, 1.0, smoothstep(0.10, 0.75, b.t))
	d *= sp; sp = 1.0
	var fade := 1.0-smoothstep(6.0, 8.0, b.t)
	if b.mist.visible:
		var k: float = b.t/1.7
		b.mist.scale = Vector3.ONE*b.mk*(0.7+1.7*(1.0-pow(1.0-minf(k, 1.0), 3.0)))
		b.mist.material_override.set_shader_parameter("amt", 0.55*pow(maxf(0.0, 1.0-k), 1.6)*smoothstep(0.0, 0.06, b.t+0.02))
		if k >= 1.0: b.mist.visible = false
	for i in b.cnt:
		var p: Vector3 = b.p[i]; var v: Vector3 = b.v[i]
		if p.y > b.floor or v.y > 0.0:
			v.y -= 9.8*d*sp; v *= 1.0-0.35*d; p += v*d*sp
			if p.y < b.floor:
				p.y = b.floor
				if v.y < -1.0: v = Vector3(v.x*0.45, -v.y*0.28, v.z*0.45); b.w[i] *= 0.5
				else: v = Vector3.ZERO; b.w[i] = 0.0
			b.p[i] = p; b.v[i] = v
		var ang: float = b.w[i]*minf(b.t, 3.0) + float(i)
		b.mm.set_instance_transform(i, Transform3D(Basis(b.ax[i], ang)*Basis.from_scale(b.e[i]*maxf(0.0005, b.s[i]*fade)), p))
	if b.t > 8.0: b.t = -1.0; b.n.visible = false

func _flash(p: Vector3, e: float):
	_light.position = p; _light_e = maxf(_light_e, e); _light.light_energy = _light_e; _light.visible = true

func _process(d):
	if not active: return
	d = minf(d, 0.05)
	if _take_t >= 0.0: _take_step(d)
	for b in _bursts:
		if b.t >= 0.0: _burst_step(b, d)
	for s in _spikes:
		if s.tr != null: _spike_step(s, d)
	if not _seq.is_empty(): _seq_step(d)
	if _light.visible:
		_light_e *= exp(-d*7.0); _light.light_energy = _light_e
		if _light_e < 0.03: _light.visible = false; _light_e = 0.0
	for l in _lens:
		if l.t < 0.0: continue
		l.t += d
		var a := smoothstep(0.0, 0.15, l.t)*(1.0-smoothstep(l.d-0.02, l.d+0.10, l.t))
		l.n.scale = Vector3.ONE*l.r*(0.35 + 0.65*(1.0-exp(-l.t*9.0)))
		l.m.set_shader_parameter("amt", a*(0.8+0.25*sin(l.t*21.0)*smoothstep(0.8, 1.6, l.t)))
		if l.t > l.d+0.12: l.t = -1.0; l.n.visible = false
	for l in _shocks:
		if l.t < 0.0: continue
		l.t += d
		var k: float = l.t/l.d
		l.n.scale = Vector3.ONE*maxf(0.1, l.r*(1.0-pow(1.0-minf(k, 1.0), 2.5)))
		l.m.set_shader_parameter("amt", (1.0-k)*1.0)
		if k >= 1.0: l.t = -1.0; l.n.visible = false
	for tr in traps:
		if tr.wob > 0.0 and tr.on:
			tr.wob = maxf(0.0, tr.wob-d*0.55)
			var w: float = tr.wob*tr.wob
			for i in N_LEAF:
				var j: int = tr.leaf0+i
				var bt: Transform3D = _leaf_base[j]; var v: Vector3 = _leaf_vel[j]
				var ph: float = G.t*(17.0+v.x*5.0)+v.y*9.0
				var out: Vector3 = (bt.origin-tr.pos).normalized()*0.22*w
				_leaf_mm.set_instance_transform(j, Transform3D(Basis(v.normalized(), sin(ph)*1.1*w)*bt.basis, bt.origin + out + v*sin(ph)*0.05*w))

# Чи лежить точка всередині діючої завмерті (для ворогів, підказок)
func at(p: Vector3) -> bool:
	for tr in traps:
		if tr.on and p.distance_to(tr.pos) < tr.r: return true
	return false

# --- Лише для знімків: --trapseq=close|eyes|small — вісім кадрів від улову до друзок в один аркуш
var _seq := {}
func _seq_start(p: Vector3, small: bool):
	var md: String = G.game.args.trapseq
	if md == "big" and small or md == "small" and not small or md == "me" and G.player and p != _pl_trap.get("pos", Vector3.ZERO): return
	_seq = {t=0.0, i=0, im=[], cam=null, busy=false}
	if md != "eyes" and md != "me":
		var c := Camera3D.new(); add_child(c); c.fov = 50.0; c.far = 160.0
		c.global_position = p + (Vector3(0.5, 0.1, 1.7) if small else Vector3(1.5, 0.35, 3.2))
		c.look_at(p + Vector3(0, 0.0 if small else -0.05, 0)); c.make_current(); _seq.cam = c

func _seq_step(d: float):
	var T := [0.12, 0.35, 0.8, 1.5, 1.68, 1.85, 2.15, 2.7] if G.game.args.trapseq != "me" else [0.1, 0.3, 0.6, 0.85, 1.0, 1.2, 1.6, 2.2]
	_seq.t += d
	if _seq.busy or _seq.i >= T.size() or _seq.t < T[_seq.i]: return
	_seq.busy = true; _seq.i += 1
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(960, 540)
	_seq.im.append(im); _seq.busy = false
	if _seq.im.size() == T.size():
		var o := Image.create(1920, 2160, false, Image.FORMAT_RGB8)
		for i in 8: o.blit_rect(_seq.im[i], Rect2i(0, 0, 960, 540), Vector2i((i%2)*960, (i/2)*540))
		o.save_jpg("res://%s_seq.jpg" % G.game.args.get("out", "shots/t"), 0.9)
		if _seq.cam: G.player.cam.make_current()
