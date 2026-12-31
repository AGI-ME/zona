class_name Step
# Крок на сходинку — однаковий для листоноші, людей і заброд. З болота на настил видираються й вище.
static func up(b: CharacterBody3D, motion: Vector3, top := 0.4) -> void:
	motion.y = 0.0
	if not b.is_on_floor() or motion.length() < 0.0005: return
	var dir := motion.normalized()
	var t := b.global_transform
	if not b.test_move(t, dir * maxf(motion.length(), 0.06)): return
	for h in [0.2, 0.4, 0.58]:
		if h > top + 0.001: return
		var lift := Vector3(0, h, 0)
		if b.test_move(t, lift): return
		var over := t.translated(lift)
		if b.test_move(over, dir * 0.2): continue
		# Чи є там рівне місце — дивимося трохи далі, бо край сходинки капсула торкає навскоси.
		var kc := KinematicCollision3D.new()
		if b.test_move(over.translated(dir * 0.2), -lift - Vector3(0, 0.02, 0), kc) and kc.get_normal().y > 0.7:
			var k2 := KinematicCollision3D.new()
			if b.test_move(over.translated(dir * 0.1), -lift - Vector3(0, 0.02, 0), k2):
				var rise: float = h + k2.get_travel().y
				if rise > 0.02: b.global_position += dir * 0.1 + Vector3(0, rise, 0)
		return
