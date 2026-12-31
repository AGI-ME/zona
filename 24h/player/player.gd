class_name Player extends CharacterBody3D
# Листоноша: рух, зброя, здоров'я, радіація, Невпадь, взаємодія.
signal died(cause: String)
signal lid_thrown(lid: RigidBody3D)
signal weapon_fired(kind: String)
signal drop_used(secs: float)

const WALK := 2.9
const SPRINT := 5.3
const CROUCH := 1.5
const GRAV := 16.0
const EYE := 1.66
const EYE_CROUCH := 1.02
const SLOW := 0.27

const WEAPONS := {
	"rifle": {"max": 5, "dmg": 95.0, "spread": 0.051, "ads_spread": 0.0012, "rate": 0.12, "cycle": true, "single": true, "kick": 3.4, "noise": 90.0, "range": 160.0, "snd": "shot_rifle", "fov": 37.0},
	"shotgun": {"max": 6, "dmg": 15.0, "pellets": 9, "spread": 0.0295, "ads_spread": 0.02006, "rate": 0.1, "cycle": true, "single": true, "kick": 4.6, "noise": 90.0, "range": 45.0, "snd": "shot_shotgun", "fov": 48.0},
	"pistol": {"max": 8, "dmg": 34.0, "spread": 0.022, "ads_spread": 0.005, "rate": 0.17, "cycle": false, "single": false, "kick": 1.6, "noise": 70.0, "range": 80.0, "snd": "shot_pistol", "fov": 48.0},
}

var cam: Camera3D
var head: Node3D
var vm: Node3D
var torch: SpotLight3D
const TORCH := 14.0
const FOV := 64.0            # по вертикалі: 96° завширшки
var col: CollisionShape3D

var control := false        # чи слухає клавіші
var yaw := 0.0
var pitch := 0.0
var health := 100.0
var radiation := 0.0
var rad_source := 0.0       # поточний фон, ставлять зони
var stamina := 1.0
var dead := false
var lifted := false         # підхоплений Горищем
var shock_left := 0.0
var shock_push := Vector3.ZERO
var crouching := false
var torch_on := false
var inside := false

var have := {"rifle": false, "shotgun": false, "pistol": false, "device": false}
var mag := {"rifle": 5, "shotgun": 6, "pistol": 8}
var res := {"rifle": 0, "shotgun": 0, "pistol": 0}
var lids := 0
var bandages := 0
var iodine := 0
var has_drop := false
var slow_on := false
var slow_amt := 0.0
var slow_time := 0.0
var _froze := false

var current := "none"
var ads := 0.0
var _want_ads := false
var _busy := 0.0            # руки зайняті (перезарядка, затвор)
var _reloading := false
var _buffer := 0.0
var _clicked := false
var _raise := 0.0
var _run_lock := 0.0
var _near_cd := 0.0
var _fire_cd := 0.0
var _empty_t := 0.0        # скільки зброя вже порожня
var _kick := Vector2.ZERO
var _kick_v := Vector2.ZERO
var _hit_hold := 0.0        # влучання в голову: віддача на 45 мс завмирає в найвищій точці
var _heat := 0.0
var _pulse := 0.0
var _sway := 0.0
var _shot_kill := false
var _shot_head := false
var _sound_delay := 0.0
var _rng := RandomNumberGenerator.new()
var _bob := 0.0
var _bob_was := 0.0         # хитання на початку фізичного кроку: між кроками ведемо плавно
var _step_acc := 0.0
var _step_side := 1.0
var _eye := EYE
var _prev_pos := Vector3.ZERO
var _cur_pos := Vector3.ZERO
var _look_delta := Vector2.ZERO
var _shake := 0.0
var _land := 0.0
var _was_floor := true
var _fall_v := 0.0
var _hurt_fx := 0.0
var _geiger := 0.0
var _heart: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _slow_snd: AudioStreamPlayer
var _aim_target: Node = null
var _said_low := 0.0
var _regen_hold := 0.0
var _lid_cd := 0.0
var _smooth_y := 0.0
var _jump_requested := false
var _vault_path: Array[Vector3] = []
var _vault_start := Vector3.ZERO
var _vault_elapsed := 0.0
var _life := 0               # росте з кожним стрибком: старі await мають перевіряти його
var god := false
var frozen := false         # стоїть на місці, але дивитися може
var nook: Node3D = null     # схованка, у якій сидить (moments/hide_spot.gd)

func _ready() -> void:
	Game.player = self
	collision_layer = 2
	collision_mask = 1 | 4
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.45
	col = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.78
	col.shape = cap
	col.position.y = 0.89
	add_child(col)
	head = Node3D.new()
	head.top_level = true
	add_child(head)
	cam = Camera3D.new()
	cam.fov = Cfg.fov
	cam.near = 0.04
	cam.far = 260.0
	head.add_child(cam)
	torch = SpotLight3D.new()
	torch.spot_range = 24.0
	torch.spot_angle = 33.0
	torch.spot_angle_attenuation = 0.35
	torch.light_projector = load("res://player/vm/torch_cookie.png")    # відбивач старого ліхтаря: гаряча пляма, кільце, слабкий ореол
	torch.spot_attenuation = 1.1
	torch.light_energy = TORCH
	torch.light_color = Color(1.0, 0.93, 0.8)
	torch.position = Vector3(0.14, -0.14, 0.05)
	torch.visible = false
	torch.shadow_enabled = true
	torch.light_volumetric_fog_energy = 1.4
	cam.add_child(torch)
	if ResourceLoader.exists("res://player/viewmodel.gd"):
		vm = load("res://player/viewmodel.gd").new()
		cam.add_child(vm)
		if vm.has_signal("event"): vm.connect("event", _on_vm_event)
	_heart = _loop2("heart")
	_breath = _loop2("breath_run")
	_slow_snd = _loop2("slow_loop")
	Cfg.changed.connect(_on_cfg)
	_on_cfg()

