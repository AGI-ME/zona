extends Node3D
var p:=CharacterBody3D.new()
var cam:=Camera3D.new()
func _ready():
	var e:=WorldEnvironment.new(); e.environment=Environment.new(); add_child(e)
	e.environment.background_mode=Environment.BG_COLOR; e.environment.background_color=Color(.35,.38,.38)
	e.environment.fog_enabled=true; e.environment.fog_density=.03; e.environment.fog_light_color=Color(.35,.38,.38)
	var l:=DirectionalLight3D.new(); l.rotation_degrees=Vector3(-40,30,0); add_child(l)
	var g:=CSGBox3D.new(); g.size=Vector3(300,1,300); g.position.y=-.5; g.use_collision=true; add_child(g)
	var c:=CollisionShape3D.new(); c.shape=CapsuleShape3D.new(); c.position.y=1; p.add_child(c)
	cam.position.y=1.7; p.add_child(cam); add_child(p); p.position.y=.1
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
func _input(ev):
	if ev is InputEventMouseMotion: p.rotate_y(-ev.relative.x*.002); cam.rotation.x=clamp(cam.rotation.x-ev.relative.y*.002,-1.4,1.4)
	if ev.is_action_pressed("ui_cancel"): get_tree().quit()
func _physics_process(d):
	var v:=Vector3(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),0,float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	v=p.basis*v.normalized()*(6.5 if Input.is_key_pressed(KEY_SHIFT) else 3.5)
	p.velocity=Vector3(v.x,p.velocity.y-9.8*d,v.z); p.move_and_slide()
