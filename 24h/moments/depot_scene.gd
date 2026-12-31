extends Node3D
# Робота триває тільки до першої тривоги.
var squad: Squad
var kind: int
var clock := 0.0
var homes := []
var routes := {}
var crates := {}
var arc: Node3D
var light: OmniLight3D
var flare: MeshInstance3D
var nozzle: MeshInstance3D
var lights: Array[SpotLight3D] = []
var hiss: AudioStreamPlayer3D
var next_sound := 0.0
var next_line := 0.0
var line := 1
var gesture := 0.0
var watching := 0.0
var _return_to := Vector3.ZERO
var _return_yaw := 0.0
const SPOT := Vector3(76, 0, 6.5)

func setup(team: Squad, scene: int) -> void:
	squad = team
	kind = scene
	if kind == 1: return
	if kind == 2:
		_place(0, Vector3(67, 0, 6.6), "idle_gun", Vector3.RIGHT)
		_place(1, Vector3(67, 0, 7.9), "idle_gun", Vector3.RIGHT)
		_place(2, Vector3(83.1, 0, -9.3), "sit", Vector3.BACK)
		for i in [3, 4]:
			var at := Vector3(62 + (i - 3) * 2, 0, -5.6)
			_place(i, at, "idle_gun", Vector3.RIGHT)
			var man: Trooper = team.men[i]
			man.patrol_lamp = true
			var lamp := SpotLight3D.new()
			lamp.position = Vector3(0, 1.67, -0.22)
			lamp.rotation.x = -0.22
			lamp.spot_range = 10
			lamp.spot_angle = 20
			lamp.light_energy = 2.5
			man.add_child(lamp)
			lights.append(lamp)
			_route(i, at + Vector3(10, 0, 0))
		_forge()
	else:
		_place(0, Vector3(68.5, 0, 1.7), "idle_gun", Vector3.RIGHT)
		_place(1, Vector3(72, 0, -8.3), "idle_gun", Vector3.BACK)
		_place(2, Vector3(77.5, 0, -8.4), "idle_gun", Vector3.BACK)
		_place(3, Vector3(57.3, 0, -13.2), "idle_gun", Vector3.LEFT)
		_place(4, Vector3(80.7, 0, 6.5), "sit_warm", Vector3(-1, 0, -1))
		team.men[3].sentry = true
		_route(1, Vector3(72, 0, 1.7))
		_route(2, Vector3(74.7, 0, 3.4))
		for i in [1, 2]:
			var box := _box(team.men[i], Vector3(-0.29, 0.82, -0.38), Vector3(0.46, 0.35, 0.4), "wood_old")
			crates[i] = box
			box.hide()

func _place(i: int, at: Vector3, pose: String, dir: Vector3) -> void:
	var man: Trooper = squad.men[i]
	man.global_position = at
	man.rotation.y = atan2(-dir.x, -dir.z)
	man.calm_pose = pose
	man.model.pose(pose, 0.0)
	homes.append(at)

func _route(i: int, to: Vector3) -> void:
	routes[i] = {"to": to, "back": false, "wait": 0.0, "moving": false}

func can_talk(pos: Vector3) -> bool:
	var man: Trooper = squad.men[1]
	if man.state not in ["chat", "stroll"] or man._returning: return false
	return pos.distance_to(man.global_position if kind == 3 else SPOT) < 45.0 and pos.distance_to(squad.men[0].global_position) < 45.0

func watch_light(target: Vector3) -> void:
	var man: Trooper = squad.men[1]
	watching = 15.0
	_return_to = man.global_position
	_return_yaw = man.rotation.y
	if kind == 3:
		crates[1].hide()
		man.porter = false
		man.state = "chat"
		man.model.move(Vector3.ZERO)
	else:
		man.global_position = SPOT
		man.reset_physics_interpolation()
	man.model.pose("idle_gun", 0.0)
	var dir := target - man.global_position
	man.rotation.y = atan2(-dir.x, -dir.z)
	man.model.look(target, 1.0)

func _watch(d: float) -> void:
	var man: Trooper = squad.men[1]
	if man.state != "chat": watching = 0.0
	else: watching = maxf(0.0, watching - d)
	if watching > 0.0: return
	man.model.look(Vector3.ZERO, 0.0)
	if kind == 3 or man.state != "chat": return
	man._home_yaw = _return_yaw
	man._home = _return_to
	man._returning = true
	man.stroll(_return_to)

func tick(d: float, active: bool, names: Dictionary) -> void:
	clock += d
	if watching > 0.0: _watch(d)
	if kind == 1: return
	if NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) > 0:
		for i in routes:
			if i != 1 or watching <= 0.0: _walk(i, d)
	if kind == 2:
		_cut()
	else:
		var guard: Trooper = squad.men[3]
		if guard.state == "chat": guard.rotation.y = PI / 2 + 0.78 * sin(clock * 0.56)
		if clock >= gesture and squad.men[0].state == "chat":
			squad.men[0].model.act("point")
			gesture = clock + 6.0
	if active and watching <= 0.0 and line <= 3 and clock >= next_line:
		var id := ("m3_cut_" if kind == 2 else "m3_load_") + str(line)
		if not Voice.has(id):
			line += 1
			return
		var who: Trooper = names.get(Voice.lines[id].who)
		if who and who.state in ["chat", "stroll"] and who.global_position.distance_to(Game.player.global_position) < 40:
			next_line = clock + Voice.say(id, who) + 0.65
			line += 1

