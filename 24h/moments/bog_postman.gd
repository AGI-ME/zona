extends "res://moments/bog.gd"

const DARK := "#211e1a"
const LEATHER := "#3d2414"
const BAG := Vector3(0.11,1.25,0.23)
# Для кожної дороги перевірено обидва боки розкиду оман.
const SITES := [
	[Vector2(-55, 6), Vector2(-53, 8), Vector2(-55.5, 25.35), Vector2(-59.5, 25.5)],
	[Vector2(-59, 7.5), Vector2(-54, 7), Vector2(-77, 28), Vector2(-53, 28)],
	[Vector2(-70, -1), Vector2(-54, 6), Vector2(-55.5, 25.35), Vector2(-59.5, 25.5)],
	[Vector2(-74, 34), Vector2(-76, 37), Vector2(-58, 8), Vector2(-53, 28)],
	[Vector2(-58.5, 7.5), Vector2(-54, 7), Vector2(-59.5, 25.5), Vector2(-53, 28)],
	[Vector2(-74, 38), Vector2(-73, 36), Vector2(-57, 8), Vector2(-53, 28)]
]
var flag := Node3D.new()
var bag: Interactable
var taken := false

func _ready() -> void:
	set_meta("surface","mud")
	var top := PackedVector3Array()
	var bottom := PackedVector3Array()
	for i in 12:
		var dir := Vector3(cos(i*TAU/12),0,sin(i*TAU/12))
		top.append(dir*1.02 + Vector3.UP*0.08)
		bottom.append(dir*(2.36 + sin(i*2.3)*0.12) - Vector3.UP*0.62)
	_bank(bottom, top)
	_rod(Vector3(0,-0.3,0), Vector3(0.31,3.45,0), 0.095, WOOD)
	_wall(Vector3(0.15,1.72,0), Vector3(0.18,3.46,0.18), Basis(Vector3.BACK,-0.09))
	_box(WOOD,Vector3(0.25,2.79,0.12),Vector3(1.26,0.42,0.07))
	var label := Label3D.new()
	label.text = "ПОШТА"
	label.font = preload("res://ui/style.gd").typed()
	label.font_size = 64
	label.pixel_size = 0.0047
	label.shaded = true
	label.modulate = Color(0.62, 0.58, 0.47)
	label.outline_size = 0
	label.position = Vector3(0.25,2.79,0.16)
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(label)
	_rod(Vector3(0.19,2.06,0.18),Vector3(0.19,2.21,0.18),0.155,DARK,16)
	_box(DARK,Vector3(0.19,2.07,0.37),Vector3(0.24,0.034,0.18),Basis(Vector3.RIGHT,0.23))
	_box(LEATHER,BAG,Vector3(0.5,0.38,0.22))
	_box(LEATHER,BAG + Vector3(0,0.11,0.12),Vector3(0.51,0.19,0.04))
	for s in [-1,1]:
		_rod(BAG + Vector3(s*0.22,0.15,0),Vector3(0.16,1.97,0.04),0.023,LEATHER)
		_box(DARK,BAG + Vector3(s*0.15,-0.05,0.15),Vector3(0.044,0.22,0.024))
		_box(RUST,BAG + Vector3(s*0.15,-0.05,0.17),Vector3(0.062,0.05,0.023))
	_bike()
	_finish()
	add_child(flag)
	flag.position = Vector3(0.29,3.3,0)
	for i in 6:
		_box("#6d1a12",Vector3(0.06+i*0.075,-0.03*i*i,0.05*sin(i*1.7)),Vector3(0.1,0.2-0.012*i,0.012),Basis(Vector3.BACK,-i*0.2))
	_merge("#6d1a12",flag)
	bag = Interactable.make(self,to_global(BAG),"зазирнути в торбу",_take)
	bag.enabled = false

func _take() -> void:
	if taken or get_parent().state != "active" or Game.player.dead: return
	taken = true
	Game.player.bandages += 1
	Game.player.lids += 2
	Sfx.ui("pickup",-4)
	get_parent().cue("m2_postman")

func _bike() -> void:
	frame = Transform3D(Basis(Vector3.RIGHT,0.16),Vector3(0,0.08,-0.34))
	var seat := Vector3(-0.18,0.93,0)
	var crank := Vector3(-0.06,0.33,0)
	var fork := Vector3(0.39,0.88,0)
	for x in [-0.55,0.55]:
		var hub := Vector3(x,0.34,0)
		for i in 24:
			var a := i * TAU/24
			var b := (i+1) * TAU/24
			var point := hub + Vector3(cos(a),sin(a),0)*0.32
			_rod(point,hub + Vector3(cos(b),sin(b),0)*0.32,0.024,DARK,6)
			if i%2 == 0: _rod(hub,point,0.004,RUST,4)
		_rod(hub,seat if x<0 else fork,0.021)
		if x<0:
			_rod(hub,crank,0.019)
			_rod(hub,Vector3(-0.69,0.75,0),0.014)
	_rod(crank,seat,0.027)
	_rod(crank,fork,0.026)
	_rod(seat,fork,0.022)
	_rod(fork,Vector3(0.35,1.06,0),0.021)
	_rod(Vector3(0.35,1.06,-0.28),Vector3(0.35,1.06,0.28),0.018)
	_box(DARK,seat+Vector3.UP*0.05,Vector3(0.25,0.08,0.16))
	_box(RUST,Vector3(-0.57,0.75,0),Vector3(0.48,0.04,0.2))
	_wall(Vector3(0,0.46,0),Vector3(1.61,0.91,0.16))
	frame = Transform3D.IDENTITY