func _loop2(n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "SFX"
	p.volume_db = -60.0
	add_child(p)
	var s := Sfx.stream(n)
	if s: p.stream = Sfx._looped(s)
	return p

func _on_cfg() -> void:
	torch.shadow_enabled = Cfg.shadows >= 2 or Cfg.quality >= 1

func _on_vm_event(n: String) -> void:
	var db := {"casing": -14.0, "shell_in": -8.0}
	Sfx.ui(n, db.get(n, -6.0), randf_range(0.97, 1.03))

# ---------- стан ----------
func teleport(xf: Transform3D) -> void:
	_vault_path.clear()
	_jump_requested = false
	_fall_v = 0.0
	_land = 0.0
	global_position = xf.origin
	yaw = xf.basis.get_euler().y
	pitch = 0.0
	velocity = Vector3.ZERO
	_prev_pos = global_position
	_cur_pos = global_position
	_smooth_y = global_position.y
	_update_camera(0.0)
	reset_physics_interpolation()

func restore() -> void:
	if nook: nook.drop()
	_life += 1
	_vault_path.clear()
	_jump_requested = false
	_aim_target = null
	health = 100.0
	radiation = 0.0
	rad_source = 0.0
	stamina = 1.0
	dead = false
	lifted = false
	shock_left = 0.0
	guest = false
	crouching = false
	_eye = EYE
	_kick = Vector2.ZERO
	_kick_v = Vector2.ZERO
	_hit_hold = 0.0
	_heat = 0.0
	_pulse = 0.0
	_sway = 0.0
	_sound_delay = 0.0
	_raise = 0.0
	_buffer = 0.0
	_clicked = false
	_run_lock = 0.0
	_near_cd = 0.0
	set_meta("sprinting", false)
	set_meta("trigger", false)
	_shake = 0.0
	_busy = 0.0
	_reloading = false
	_reload_id += 1
	_heal_t = 0.0
	_throw_t = 0.0
	_fire_cd = 0.0
	_lid_cd = 0.0
	_empty_t = 0.0
	_said_rad = 0.0
	_said_low = 0.0
	ads = 0.0
	_want_ads = false
	frozen = false
	_hurt_fx = 0.0
	cam.rotation = Vector3.ZERO
	cam.position = Vector3.ZERO
	cam.fov = Cfg.fov
	stop_slow(true)
	(col.shape as CapsuleShape3D).height = 1.78
	col.position.y = 0.89
	set_physics_process(true)

func set_loadout(d: Dictionary) -> void:
	for k in have: have[k] = d.has(k)
	for k in WEAPONS:
		mag[k] = WEAPONS[k]["max"]
		res[k] = int(d.get(k, 0)) if d.has(k) else 0
	lids = d.get("lids", 0)
	bandages = d.get("bandages", 0)
	iodine = d.get("iodine", 0)
	has_drop = d.get("drop", false)
	set_torch(d.get("torch", false), true)
	if vm: vm.set_drop(has_drop and false, 0.0)
	equip(d.get("hold", "none"), true)

# У гостях зброю ховають: у погребі Орисі гравець без рушниці й без ліхтаря в очі.
var guest := false
func put_away() -> void:
	_busy = 0.0
	_reloading = false
	equip("none")
	guest = true
	if torch_on: set_torch(false)

func equip(n: String, instant := false) -> void:
	if not instant and (n == current or _busy > 0.0 and not _reloading): return
	if n != "none" and guest: return
	if n != "none" and n != "lid" and not have.get(n, false): return
	if n == "lid" and lids <= 0: return
	_reloading = false
	_reload_id += 1
	current = n
	_buffer = 0.0
	_clicked = false
	_heat = 0.0
	_want_ads = false
	_busy = 0.0 if instant else 0.45
	if vm: vm.equip(n, instant)
	if not instant: Sfx.ui("equip", -12.0)

func set_torch(on: bool, silent := false) -> void:
	torch_on = on
	torch.spot_range = 36.0 if Game.night else 24.0
	torch.visible = on
	if vm: vm.set_torch(on)
	if not silent: Sfx.ui("torch_on" if on else "torch_off", -10.0)

# ---------- введення ----------
func _unhandled_input(ev: InputEvent) -> void:
	if not control or dead: return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := 0.0021 * Cfg.sens * (cam.fov / Cfg.fov)
		yaw -= ev.relative.x * s
		pitch = clampf(pitch - ev.relative.y * s * (-1.0 if Cfg.invert_y else 1.0), -1.45, 1.45)
		_look_delta += Vector2(ev.relative.x, ev.relative.y) * s
	elif ev is InputEventMouseButton and ev.pressed:
		match ev.button_index:
			MOUSE_BUTTON_LEFT: _clicked = true
			MOUSE_BUTTON_WHEEL_UP: _cycle(-1)
			MOUSE_BUTTON_WHEEL_DOWN: _cycle(1)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.physical_keycode:
			KEY_1: equip("rifle")
			KEY_2: equip("shotgun")
			KEY_3: equip("pistol")
			KEY_4: equip("device")
			KEY_5: equip("lid")
			KEY_X: equip("none")
			KEY_R: reload()
			KEY_SPACE:
				if not frozen and not lifted: _jump_requested = true
			KEY_F: if not guest: set_torch(not torch_on)
			KEY_G: throw_lid()
			KEY_E: interact()
			KEY_H: use_bandage()
			KEY_J: use_iodine()
			KEY_Q: toggle_slow()
			KEY_TAB: if Game.hud: Game.hud.show_vitals(5.0)

func _cycle(d: int) -> void:
	var order := ["rifle", "shotgun", "pistol", "device"]
	var own := order.filter(func(k): return have[k])
	if own.is_empty(): return
	var i := own.find(current)
	equip(own[posmod(i + d, own.size())] if i >= 0 else own[0])

func pressed(k: Key) -> bool:
	return control and not dead and Input.is_physical_key_pressed(k)

# ---------- рух ----------
func _vault_exit(landing: Vector3) -> bool:
	# Між партами буває місце для капсули, але немає проходу.
	var t := Transform3D(global_basis, landing + Vector3.UP * 0.035)
	for i in 8:
		var d := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8) * 1.5
		if test_move(t, d): continue
		var ground := KinematicCollision3D.new()
		if test_move(t.translated(d), Vector3.DOWN * 0.65, ground) and ground.get_normal().y > 0.7: return true
	return false

func _start_vault() -> bool:
	if Game.main.in_school(global_position): return false     # серед парт і стільців нема куди злізти, та й Тапер чує
	var forward := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var t := global_transform
	var wall := KinematicCollision3D.new()
	if not test_move(t, forward * 0.67, wall) or not wall.get_collider() is StaticBody3D: return false
	if wall.get_normal().dot(forward) > -0.65: return false
	var lift := Vector3.UP * 1.13
	if test_move(t, lift): return false
	var top := t.translated(lift)
	# Капсула мусить пройти весь шлях, а за перешкодою потрібна тверда опора на тому ж рівні.
	for distance in [1.05, 1.35, 1.65, 1.95, 2.25]:
		var across: Vector3 = forward * distance
		var end := top.translated(across)
		if maxf(absf(end.origin.x), absf(end.origin.z)) > 123.0: return false
		if test_move(top, across): return false
		var floor_hit := KinematicCollision3D.new()
		if not test_move(end, Vector3.DOWN * 1.5, floor_hit): continue
		if not floor_hit.get_collider() is StaticBody3D or floor_hit.get_normal().y < 0.85: continue
		var landing := end.origin + floor_hit.get_travel()
		if absf(landing.y - t.origin.y) > 0.24: continue
		if not _vault_exit(landing): continue
		_vault_path.assign([top.origin, end.origin, landing])
		_vault_start = t.origin
		_vault_elapsed = 0.0
		velocity = Vector3.ZERO
		return true
	return false