func _walk(i: int, d: float) -> void:
	var man: Trooper = squad.men[i]
	var r: Dictionary = routes[i]
	if man.state == "wary" or man._returning:
		r.moving = false
		if crates.has(i): _drop(crates[i])
		man.porter = false
		return
	if man.state != "chat": return
	if r.moving:
		r.moving = false
		var goal: Vector3 = homes[i] if r.back else r.to
		if man.global_position.distance_to(goal) < 1.0:
			r.back = not r.back
			r.wait = 1.0 if r.back else 4.0
			if crates.has(i): crates[i].hide()
			man.porter = false
	r.wait -= d
	if r.wait > 0: return
	man.stroll(homes[i] if r.back else r.to)
	r.moving = man.state == "stroll"
	if crates.has(i):
		man.porter = r.moving
		crates[i].visible = r.moving and not r.back

func _box(parent: Node3D, at: Vector3, size: Vector3, mat: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = Mats.get_mat(mat)
	parent.add_child(node)
	node.position = at
	return node

func _forge() -> void:
	var at := Vector3(67.8, 1, 7.15)
	_box(self, at, Vector3(0.2, 0.16, 3.2), "rust_metal")
	for z in [-1.15, 1.15]:
		for side in [-1, 1]:
			_box(self, at + Vector3(0.18 * side, -0.53, z), Vector3(0.09, 1.0, 0.12), "wood_old").rotation.z = side * 0.35
	arc = Node3D.new()
	add_child(arc)
	arc.position = at + Vector3(0, 0.12, -0.4)
	nozzle = _box(self, Vector3.ZERO, Vector3(0.032, 0.032, 1), "rust_metal")
	flare = MeshInstance3D.new()
	var core := SphereMesh.new()
	core.radius = 0.068
	core.height = 0.136
	core.radial_segments = 8
	core.rings = 4
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(5, 8, 12)
	core.material = glow
	flare.mesh = core
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arc.add_child(flare)
	light = OmniLight3D.new()
	arc.add_child(light)
	light.omni_range = 8
	light.light_color = Color(0.42, 0.7, 1)
	hiss = Sfx.attach("amb_rain", arc, 2.0, true, 48)
	hiss.pitch_scale = 2.2
	var sparks := CPUParticles3D.new()
	sparks.amount = 110
	sparks.lifetime = 0.55
	sparks.direction = Vector3(1, 0.25, 0)
	sparks.particle_flag_align_y = true
	sparks.spread = 48
	sparks.initial_velocity_min = 1.6
	sparks.initial_velocity_max = 4.2
	sparks.gravity = Vector3(0, -13, 0)
	var spark := BoxMesh.new()
	spark.size = Vector3(0.008, 0.10, 0.008)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(2.7, 0.72, 0.1)
	spark.material = mat
	sparks.mesh = spark
	sparks.scale_amount_curve = Curve.new()
	sparks.scale_amount_curve.add_point(Vector2(0, 1))
	sparks.scale_amount_curve.add_point(Vector2(1, 0))
	arc.add_child(sparks)

func _cut() -> void:
	var on: bool = watching <= 0.0 and fmod(clock, 13.0) < 8.5 and squad.men[0].state == "chat" and squad.men[1].state == "chat"
	squad.cutting = on
	for i in 2:
		var worker: Trooper = squad.men[i]
		if worker.cutting == on: continue
		worker.cutting = on
		if i != 1 or watching <= 0.0: worker.model.look(arc.global_position, 0.95 if on else 0.0)
		worker.model.aim(arc.global_position, 0.72 if on else 0.0)
		if worker.model.get("_gun"): worker.model._gun.visible = not on
	nozzle.visible = on
	arc.visible = on
	hiss.stream_paused = not on
	if not on: return
	var model: Node3D = squad.men[0].model
	var palm: Vector3 = model.hand_pos() if model.has_method("hand_pos") else model.global_position + Vector3.UP
	nozzle.global_position = palm.lerp(arc.global_position, 0.5)
	nozzle.look_at(arc.global_position)
	nozzle.scale.z = palm.distance_to(arc.global_position)
	light.light_energy = 2.5 + 12.0 * pow(maxf(0, sin(clock * 29) * cos(clock * 12)), 4)
	flare.scale = Vector3.ONE * (0.45 + light.light_energy * 0.1)
	if clock >= next_sound:
		next_sound = clock + 1.25
		Sfx.at("taper_scratch", arc.global_position, -3, 1.55, 42)

func stop() -> void:
	watching = 0.0
	squad.cutting = false
	if arc:
		arc.hide()
		nozzle.hide()
		hiss.stop()
		for i in 2:
			var model: Node3D = squad.men[i].model
			model.aim(Vector3.ZERO, 0.0)
			if model.get("_gun"): model._gun.show()
		for lamp in lights: lamp.hide()
	for box in crates.values(): _drop(box)

func _drop(box: Node3D) -> void:
	# Падає двійник, а сам ящик лишається при руках до наступної ходки.
	if not box.visible: return
	var fallen: Node3D = box.duplicate()
	add_child(fallen)
	fallen.global_transform = box.global_transform
	box.hide()
	var fall := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(fallen, "position:y", 0.18, 0.36)
	fall.tween_callback(func(): Sfx.at("hit_wood", fallen.global_position, 0.0, 0.7, 30.0))
