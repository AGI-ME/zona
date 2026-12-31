class_name BodyMod extends SkeletonModifier3D
# Поверх циклу ходи/стояння: разова дія верхом тіла, доворот хребта на ціль, голова, щелепа, ліва рука на цівці.
# Працює в осях скелета (модель у ньому дивиться на +Z). Нічого не створює під час гри.

const SPINE := [&"Spine", &"Spine1", &"Spine2"]
const FULL := [&"Hips", &"LeftUpLeg", &"LeftLeg", &"LeftFoot", &"LeftToeBase", &"RightUpLeg", &"RightLeg", &"RightFoot", &"RightToeBase"]

var id := {}                     # кістка -> номер
var upper: PackedInt32Array      # кістки верху (без хребта-основи)
var i_hips := -1
var i_sp := [-1, -1, -1]
var i_neck := -1
var i_head := -1
var i_jaw := -1
var arm_l := [-1, -1, -1]
var arm_r := [-1, -1, -1]
var legs := [-1, -1]
var jaw_rest := Quaternion.IDENTITY

# разова дія
var act_anim: Animation
var act_tracks: PackedInt32Array
var act_hips := -1
var act_spine := -1
var _last_pose: Array[Quaternion] = []   # поза верху після дії в попередньому кадрі
var _from_pose: Array[Quaternion] = []
var _from_w := 0.0
var act_t := 0.0
var act_len := 0.0
var act_w := 0.0
var act_speed := 1.0
var act_full := false            # чи веде дія й ноги (стоячи)
var act_in := 0.12
var act_out := 0.25

# прицілювання й погляд
var aiming := false              # поза тіла вже прицільна (зброя дивиться вперед)
var aim_w := 0.0
var aim_to := Vector3.ZERO       # у світі
var look_w := 0.0
var look_to := Vector3.ZERO
var look_k := 7.0                # швидкість повороту голови
var weapon_fwd := Vector3.BACK   # куди дивиться ствол у системі правої кисті
var recoil := 0.0
var flinch := Vector3.ZERO       # кутовий поштовх тулуба (осі скелета)
var hips_yaw := 0.0              # ноги довернуті в бік руху, верх лишається

# біг із піднятою зброєю: ноги біжать, верх тримає прицільну позу
var brace := false
var brace_anim: Animation
var _brace_w := 0.0
var _brace_tr: PackedInt32Array
var _brace_h := -1
var _brace_s := -1

var lean := 0.0                  # нахил тулуба вперед на бігу, рад
var _lean := 0.0

# голос
var mouth := 0.0
var _mouth := 0.0
var _nod := 0.0
var _time := 0.0
var nod_t := 9.0
var nod_a := 1.0

# ліва рука
var grip_node: Node3D            # куди класти ліву кисть (світ)
var grip_w := 0.0
var grip_rot := Quaternion.IDENTITY   # обертання лівої кисті відносно зброї
var _yaw := 0.0
var _pitch := 0.0
# готова поза після всіх доворотів (поза виклику скелет повертає лише чисту анімацію)
var ran := false
var out_head := Transform3D()
var out_chest := Transform3D()
var out_hand := Transform3D()
var probe := {}                  # для перевірок: кістка -> положення
var _ly := 0.0
var _lp := 0.0

func bind(sk: Skeleton3D) -> void:
	for i in sk.get_bone_count(): id[sk.get_bone_name(i)] = i
	i_hips = id[&"Hips"]
	for k in 3: i_sp[k] = id[SPINE[k]]
	i_neck = id[&"Neck"]; i_head = id[&"Head"]; i_jaw = id.get(&"Jaw", -1)
	arm_l = [id[&"LeftArm"], id[&"LeftForeArm"], id[&"LeftHand"]]
	arm_r = [id[&"RightArm"], id[&"RightForeArm"], id[&"RightHand"]]
	legs = [id[&"LeftUpLeg"], id[&"RightUpLeg"]]
	if i_jaw >= 0: jaw_rest = sk.get_bone_rest(i_jaw).basis.get_rotation_quaternion()
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if not (StringName(n) in FULL) and n != "Spine" and n != "Jaw": upper.append(i)