func _vault_step(dt: float) -> void:
	_vault_elapsed += dt
	var span := 0.27 if _vault_path.size() == 2 else 0.21
	var next := _vault_start.lerp(_vault_path[0], smoothstep(0.0, span, _vault_elapsed))
	if move_and_collide(next - global_position):
		_vault_path.clear()
	elif _vault_elapsed >= span:
		_vault_start = _vault_path.pop_front()
		_vault_elapsed = 0.0
	_cur_pos = global_position
	RenderingServer.global_shader_parameter_set("player_pos", global_position)

func _physics_process(delta: float) -> void:
	# Під Невпаддю світ повільний, а листоноша майже ні.
	var comp := 1.0
	if slow_amt > 0.0: comp = lerpf(1.0, 0.82 / SLOW, slow_amt)
	var dt := delta * comp
	_prev_pos = _cur_pos
	_bob_was = _bob
	if lifted or dead:
		_vault_path.clear()
		_jump_requested = false
		if dead and not lifted:
			velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
			velocity.y -= GRAV * delta
			move_and_slide()
		_cur_pos = global_position
		return
	if shock_left > 0.0:
		_jump_requested = false
		_vault_path.clear()
		velocity = shock_push * (minf(delta, shock_left) / delta)
		velocity.y = -0.5 if is_on_floor() else -GRAV * delta
		move_and_slide()
		shock_left = maxf(0.0, shock_left - delta)
		if shock_left == 0.0: velocity = Vector3.ZERO
		_cur_pos = global_position
		return
	if nook:
		_jump_requested = false
		_vault_path.clear()
		nook.hold(delta)
		_cur_pos = global_position
		return
	var jump := _jump_requested and is_on_floor() and control and not frozen and not crouching and not guest
	_jump_requested = false
	if not control or frozen: _vault_path.clear()
	if not _vault_path.is_empty() or (jump and _start_vault()):
		_vault_step(dt)
		return
	var inp := Vector2.ZERO
	if control and not frozen:
		if Input.is_physical_key_pressed(KEY_W): inp.y -= 1
		if Input.is_physical_key_pressed(KEY_S): inp.y += 1
		if Input.is_physical_key_pressed(KEY_A): inp.x -= 1
		if Input.is_physical_key_pressed(KEY_D): inp.x += 1
		if has_meta("auto_move"): inp = get_meta("auto_move")
	inp = inp.limit_length(1.0)
	var want_crouch: bool = pressed(KEY_CTRL) or pressed(KEY_C) or get_meta("auto_crouch", false)
	_set_crouch(want_crouch)
	var sprint: bool = (pressed(KEY_SHIFT) or get_meta("auto_sprint", false)) and inp.y < -0.1 and stamina > 0.02 and not crouching and ads < 0.3 and _run_lock <= 0.0
	if sprint and stamina < 0.12 and not get_meta("sprinting", false): sprint = false
	if sprint and _reloading: _interrupt_reload()
	if sprint: _raise = 0.14
	set_meta("sprinting", sprint)
	var sp := SPRINT if sprint else (CROUCH if crouching else WALK)
	sp *= lerpf(1.0, 0.6, ads)
	var tired := 1.0 if health > 25.0 else 0.88
	var water := 1.0
	if surface() == "water": water = 0.58 if Game.gift == "boots" else 0.68     # повсть розмокає
	sp *= tired * water
	var drain := (1.0 + 0.45 * _stiffness()) / 9.0
	var recovery := dt / 6.0 * (0.9 if Game.gift == "coat" else 1.0)
	stamina = clampf(stamina + (-dt * drain if sprint and inp.length() > 0.1 else recovery), 0.0, 1.0)
	var dir := Basis(Vector3.UP, yaw) * Vector3(inp.x, 0, inp.y)
	var hv := Vector3(velocity.x, 0, velocity.z) / comp
	var on := is_on_floor()
	var response := 15.0 if inp.is_zero_approx() else 10.0
	hv = hv.lerp(dir * sp, 1.0 - exp(-dt * (response if on else 2.5)))
	if hv.length_squared() < 0.0001: hv = Vector3.ZERO
	velocity.x = hv.x * comp
	velocity.z = hv.z * comp
	if jump and not crouching: velocity.y = 3.23
	elif on: velocity.y = -0.5
	else: velocity.y -= GRAV * delta * comp
	_fall_v = minf(_fall_v, velocity.y)
	if not jump: Step.up(self, Vector3(velocity.x, 0, velocity.z) * delta, 0.58 if global_position.y < -0.12 else 0.4)
	move_and_slide()
	if is_on_floor() and not _was_floor:
		if _fall_v < -3.0:
			_land = clampf(-_fall_v * 0.02, 0.0, 0.25)
			Sfx.ui("land", linear_to_db(clampf(-_fall_v / 9.0, 0.15, 1.0)))
			footstep(1.3)
			if _fall_v < -11.0: damage((-_fall_v - 11.0) * 9.0, global_position, "fall")
		_fall_v = 0.0
	if is_on_floor(): _fall_v = 0.0
	_was_floor = is_on_floor()
	_cur_pos = global_position
	# кроки
	var hs := hv.length()
	if is_on_floor() and hs > 0.5:
		_step_acc += hs * dt
		var stride := 1.95 if sprint else (1.15 if crouching else 1.42)
		if _step_acc >= stride:
			_step_acc = 0.0
			_step_side = -_step_side
			footstep(1.0 if not sprint else 1.35)
	else:
		_step_acc = minf(_step_acc, 0.6)
	_bob += hs * dt * (3.05 if sprint else 3.6)
	RenderingServer.global_shader_parameter_set("player_pos", global_position)

func _set_crouch(on: bool) -> void:
	if on == crouching: return
	if not on:
		var t := global_transform
		if test_move(t, Vector3(0, 0.735, 0)): return
	crouching = on
	var cap: CapsuleShape3D = col.shape
	cap.height = 1.05 if on else 1.78
	col.position.y = cap.height * 0.5

func surface() -> String:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position - Vector3(0, 0.6, 0), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty(): return "mud"
	return Game.surface_of(r["collider"], r["position"])

func footstep(k := 1.0) -> void:
	var s := surface()
	var snd := {"brick": "concrete", "glass": "concrete", "dirt": "mud", "grass": "leaves"}
	s = snd.get(s, s)
	var loud := (2.0 if crouching else (7.0 if k < 1.2 else 15.0))
	if s in ["concrete", "wood", "metal"]: loud *= 1.15
	var db := (-19.0 if crouching else -10.0) + (k - 1.0) * 9.0
	var tone := randf_range(0.94, 1.06)
	if Game.gift == "boots" and s != "water":
		loud *= 0.6
		db -= 5.0
		tone *= 0.87
	elif Game.gift == "coat" and crouching:
		loud *= 1.25
		db += linear_to_db(1.25)
	Sfx.ui("step_" + s, db, tone)
	if randf() < 0.35: Sfx.ui("cloth", -22.0, randf_range(0.9, 1.1))
	if s == "water": Fx.splash(global_position + Basis(Vector3.UP, yaw) * Vector3(0.12 * _step_side, 0, -0.2))
	Game.make_noise(global_position, loud, self)

