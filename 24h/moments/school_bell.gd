extends Node3D

const Parts := preload("res://moments/hide_spot.gd")
const RING := 5.5
var count := 0
var until_ring: float
var phase := "waiting"
var elapsed := 0.0
var _strike := 0.0
var _hammer: Node3D
var _relay: AudioStreamPlayer3D
var _hum: AudioStreamPlayer3D
var _gong: AudioStreamPlayer3D
var _sample := false
var _rng: RandomNumberGenerator

func setup(origin: Vector3, rng: RandomNumberGenerator) -> void:
	_rng = rng
	until_ring = rng.randf_range(25.0, 45.0)
	global_position = origin + Vector3(0, 2.99, 7.54)
	var iron := Parts.mat(Color(0.15, 0.14, 0.12))
	var enamel := Parts.mat(Color(0.2, 0.052, 0.034))
	enamel.metallic = 0.55
	enamel.roughness = 0.62
	Parts.box(self, Vector3(0.26, 0.46, 0.045), Vector3(0, -0.047, -0.023), iron)
	Parts.box(self, Vector3(0.18, 0.1, 0.1), Vector3(0, -0.217, -0.08), iron)
	var bowl := MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 0.175
	dome.height = 0.19
	dome.is_hemisphere = true
	dome.radial_segments = 24
	dome.rings = 8
	bowl.mesh = dome
	bowl.material_override = enamel
	bowl.rotation.x = -PI / 2
	bowl.position.z = -0.075
	add_child(bowl)
	Parts.box(self, Vector3.ONE * 0.026, Vector3(0, 0, -0.17), iron)
	_hammer = Node3D.new()
	add_child(_hammer)
	_hammer.position = Vector3(0.07, -0.22, -0.105)
	Parts.box(_hammer, Vector3(0.014, 0.16, 0.014), Vector3(0.06, 0.05, 0), iron, Vector3(0, 0, -0.88))
	Parts.box(_hammer, Vector3.ONE * 0.046, Vector3(0.12, 0.1, 0), iron)

func _sound_setup() -> void:
	_sample = Sfx.has("school_bell")
	_gong = Sfx.attach("school_bell" if _sample else "hit_metal", self, 2.0, false, 90)
	_relay = Sfx.attach("relay" if Sfx.has("relay") else "hit_metal", self, -3, false, 75)
	_hum = Sfx.attach("amb_school", self, -8, false, 70)
	_hum.pitch_scale = 2.4
	_gong.unit_size = 15

func _stun(b: Taper) -> void:
	b._swing += 1
	b._set_state("bell")
	b._deaf = RING + 1.0 - elapsed
	b._known = null
	b.susp = 0.0
	b.velocity = Vector3.ZERO
	b._speed = 0.0
	b._act = 0.0

func stop(b: Taper) -> void:
	if _gong:
		_relay.stop()
		_hum.stop()
		_gong.stop()
	_hammer.rotation.z = 0.0
	if b.state == "bell":
		b._deaf = 0.0
		b._roam()
	phase = "off"

func tick(d: float, b: Taper) -> void:
	if phase == "off": return
	if b.state in ["calm", "dead", "leave", "frozen"]:
		stop(b)
		return
	until_ring -= d
	if phase == "waiting" and until_ring <= 1.2:
		if not _gong: _sound_setup()
		phase = "warning"
		_relay.pitch_scale = 0.72
		_relay.play()
		_hum.play()
	if phase == "warning" and until_ring <= 0.0:
		phase = "ring"
		count += 1
		until_ring += _rng.randf_range(35.0, 55.0)
		elapsed = 0.0
		_strike = 0.0
		_hum.stop()
		_stun(b)
	if phase == "ring":
		if b.state != "bell": _stun(b)
		if b._act <= 0.0: b._once("hit", 1.25, 0.62, 0.08)
		var dying := count == 3 and elapsed > RING - 0.75
		_hammer.rotation.z = 0.3 * sin(elapsed * (22.0 if dying else 49.0))
		if elapsed >= _strike:
			_gong.pitch_scale = 0.69 if dying else (1.0 if _sample else 1.42)
			_gong.play()
			_strike += maxf(0.12, _gong.stream.get_length()) if _sample else (0.29 if dying else 0.13)
		elapsed += d
		if elapsed >= RING:
			_gong.stop()
			_hammer.rotation.z = 0.0
			phase = "quiet"
			if count == 1: get_parent().cue("m4_bell", false, 0.0, _quiet)
	elif phase == "quiet":
		elapsed += d
		if elapsed >= RING + 1.0:
			stop(b)
			b.keen = 10.0
			if count < 3: phase = "waiting"

func _quiet() -> bool:
	return phase == "quiet" and not get_parent().taken