func play_act(an: Animation, full := false, speed := 1.0, t_in := 0.12, t_out := 0.25, arms := "") -> void:
	# arms: "" — увесь верх; "R", "L", "LR" — лише ці руки, тулуб лишається в позі
	act_anim = an
	act_tracks.resize(upper.size())
	var sk := get_skeleton()
	for k in upper.size():
		var bn := sk.get_bone_name(upper[k])
		var use := arms == "" or (bn.begins_with("Right") and "R" in arms) or (bn.begins_with("Left") and "L" in arms)
		act_tracks[k] = an.find_track(NodePath(".:" + bn), Animation.TYPE_ROTATION_3D) if use else -1
	act_hips = an.find_track(NodePath(".:Hips"), Animation.TYPE_ROTATION_3D) if arms == "" else -1
	act_spine = an.find_track(NodePath(".:Spine"), Animation.TYPE_ROTATION_3D)
	# нова дія поверх незакінченої — без стрибка: стару позу тримаємо й розчиняємо
	if act_w > 0.05 and _last_pose.size() == upper.size():
		_from_pose = _last_pose.duplicate(); _from_w = act_w
	act_t = 0.0; act_len = an.length; act_speed = speed; act_full = full
	act_in = t_in; act_out = t_out

func set_brace(an: Animation) -> void:
	brace_anim = an
	var sk := get_skeleton()
	_brace_tr.resize(upper.size())
	for k in upper.size(): _brace_tr[k] = an.find_track(NodePath(".:" + sk.get_bone_name(upper[k])), Animation.TYPE_ROTATION_3D)
	_brace_h = an.find_track(NodePath(".:Hips"), Animation.TYPE_ROTATION_3D)
	_brace_s = an.find_track(NodePath(".:Spine"), Animation.TYPE_ROTATION_3D)