# ---------- кадр ----------
func _process(delta: float) -> void:
	var rd := delta / maxf(Engine.time_scale, 0.01)  # справжній час
	_fire_cd -= rd
	_near_cd -= rd
	_run_lock -= rd
	if not get_meta("sprinting", false): _raise -= rd
	_heat = maxf(0.0, _heat - rd * 2.9)
	_pulse *= exp(-rd * 13.0)
	if _sound_delay > 0.0:
		_sound_delay -= rd
		if _sound_delay <= 0.0: Sfx.ui("hitmark", -2.0, 1.2 if _shot_head else 0.92)
	# Порожню зброю листоноша за мить перезаряджає сам: посеред дороги про це легко забути.
	if WEAPONS.has(current) and mag[current] <= 0 and res[current] > 0 and not _reloading and _busy <= 0.0 and not dead and not lifted and not guest:
		_empty_t += rd
		if _empty_t > 1.1 and ads < 0.2:
			_empty_t = 0.0
			reload()
	else: _empty_t = 0.0
	_lid_cd -= rd
	_heal_t -= rd
	_throw_t -= rd
	if _busy > 0.0: _busy -= rd
	# прицілювання
	var can_ads: bool = WEAPONS.has(current) and not _reloading and not get_meta("sprinting", false) and _busy < 0.25
	_want_ads = control and not dead and can_ads and (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or get_meta("auto_ads", false))
	ads = move_toward(ads, 1.0 if _want_ads else 0.0, rd * 5.2)
	var af := smoothstep(0.0, 1.0, ads)
	var target_fov := Cfg.fov
	if WEAPONS.has(current): target_fov = lerpf(Cfg.fov, WEAPONS[current]["fov"] * Cfg.fov / FOV, af)
	if get_meta("sprinting", false): target_fov += 3.0
	target_fov += slow_amt * 7.0
	target_fov += _pulse
	cam.fov = lerpf(cam.fov, target_fov, 1.0 - exp(-rd * (42.0 if _want_ads else 12.0)))
	if vm: vm.set_ads(af)
	# постріл
	if control and not dead and not lifted:
		var down: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or get_meta("auto_fire", false)
		if _clicked or (down and not get_meta("trigger", false)):
			if current == "lid": throw_lid()
			elif WEAPONS.has(current): _buffer = 0.21
		set_meta("trigger", down)
		if _buffer > 0.0:
			_run_lock = 0.25
			if _reloading and mag[current] > 0: _interrupt_reload()
			if not _reloading and maxf(_raise, maxf(_busy, _fire_cd)) <= 0.0 and _throw_t <= 0.0:
				_buffer = 0.0
				fire()
			else: _buffer -= rd
	else:
		set_meta("trigger", false)
		_buffer = 0.0
	_clicked = false
	_update_slow(rd)
	_update_body(rd)
	_update_camera(rd)
	_update_hud()
	_update_aim()
	if torch_on: _update_torch(rd)

func _update_camera(rd: float) -> void:
	var f := Engine.get_physics_interpolation_fraction()
	var p := _prev_pos.lerp(_cur_pos, f)
	_smooth_y = p.y if absf(p.y - _smooth_y) > 0.6 or not is_on_floor() else lerpf(_smooth_y, p.y, 1.0 - exp(-rd * 16.0))
	p.y = _smooth_y
	if not dead or lifted:
		_eye = lerpf(_eye, nook.eye_h if nook else (EYE_CROUCH if crouching else EYE), 1.0 - exp(-rd * 13.0))
		if not nook and crouching and _eye > 1.04:
			var roof := PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.UP * (_eye + 0.06), 1)
			var limit := get_world_3d().direct_space_state.intersect_ray(roof)
			if not limit.is_empty(): _eye = limit.position.y - p.y - 0.06
	# віддача: пружина
	# Точний розв'язок критично загаслої пружини, незалежний від частоти кадрів.
	var speed := _recoil_speed()
	_hit_hold -= rd
	var kd := 0.0 if _hit_hold > 0.0 and _hit_hold <= 0.045 else rd
	var v := _kick_v + _kick * speed
	_kick = (_kick + v * kd) * exp(-speed * kd)
	_kick_v = (_kick_v - v * speed * kd) * exp(-speed * kd)
	_sway = maxf(0.0, _sway - rd)
	_land = lerpf(_land, 0.0, 1.0 - exp(-rd * 7.0))
	_shake = move_toward(_shake, 0.0, rd * 1.6)
	var hs := Vector2(velocity.x, velocity.z).length() / maxf(1.0, 1.0 + slow_amt * 2.0)
	var amp := clampf(hs / 5.0, 0.0, 1.0) * (1.0 - ads * 0.75) if is_on_floor() else 0.0
	var gait := lerpf(_bob_was, _bob, f) * 0.5
	var bob := Vector3(cos(gait) * 0.022, absf(sin(gait)) * 0.04, 0) * amp
	if dead and not lifted:
		_eye = lerpf(_eye, 0.25, 1.0 - exp(-rd * 4.0))
		cam.rotation.z = lerpf(cam.rotation.z, 1.1, 1.0 - exp(-rd * 3.0))
	head.global_transform = Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, _eye - _land, 0))
	cam.position = bob
	var t := Time.get_ticks_msec() * 0.001
	var sh := Vector3(sin(t * 37.0) + sin(t * 23.0 + 1.0), sin(t * 41.0 + 2.0) + sin(t * 29.0), sin(t * 31.0 + 4.0)) * _shake * _shake * 0.035
	var breath := Vector2(sin(t * 0.9), sin(t * 1.7 + 0.6)) * (0.0012 + ads * 0.0016) * (1.0 + (1.0 - stamina) * 2.5)
	if not dead:
		breath += Vector2(sin(_shiver * 32.0), sin(_shiver * 39.0)) * _stiffness() * (0.001 + ads * 0.0025)
		cam.rotation = Vector3(pitch + _kick.x + sh.x + breath.y, _kick.y + sh.y + breath.x, sh.z + sin(gait) * 0.004 * amp - _lean())
		cam.rotation.z += _sway * 0.055 * sin((0.4 - _sway) * 25.0)
	if vm and rd > 0.0:
		var lv := Basis(Vector3.UP, -yaw) * velocity
		var hands := rd / _reload_scale if _reloading else rd
		if _heal_t > 0.0: hands /= _heal_scale
		vm.motion(lv / (1.0 + slow_amt * 2.0), is_on_floor(), get_meta("sprinting", false), _look_delta, hands)
	_look_delta = Vector2.ZERO

func _update_torch(rd: float) -> void:
	# Око звикає до яскравої плями: впритул до стіни промінь не вибілює все біле.
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + aim_dir() * 8.0, 1 | 4)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var dist := 8.0 if h.is_empty() else cam.global_position.distance_to(h["position"])
	torch.light_energy = lerpf(torch.light_energy, TORCH * (2.4 if Game.night else 1.0) * clampf(pow(dist / 5.0, 1.15), 0.14, 1.0), 1.0 - exp(-rd * 6.0))

func _lean() -> float:
	return clampf((Basis(Vector3.UP, -yaw) * velocity).x * 0.0035, -0.02, 0.02)

func shake(a: float) -> void:
	_shake = clampf(maxf(_shake, a), 0.0, 1.6)

func eye_pos() -> Vector3:
	return head.global_position

func aim_dir() -> Vector3:
	return -cam.global_basis.z

# ---------- зброя ----------
func _recoil_speed() -> float:
	return 33.0 if current == "pistol" else (18.0 if current == "shotgun" else 23.0)

func _motion_factor() -> float:
	return clampf(velocity.length() / ((1.0 + slow_amt * 2.0) * SPRINT), 0.0, 1.0)

func _spread() -> float:
	var w: Dictionary = WEAPONS[current]
	var cone := lerpf(w["spread"], w["ads_spread"], smoothstep(0.0, 1.0, ads))
	if current == "pistol": cone += _heat * 0.0045
	return cone * (1.0 + _motion_factor()) * (0.8 if crouching else 1.0) * (1.0 + 0.22 * _stiffness())

func _shot_dir(spread: float) -> Vector3:
	var offset := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * spread
	return (cam.global_basis * Vector3(offset.x, offset.y, -1)).normalized()

func _shot_sound(snd: String) -> void:
	Sfx.ui(snd, -3.0, randf_range(0.97, 1.03))
	Sfx.ui("land", -13.0 if current == "pistol" else -9.0, 0.63)
	var room := inside or Mats.is_indoor(cam.global_position)
	var woods := global_position.z < -50 or global_position.z > 72 or global_position.x < -45
	var delay := 0.04 if room else (0.165 if woods else 0.095)
	var db := -12.0 if room else (-22.0 if woods else -16.0)
	var my := _life
	var origin := cam.global_position
	await _wait(delay)
	if my != _life: return
	Sfx.at("shot_far", origin, db, 1.18 if room else (0.78 if woods else 0.94))

func fire() -> void:
	if not WEAPONS.has(current) or _fire_cd > 0.0 or dead or lifted or nook: return
	if _reloading:
		if mag[current] > 0:
			_interrupt_reload()
			_buffer = 0.21
		return
	if _busy > 0.0 or _throw_t > 0.0: return
	var w: Dictionary = WEAPONS[current]
	if mag[current] <= 0:
		Sfx.ui("dry", -6.0)
		_fire_cd = 0.3
		if res[current] > 0: reload()
		elif Voice.lines.size() > 0 and randf() < 0.5: Voice.say(Voice.pick("player_noammo"))
		return
	mag[current] -= 1
	Game.stats["shots"] += 1
	_fire_cd = w["rate"]
	var af := smoothstep(0.0, 1.0, ads)
	var spread := _spread()
	var force := (1.0 + 0.34 * _motion_factor()) * (0.78 if crouching else 1.0)
	if current == "pistol": force *= 1.0 + _heat * 0.19
	_shot_sound(w["snd"])
	if vm:
		vm.recoil_scale = force
		vm.fire()
	var mz: Transform3D = vm.muzzle() if vm else cam.global_transform.translated_local(Vector3(0.1, -0.1, -0.8))
	Fx.muzzle(mz, current, true)
	var from := cam.global_position
	var any := false
	_shot_kill = false
	_shot_head = false
	for i in int(w.get("pellets", 1)):
		var d := _shot_dir(spread)
		any = _shoot_ray(from, d, w["range"], w["dmg"] * (1.0 + 0.6 * slow_amt), mz.origin, i == 0 or i % 3 == 0) or any
	if any:
		Game.stats["hits"] += 1
		_sound_delay = 0.065
		if Game.hud: Game.hud.shot_mark(_shot_kill, _shot_head)
	var k := deg_to_rad(w["kick"]) * force * lerpf(1.0, 0.65, af)
	var speed := _recoil_speed()
	_kick_v += Vector2(1.0, _rng.randf_range(-0.23, 0.23)) * k * speed * 2.15
	pitch = clampf(pitch + k * 0.21, -1.45, 1.45)
	_pulse = rad_to_deg(k) * 0.5
	if _shot_head:
		_hit_hold = 0.045 + 1.0 / speed
		_pulse += 1.2
	if current == "shotgun": _sway = 0.4
	if current == "pistol": _heat = minf(_heat + 1.0, 3.5)
	weapon_fired.emit(current)
	Game.make_noise(global_position, w["noise"], self)
	if w["cycle"]:
		_busy = 0.24     # довше за чекання нижче: інакше між пострілом і затвором є щілина для другого пострілу
		var my := _life
		var held := current
		await _wait(0.2)
		if my != _life or held != current: return
		if vm and WEAPONS.has(current) and not _reloading: _busy = maxf(vm.cycle(), 0.3)
		else: _busy = 0.5
		_fire_cd = 0.0

func _wait(real_secs: float) -> void:
	await get_tree().create_timer(real_secs, false, false, true).timeout

func _shoot_ray(from: Vector3, d: Vector3, rng: float, dmg: float, mz: Vector3, trace: bool) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, from + d * rng, 1 | 4 | 8, [get_rid()])
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var end := from + d * rng
	var hit := false
	if not r.is_empty():
		end = r["position"]
		var c: Object = r["collider"]
		if c.has_method("take_hit") and c.get("state") not in ["dead", "lifted"]:
			hit = true
			var fall := 1.0 if current != "shotgun" else lerpf(1.0, 0.14, smoothstep(10.0, 35.0, from.distance_to(end)))
			var killed: bool = c.take_hit(dmg * fall, end, d, self)
			if not killed and (c is Zabroda or c is Taper): _flinch(c.model, d)
			_shot_head = _shot_head or c.get("last_zone") == "head"
			_shot_kill = _shot_kill or killed
			Fx.blood(end, d, killed)
			if trace: Sfx.at("hit_flesh", end, -5.0)
			if killed: Game.stats["kills"] += 1
		else:
			if c is RigidBody3D: c.apply_impulse(d * 2.0, end - c.global_position)
			var s: String = Game.surface_of(c, end)
			Fx.impact(end, r["normal"], s)
			Sfx.at("hit_" + Game.hit_sound(s), end, -4.0)
	if Game.moment == 3:
		for unit in get_tree().get_nodes_in_group("npc"):
			if not unit.has_method("near_shot") or unit.is_down(): continue
			var chest: Vector3 = unit.model.chest_pos()
			var close := Geometry3D.get_closest_point_to_segment(chest, from, end)
			var gap := close.distance_to(chest)
			if gap < 1.65: unit.near_shot(gap)
	if trace: Fx.tracer(mz, end)
	return hit