func stop_act() -> void:
	if act_anim: act_t = maxf(act_t, act_len - act_out)

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or i_hips < 0: return
	_time += delta
	# 0) ноги в бік руху
	if absf(hips_yaw) > 0.01:
		var qy := Quaternion(Vector3.UP, hips_yaw)
		var hq := sk.get_bone_pose_rotation(i_hips)
		var nh := qy * hq
		sk.set_bone_pose_rotation(i_hips, nh)
		sk.set_bone_pose_rotation(i_sp[0], nh.inverse() * hq * sk.get_bone_pose_rotation(i_sp[0]))
	_brace_w = move_toward(_brace_w, 1.0 if brace and brace_anim else 0.0, delta * 6.0)
	if _brace_w > 0.001:
		var bw := smoothstep(0.0, 1.0, _brace_w)
		var bt := fmod(_time, brace_anim.length)
		if _brace_h >= 0 and _brace_s >= 0:
			var bg := brace_anim.rotation_track_interpolate(_brace_h, bt) * brace_anim.rotation_track_interpolate(_brace_s, bt)
			sk.set_bone_pose_rotation(i_sp[0], sk.get_bone_pose_rotation(i_sp[0]).slerp(sk.get_bone_pose_rotation(i_hips).inverse() * bg, bw * 0.85))
		for k in upper.size():
			if _brace_tr[k] >= 0: sk.set_bone_pose_rotation(upper[k], sk.get_bone_pose_rotation(upper[k]).slerp(brace_anim.rotation_track_interpolate(_brace_tr[k], bt), bw))
	_lean = lerpf(_lean, lean, 1.0 - exp(-6.0 * delta))
	if absf(_lean) > 0.004:
		_turn(sk, i_sp[0], Quaternion(Vector3.RIGHT, _lean * 0.6))
		_turn(sk, i_sp[2], Quaternion(Vector3.RIGHT, _lean * 0.4))
		_turn(sk, i_neck, Quaternion(Vector3.RIGHT, -_lean * 0.6))
	# 1) дія
	if act_anim:
		act_t += delta * act_speed
		if act_t >= act_len: act_anim = null; act_w = 0.0
		else:
			var w := smoothstep(0.0, 1.0, minf(act_t / act_in, (act_len - act_t) / act_out))
			act_w = w
			if act_hips >= 0:
				var g := act_anim.rotation_track_interpolate(act_hips, act_t) * act_anim.rotation_track_interpolate(act_spine, act_t)
				var loc := sk.get_bone_pose_rotation(i_hips).inverse() * g
				sk.set_bone_pose_rotation(i_sp[0], sk.get_bone_pose_rotation(i_sp[0]).slerp(loc, w))
			for k in upper.size():
				var tr := act_tracks[k]
				if tr >= 0:
					var b := upper[k]
					sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(act_anim.rotation_track_interpolate(tr, act_t), w))
			if _from_w > 0.01:
				for k in upper.size(): sk.set_bone_pose_rotation(upper[k], sk.get_bone_pose_rotation(upper[k]).slerp(_from_pose[k], _from_w))
				_from_w = move_toward(_from_w, 0.0, delta * 4.0)
			_last_pose.resize(upper.size())
			for k in upper.size(): _last_pose[k] = sk.get_bone_pose_rotation(upper[k])
	var inv := sk.global_transform.affine_inverse()
	# 2) поштовх від влучання
	if flinch.length_squared() > 0.0001:
		_turn(sk, i_sp[1], Quaternion.from_euler(flinch))
		flinch = flinch.lerp(Vector3.ZERO, 1.0 - exp(-7.0 * delta))
	# 3) прицілювання: крутимо хребет, доки ствол (або груди) не дивиться на ціль
	if aim_w > 0.001:
		var hand := sk.get_bone_global_pose(arm_r[2])
		var from: Vector3
		var origin: Vector3
		if aiming:
			from = (hand.basis * weapon_fwd).normalized(); origin = hand.origin
		else:
			from = Vector3.BACK; origin = sk.get_bone_global_pose(i_sp[2]).origin
		var to := (inv * aim_to - origin).normalized()
		var y := wrapf(atan2(to.x, to.z) - atan2(from.x, from.z), -PI, PI)
		var p := asin(clampf(to.y, -1, 1)) - asin(clampf(from.y, -1, 1))
		var k := 1.0 - exp(-14.0 * delta)
		_yaw = lerpf(_yaw, clampf(y, -1.25, 1.25), k); _pitch = lerpf(_pitch, clampf(p, -0.8, 0.8), k)
	else:
		_yaw = lerpf(_yaw, 0.0, 1.0 - exp(-8.0 * delta)); _pitch = lerpf(_pitch, 0.0, 1.0 - exp(-8.0 * delta))
	if absf(_yaw) + absf(_pitch) > 0.002:
		var m := aim_w if aim_w > 0.001 else 1.0
		var right := Vector3(cos(_yaw), 0, -sin(_yaw))
		for k in 3:
			var share: float = [0.25, 0.33, 0.42][k]
			_turn(sk, i_sp[k], Quaternion(right, -_pitch * share * m) * Quaternion(Vector3.UP, _yaw * share * m))
	if recoil > 0.001:
		_turn(sk, i_sp[2], Quaternion(Vector3.RIGHT, -recoil * 0.075))
		_turn(sk, arm_r[0], Quaternion(Vector3.RIGHT, -recoil * 0.05))
		recoil = lerpf(recoil, 0.0, 1.0 - exp(-13.0 * delta))
	# 4) голова
	var ly := 0.0
	var lp := 0.0
	if look_w > 0.001:
		var hg := sk.get_bone_global_pose(i_head)
		var ch := sk.get_bone_global_pose(i_sp[2]).basis
		var to2 := (inv * look_to - hg.origin - hg.basis.y * 0.08).normalized()
		var f := (ch * Vector3.BACK)
		ly = clampf(wrapf(atan2(to2.x, to2.z) - atan2(f.x, f.z), -PI, PI), -1.15, 1.15) * look_w
		var hf := hg.basis * Vector3.BACK
		lp = clampf(asin(clampf(to2.y, -1, 1)) - asin(clampf(hf.y, -1, 1)), -0.6, 0.6) * look_w
		ly -= clampf(wrapf(atan2(hf.x, hf.z) - atan2(f.x, f.z), -PI, PI), -1.0, 1.0) * look_w
	var kl := 1.0 - exp(-look_k * delta)
	_ly = lerpf(_ly, ly, kl); _lp = lerpf(_lp, lp, kl)
	if absf(_ly) + absf(_lp) > 0.002:
		_turn(sk, i_neck, Quaternion(Vector3.UP, _ly * 0.4) * Quaternion(Vector3.RIGHT, -_lp * 0.35))
		_turn(sk, i_head, Quaternion(Vector3.UP, _ly * 0.6) * Quaternion(Vector3(cos(_ly), 0, -sin(_ly)), -_lp * 0.65))
	# 5) голос: щелепа й дрібні кивки
	_mouth = lerpf(_mouth, mouth, 1.0 - exp(-26.0 * delta))
	if _mouth > 0.004:
		if i_jaw >= 0: sk.set_bone_pose_rotation(i_jaw, jaw_rest * Quaternion(Vector3.RIGHT, _mouth * 0.24))
		_nod = lerpf(_nod, _mouth, 1.0 - exp(-6.0 * delta))
		sk.set_bone_pose_rotation(i_head, sk.get_bone_pose_rotation(i_head) * Quaternion.from_euler(Vector3(_nod * 0.10 * sin(_time * 7.3), _nod * 0.07 * sin(_time * 3.1), _nod * 0.05 * sin(_time * 4.3))))
	elif i_jaw >= 0: sk.set_bone_pose_rotation(i_jaw, jaw_rest)
	if nod_t < 1.1:
		nod_t += delta
		_turn(sk, i_head, Quaternion(Vector3.RIGHT, 0.17 * nod_a * sin(nod_t * 11.0) * exp(-nod_t * 2.6) * smoothstep(0.0, 0.12, nod_t)))
	# 6) ліва рука тримає цівку
	if grip_w > 0.001 and grip_node:
		var hand := sk.get_bone_global_pose(arm_r[2])
		var gt: Transform3D = hand * (grip_node.get_meta("in_hand") as Transform3D)
		_ik_left(sk, gt, grip_w)
	out_head = sk.get_bone_global_pose(i_head); out_chest = sk.get_bone_global_pose(i_sp[2]); out_hand = sk.get_bone_global_pose(arm_r[2]); ran = true
	for b in probe: probe[b] = sk.get_bone_global_pose(b)