func _flinch(model: Node3D, dir: Vector3) -> void:
	# Один рух на весь дріб. Не перериваємо анімацію атаки.
	if model.has_meta("flinch"):
		var old: Tween = model.get_meta("flinch")
		if old.is_valid(): old.kill()
	var tw := model.create_tween()
	model.set_meta("flinch", tw)
	var side := -1.0 if model.global_basis.x.dot(dir) > 0.0 else 1.0
	tw.tween_property(model, "rotation:z", side * 0.16, 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "rotation:z", 0.0, 0.16).set_trans(Tween.TRANS_SINE)

var _reload_id := 0
var _reload_scale := 1.0
func _interrupt_reload() -> void:
	_reload_id += 1
	_reloading = false
	_busy = 0.15
	if vm: vm.cancel_reload()

func reload() -> void:
	if not WEAPONS.has(current) or _reloading or _busy > 0.0 or dead or get_meta("sprinting", false): return
	var w: Dictionary = WEAPONS[current]
	if mag[current] >= w["max"] or res[current] <= 0: return
	_reloading = true
	_reload_id += 1
	var rid := _reload_id
	var weapon := current
	var my := _life
	if w["single"]:
		var need: int = mini(w["max"] - mag[weapon], res[weapon])
		for i in need:
			var t := 0.55
			if vm: t = maxf(vm.reload(1 if i > 0 else need), 0.2)
			_reload_scale = 1.0 + 0.35 * _stiffness()
			await _wait(t * _reload_scale)
			if my != _life or rid != _reload_id: return
			if not _reloading or current != weapon or dead: break
			mag[weapon] += 1
			res[weapon] -= 1
		if vm and current == weapon: vm.reload_end()
		if current == weapon: _busy = 0.45 * _reload_scale
	else:
		var t := 1.6
		if vm: t = maxf(vm.reload(1), 0.4)
		_reload_scale = 1.0 + 0.35 * _stiffness()
		await _wait(t * _reload_scale)
		if my != _life or rid != _reload_id: return
		if _reloading and current == weapon and not dead:
			var n: int = mini(w["max"] - mag[weapon], res[weapon])
			mag[weapon] += n
			res[weapon] -= n
	if current == weapon: _reloading = false

var _heal_t := 0.0     # руки зайняті бинтом або йодом
var _heal_scale := 1.0
var _throw_t := 0.0    # ліва рука ще кидає кришку
func throw_lid() -> void:
	if _heal_t > 0.0 or guest or (nook and not nook.can_throw()): return
	if dead or lifted: return
	if lids <= 0:
		if control and _lid_cd <= 0.0:
			_lid_cd = 0.28
			Sfx.ui("cloth", -4.0, 1.45)
		return
	if _lid_cd > 0.0 or _reloading: return
	_lid_cd = 0.65
	lids -= 1
	Game.stats["lids"] += 1
	var t := 0.18
	if vm and not nook: t = vm.throw_lid()
	_throw_t = t + 0.06
	Sfx.ui("lid_throw", -8.0)
	var my := _life
	await _wait(clampf(t, 0.05, 0.5))
	if dead or my != _life: return
	if guest:     # двері погреба відчинились раніше, ніж кришка вилетіла
		lids += 1
		return
	var l: RigidBody3D = load("res://player/lid.gd").new()
	Game.main.temp.add_child(l)
	var d := aim_dir()
	l.global_position = cam.global_position + cam.global_basis * Vector3(-0.22, -0.12, -0.55)
	if nook:
		l.global_position = cam.global_position + d * 0.25
		Game.make_noise(cam.global_position, 4.0, self)
	l.launch((d + Vector3(0, 0.14, 0)).normalized() * 10.5 + velocity * 0.4, cam.global_basis)
	lid_thrown.emit(l)
	if lids == 0 and current == "lid":
		equip("shotgun" if have["shotgun"] else ("rifle" if have["rifle"] else "none"), true)

func use_bandage() -> void:
	if bandages <= 0 or health >= 99.0 or _busy > 0.0 or _reloading or _throw_t > 0.0 or dead: return
	bandages -= 1
	var t := 1.8
	if vm and vm.has_method("use_item"): t = maxf(vm.use_item("bandage"), 0.6)
	_heal_scale = 0.7 if Game.gift == "flask" else 1.0
	t *= _heal_scale
	_busy = t
	_heal_t = t
	Sfx.ui("bandage", -6.0)
	var my := _life
	await _wait(t * 0.8)
	if not dead and my == _life: health = minf(health + 45.0, 100.0)

func use_iodine() -> void:
	if iodine <= 0 or radiation < 1.0 or _busy > 0.0 or _reloading or _throw_t > 0.0 or dead: return
	iodine -= 1
	_heal_scale = 1.0
	var t := 1.2
	if vm and vm.has_method("use_item"): t = maxf(vm.use_item("iodine"), 0.5)
	_busy = t
	_heal_t = t
	Sfx.ui("iodine", -6.0)
	var my := _life
	await _wait(t * 0.8)
	if not dead and my == _life: radiation = maxf(radiation - 55.0, 0.0)

# ---------- Невпадь ----------
# Тепло: 0 — повне, 1 — край. Стиснута Невпадь випиває його за HOLD секунд, далі виривається сама.
const HOLD := 7.0
const THAW := 25.0
const NUMB := 2.6           # відкат: тремтять руки, біліє в очах
var cold := 0.0
var numb := 0.0
var _beat := 0.0
var _mist := 0.0
var _shiver := 0.0
var _said_cold := false
var _cold_life := -1
var _warm_spots: Array[Vector3] = []
var _world_pitch: AudioEffectPitchShift
var _pitch_slot := -1

func _stiffness() -> float:
	return smoothstep(0.04, 0.85, cold)

func _near_heat() -> bool:
	if Game.main.in_cellar(global_position) and global_position.y < -1.7: return true
	if _warm_spots.is_empty():
		_warm_spots.append(Game.world.marker("camp", "fire", Vector3(0, 0.15, -1)))
		_warm_spots.append(Game.world.marker("depot", "fire", Vector3(6, 0, 3)))
		_warm_spots.append(Game.world.marker("depot", "loot_1", Vector3(9, 0.9, 4)) + Vector3(-0.46, 0, -0.06))
		_warm_spots.append(Game.world.marker("pump", "lamp", Vector3(0, -1.2, 0)))
	for spot in _warm_spots:
		if spot.y < -0.8 and global_position.y >= -0.8: continue
		if global_position.distance_squared_to(spot) < 6.25: return true
	return false

# Найперше холоне долоня. Після четвертої секунди вже мерзне все тіло.
func _price(rd: float) -> void:
	var first := clampf(0.8 - slow_time, 0.0, rd)
	var late := clampf(slow_time + rd - 4.0, 0.0, rd)
	var middle := rd - first - late
	const REST := 1.0 - 0.8 * 0.30 - 3.2 * 0.032
	var cost := 0.55 if Game.gift == "flask" else 1.0
	cold = minf(1.0, cold + cost * (first * 0.30 + middle * 0.032 + late * (REST / (HOLD - 4.0))))
	if not god:
		health -= cost * (first * 10.0 + middle * 0.95 + late * 4.0)
		radiation = minf(radiation + rd * (0.8 + 2.0 * cold), 100.0)
	slow_time += rd

func _cold_signs(rd: float) -> void:
	_shiver += rd
	if cold >= 0.22 and not _said_cold and control and not Voice.is_speaking("Сорока") and not Voice.is_speaking("Орися"):
		_said_cold = true
		Voice.say("m2_07")
	if cold < 0.1 and not slow_on: return
	_mist -= rd
	if _mist <= 0.0:
		_mist = lerpf(2.6, 0.95, cold)
		var mouth := cam.to_global(Vector3(0.08, -0.16, -0.42))
		Fx.puff(mouth, Color(0.78, 0.87, 0.94, 0.06 + cold * 0.26), 0.30 + cold * 0.30)

func toggle_slow() -> void:
	if slow_on: stop_slow()
	elif has_drop and not dead and not lifted:
		if numb > 0.0 or cold > 0.8 or health <= 8.0:
			# Пальці ще не гнуться: крапля вислизає.
			Sfx.ui("drop_release", -14.0, 1.4)
			shake(0.4)
			if Game.hud: Game.hud._wake(Game.hud.drop, 2.5)
			return
		slow_on = true
		_cold_life = _life
		slow_time = 0.0
		_beat = 0.75
		_mist = 0.45
		Sfx.ui("land", -5.0, 0.47)
		Sfx.ui("drop_squeeze", -2.0)
		# Лише просторовий звук. Голос, серце й затвор зберігають свій ритм.
		var bus := AudioServer.get_bus_index("World")
		if not _world_pitch:
			_world_pitch = AudioEffectPitchShift.new()
			_pitch_slot = AudioServer.get_bus_effect_count(bus)
			AudioServer.add_bus_effect(bus, _world_pitch)
		AudioServer.set_bus_effect_enabled(bus, _pitch_slot, true)
		if _slow_snd.stream: _slow_snd.play()
		if vm: vm.set_drop(true, 0.0)
		# дощ довкола завмирає разом зі світом
		if Game.env and not Mats.is_indoor(global_position + Vector3(0, 1.5, 0)): Game.env.freeze_drops(global_position + Vector3(0, 1.6, 0), 9.0); _froze = true

func stop_slow(instant := false) -> void:
	if slow_on and not instant:
		Sfx.ui("land", -8.0, 0.58)
		Sfx.ui("drop_release", -3.0)
		Sfx.ui("cloth", -10.0, 1.55)
	slow_on = false
	if _froze and Game.env: Game.env.freeze_drops(Vector3.ZERO, 0.0)
	_froze = false
	if instant:
		if numb > 0.0 and Game.env: Game.env.fade(0.0)
		# У погребі сцена прибирає сповільнення, руки відігріваються поступово.
		if dead or _cold_life != _life or not Game.main.in_cellar(global_position):
			cold = 0.0
			_shiver = 0.0
			_said_cold = false
		numb = 0.0
		if Game.env: Game.env.chill(0.0)
		slow_amt = 0.0
		Engine.time_scale = 1.0
		Engine.physics_ticks_per_second = 60
		Sfx.slow(0.0)
		if _world_pitch:
			_world_pitch.pitch_scale = 1.0
			AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("World"), _pitch_slot, false)
		if _slow_snd: _slow_snd.volume_db = -60.0
		if vm: vm.set_drop(false, 0.0)
		if Game.env: Game.env.frost(0.0)

func _overcold() -> void:
	# Передержав: руки дубіють, а холодний слід кличе тих, хто йде на тепло.
	stop_slow()
	numb = NUMB
	if not god: health = maxf(health - 8.0, 4.0)
	Sfx.ui("drop_release", 0.0, 0.6)
	Sfx.ui("hurt", -8.0, 0.8)
	Game.make_noise(global_position, 45.0, self)
	Voice.say("m2_overcold")     # найважливіше пояснення: обриває власну попередню репліку

func _update_slow(rd: float) -> void:
	if get_tree().paused: return
	var old := slow_amt
	slow_amt = move_toward(slow_amt, 1.0 if slow_on else 0.0, rd * (5.0 if slow_on else 2.5))
	if slow_on:
		_price(rd)
		if _froze and Game.env: Game.env.freeze_drops(eye_pos(), 9.0)
		drop_used.emit(slow_time)
		# Серце рахує запас: що ближче край, то частіше.
		_beat -= rd
		if _beat <= 0.0:
			_beat = lerpf(1.0, 0.24, cold)
			Sfx.ui("land", lerpf(-24.0, -9.0, cold), 0.55)
		if cold > 0.72: shake((cold - 0.72) * 1.3)
		if health <= 4.0:
			health = 4.0
			stop_slow()
		elif cold >= 1.0: _overcold()
	elif cold > 0.0 or numb > 0.0:
		# Остання чверть холоду тримається в пальцях найдовше.
		var thaw := rd * (5.0 if _near_heat() else (0.5 if cold <= 0.25 else 1.0))
		if Game.gift == "flask": thaw *= 2.0
		cold = maxf(cold - thaw / THAW, 0.0)
		if numb > 0.0:
			numb = maxf(numb - rd, 0.0)
			shake(0.75 * sqrt(numb / NUMB))
			if Game.env: Game.env.fade(0.72 * smoothstep(0.0, 1.0, numb / NUMB), Color(0.75, 0.82, 0.86))
	elif slow_amt == 0.0 and old == 0.0: return
	if cold > 0.0: _cold_signs(rd)
	# Іній — це витрачене тепло: гусне до краю екрана, а відпустиш — поволі сходить.
	if Game.env: Game.env.frost(maxf(cold * 0.86 + 0.12 * slow_amt, 0.95 if numb > 0.0 else 0.0))
	if slow_amt == 0.0 and old == 0.0: return
	var ts := lerpf(1.0, SLOW, smoothstep(0.0, 1.0, slow_amt))
	Engine.time_scale = ts
	Engine.physics_ticks_per_second = int(60.0 / ts)
	Sfx.slow(slow_amt)
	if _world_pitch:
		_world_pitch.pitch_scale = lerpf(1.0, 0.68, slow_amt)
		if slow_amt == 0.0: AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("World"), _pitch_slot, false)
	_slow_snd.volume_db = linear_to_db(maxf(slow_amt * 0.5, 0.001))
	if vm:
		vm.set_drop(slow_amt > 0.02, slow_amt)
	if Game.env: Game.env.chill(slow_amt)
	if slow_amt == 0.0:
		_slow_snd.stop()
		if vm: vm.set_drop(false, 0.0)