func _turn(sk: Skeleton3D, b: int, q: Quaternion) -> void:
	# повернути кістку на q в осях скелета
	var par := sk.get_bone_parent(b)
	var pq := sk.get_bone_global_pose(par).basis.get_rotation_quaternion() if par >= 0 else Quaternion.IDENTITY
	sk.set_bone_pose_rotation(b, (pq.inverse() * q * pq * sk.get_bone_pose_rotation(b)).normalized())

func _ik_left(sk: Skeleton3D, target: Transform3D, w: float) -> void:
	var a := sk.get_bone_global_pose(arm_l[0]); var b := sk.get_bone_global_pose(arm_l[1]); var c := sk.get_bone_global_pose(arm_l[2])
	var hq := c.basis.get_rotation_quaternion()
	var goal := c.origin.lerp(target.origin, w)
	# далеко до цівки (рушниця) — подати вперед і плече
	var far := a.origin.distance_to(goal) - (a.origin.distance_to(b.origin) + b.origin.distance_to(c.origin)) * 0.985
	if far > 0.0:
		var sh := sk.get_bone_parent(arm_l[0]); var so := sk.get_bone_global_pose(sh).origin
		var q := Quaternion((a.origin - so).normalized(), (goal - so).normalized())
		var an := q.get_angle()
		if an > 0.01: _turn(sk, sh, Quaternion(q.get_axis().normalized(), minf(minf(an, 0.62), far * 6.0)))
		a = sk.get_bone_global_pose(arm_l[0]); b = sk.get_bone_global_pose(arm_l[1]); c = sk.get_bone_global_pose(arm_l[2])
	var l1 := a.origin.distance_to(b.origin); var l2 := b.origin.distance_to(c.origin)
	var d := goal - a.origin; var D := clampf(d.length(), 0.05, (l1 + l2) * 0.995); var dn := d.normalized()
	var hint := (b.origin - (a.origin + c.origin) * 0.5); hint = hint + Vector3(0.1, -0.25, 0)
	var x := (l1 * l1 - l2 * l2 + D * D) / (2.0 * D); var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
	var k := (hint - dn * hint.dot(dn)).normalized()
	var elbow := a.origin + dn * x + k * h
	_turn(sk, arm_l[0], Quaternion((b.origin - a.origin).normalized(), (elbow - a.origin).normalized()))
	b = sk.get_bone_global_pose(arm_l[1]); c = sk.get_bone_global_pose(arm_l[2])
	_turn(sk, arm_l[1], Quaternion((c.origin - b.origin).normalized(), (a.origin + dn * D - b.origin).normalized()))
	var pq := sk.get_bone_global_pose(arm_l[1]).basis.get_rotation_quaternion()
	var want := target.basis.get_rotation_quaternion() * grip_rot
	sk.set_bone_pose_rotation(arm_l[2], (pq.inverse() * hq.slerp(want, w)).normalized())