# ---------- тіло ----------
func near_bullet(source: Vector3) -> void:
	if dead or _near_cd > 0.0: return
	_near_cd = 0.14
	var to := source - global_position
	var angle := wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI)
	if Game.hud: Game.hud.near_from(angle)
	_kick_v += Vector2(0.12, -sin(angle) * 0.25)

func damage(a: float, from: Vector3, kind := "bullet") -> void:
	if dead or god: return
	if Game.gift == "coat" and kind in ["bullet", "claw", "shock"]: a *= 0.8
	health -= a
	_hurt_fx = clampf(_hurt_fx + a * 0.035, 0.0, 1.0)
	_kick_v += Vector2(0.6, randf_range(-1, 1)) * clampf(a * 0.032, 0.22, 0.75)
	shake(clampf(a * 0.015, 0.1, 0.38))
	if kind == "bullet" and _near_cd <= 0.0:
		_near_cd = 0.14
		Sfx.ui("whiz", -7.0, 1.25)
	if kind != "cold" and kind != "storm":
		Sfx.ui("hurt", -4.0, randf_range(0.95, 1.05))
		if a > 12.0 and randf() < 0.35 and not Voice.is_speaking("Сорока"): Voice.say(Voice.pick("player_hurt"))
	if Game.hud and from != Vector3.ZERO:
		var to := from - global_position
		Game.hud.damage_from(wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI))
	if health <= 0.0: die(kind)

func add_radiation(a: float) -> void:
	radiation = clampf(radiation + a, 0.0, 100.0)

func die(cause: String) -> void:
	if dead: return
	dead = true
	if nook: nook.drop()
	health = 0.0
	stop_slow(true)
	Sfx.ui("death", -2.0)
	if vm: vm.equip("none")
	died.emit(cause)

func _update_body(rd: float) -> void:
	if get_tree().paused or dead or not Game.playing: return
	# радіація
	if rad_source > 0.0: add_radiation(rad_source * rd)
	else: radiation = maxf(radiation - rd * 0.12, 0.0)
	if radiation > 45.0 and not god:
		health -= rd * (radiation - 45.0) * 0.045
		if health <= 0.0: die("radiation")
	_geiger -= rd
	var lvl := rad_source + slow_amt * 3.0
	if lvl > 0.02 and _geiger <= 0.0:
		Sfx.ui("geiger_tick", -17.0 + minf(lvl, 6.0))
		_geiger = -log(maxf(randf(), 0.001)) / (1.5 + lvl * 5.0)
	_hurt_fx = move_toward(_hurt_fx, 0.0, rd * 0.55)
	if Game.env:
		Game.env.hurt(maxf(_hurt_fx, clampf((32.0 - health) / 32.0, 0.0, 1.0) * 0.75))
		Game.env.radiation(clampf(rad_source * 0.12 + maxf(radiation - 30.0, 0.0) / 120.0, 0.0, 1.0))
	var hv := clampf((38.0 - health) / 38.0, 0.0, 1.0)
	hv = maxf(hv, slow_amt * 0.8)
	_loop_vol(_heart, hv * 0.8)
	_loop_vol(_breath, clampf((0.55 - stamina) * 2.0, 0.0, 1.0) * 0.45)
	_said_low -= rd
	_said_rad -= rd
	if radiation > 45.0 and _said_rad <= 0.0:
		_said_rad = 60.0
		Voice.say(Voice.pick("player_rad"))
	if health < 25.0 and _said_low <= 0.0:
		_said_low = 40.0
		Voice.say(Voice.pick("player_low"))

var _said_rad := 0.0
func quiet() -> void:
	# Сценка забирає керування: серце й віддих стихають.
	_loop_vol(_heart, 0.0)
	_loop_vol(_breath, 0.0)
	if Game.env:
		Game.env.hurt(0.0)
		Game.env.radiation(0.0)

func _loop_vol(p: AudioStreamPlayer, v: float) -> void:
	if p.stream == null: return
	if v > 0.01 and not p.playing: p.play()
	if v <= 0.01 and p.playing: p.stop()
	p.volume_db = linear_to_db(maxf(v, 0.001))

# ---------- взаємодія ----------
func _update_aim() -> void:
	var best: Node = null
	var bd := 0.0
	if control and not dead and not nook:
		for n in get_tree().get_nodes_in_group("interact"):
			if not n.enabled or not n.is_visible_in_tree(): continue
			var to: Vector3 = n.global_position - cam.global_position
			var dist := to.length()
			if dist > n.reach: continue
			var dot := to.normalized().dot(aim_dir())
			if dot < n.cone: continue
			var sc := dot - dist * 0.05
			if best == null or sc > bd:
				best = n
				bd = sc
	if best and _walled(best): best = null
	if best != _aim_target:
		_aim_target = best
	if Game.hud: Game.hud.prompt(("E — " + best.prompt) if best else ("E — вилізти, Ctrl — не дихати, G — кришка" if nook else ""))

func _walled(n: Node3D) -> bool:
	# Крізь стіну нічого не взяти. Запас — бо сама річ часто лежить усередині свого колайдера.
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, n.global_position, 1, [get_rid()])
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return not h.is_empty() and n.global_position.distance_to(h["position"]) > n.margin

func interact() -> void:
	if nook:
		nook.leave()
		return
	if _aim_target and is_instance_valid(_aim_target) and _aim_target.enabled:
		_aim_target.use(self)

func _update_hud() -> void:
	var h = Game.hud
	if h == null: return
	h.set_health(health, 100.0)
	h.set_radiation(radiation)
	if WEAPONS.has(current): h.set_ammo(mag[current], res[current], current)
	else: h.set_ammo(-1, -1, current)
	h.set_items(bandages, iodine, lids)
	h.set_drop(has_drop, slow_on)
	var mode := "dot"
	var spr := 0.0
	if WEAPONS.has(current):
		mode = "gun" if ads < 0.55 else "none"
		spr = _spread()
	if get_meta("sprinting", false) or dead or not control: mode = "none"
	h.crosshair(mode, spr)
