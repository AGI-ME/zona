extends "res://main.gd"
const POS=[Vector3(0,.1,20),Vector3(0,.1,0),Vector3(60,.1,0),Vector3(-60,.1,0),Vector3(0,.1,-60),Vector3(60,.1,-70)]
const TXT=["Полинь-7. Дійди до бункера на півночі.","1. МАРЕВО: кидай гайки (G), шукай безпечний шлях","2. ПОШУК: іди за стрілкою, E — взяти","3. РУЇНИ: відбий засідку","4. ШЕПТУН: він тебе чує…","5. БУРЯ! До укриття — 50 секунд!"]
var lab:=Label.new(); var hp:=100.0; var rad:=0.0; var ammo:=8; var m:=0; var t:=0.0; var foes:=[]; var nuts:=[]
var torch:=SpotLight3D.new(); var find:Node3D; var gun:Node3D; var pl:=AudioStreamPlayer.new(); var boost:=false; var env:Environment
func mat(n,s=.3):
	var a:=StandardMaterial3D.new(); a.albedo_texture=load("res://assets/textures/%s/color.jpg"%n); a.uv1_triplanar=true; a.uv1_world_triplanar=true; a.uv1_scale=Vector3.ONE*s; a.roughness=.6; return a
func box(q,s,n):
	var b:=CSGBox3D.new(); b.size=s; b.position=q; b.use_collision=true; b.material=mat(n); add_child(b)
func mdl(f,q,s=1.0,par:Node=self):
	var r=load("res://assets/"+f); if r==null: return Node3D.new()
	var o=r.instantiate(); par.add_child(o); o.position=q; o.scale*=s; return o
func snd(f0,f1,len,noise):
	var w:=AudioStreamWAV.new(); w.format=AudioStreamWAV.FORMAT_16_BITS; w.mix_rate=22050; var b:=PackedByteArray(); var n:=int(len*22050); b.resize(n*2); var ph:=0.0
	for i in n:
		var k:=float(i)/n; ph+=lerpf(f0,f1,k)/22050*TAU; b.encode_s16(i*2,int((sin(ph)*(1-noise)+randf_range(-1,1)*noise)*pow(1-k,3)*20000))
	w.data=b; pl.stream=w; pl.play()
func _ready():
	super(); add_child(pl)
	for c in get_children():
		if c is WorldEnvironment: env=c.environment
		if c is CSGBox3D: c.material=mat("brown_mud_leaves_01")
		if c is DirectionalLight3D: c.light_energy=.5
	for i in 90:
		var a:=randf()*TAU; mdl("models/dead_tree_trunk_02/dead_tree_trunk_02.gltf",Vector3(cos(a),0,sin(a))*randf_range(95,130)).rotation=Vector3(PI/2,a,0)
	for c in [Vector3(-60,0,-20),Vector3(0,0,-75),Vector3(60,0,-100)]:
		box(c+Vector3(-7,2,0),Vector3(.4,4,14),"cracked_concrete_wall"); box(c+Vector3(7,2,0),Vector3(.4,4,14),"cracked_concrete_wall"); box(c+Vector3(0,2,-7),Vector3(14,4,.4),"brick_4")
		box(c+Vector3(-4.5,2,7),Vector3(5,4,.4),"concrete_wall_008"); box(c+Vector3(4.5,2,7),Vector3(5,4,.4),"concrete_wall_008"); if c.x>=0: box(c+Vector3(0,4,0),Vector3(14.4,.3,14.4),"dirty_concrete")
	for i in 5: box(Vector3(-68+i*4,.6,-10),Vector3(2,1.2,.5),"concrete_wall_008")
	torch.spot_range=25; torch.light_energy=4; torch.visible=false; cam.add_child(torch)
	gun=mdl("models/service_pistol/service_pistol.gltf",Vector3(.2,-.18,-.45),1,cam); gun.rotation.y=PI/2
	var u:=CanvasLayer.new(); add_child(u); u.add_child(lab); lab.position=Vector2(30,30); lab.add_theme_font_size_override("font_size",24)
	jump(0)
func foe(f,q,s,h,sp):
	var o:=Node3D.new(); add_child(o); o.position=q; mdl("people_creatures_props/"+f,Vector3.ZERO,s,o); o.set_meta("h",h); o.set_meta("s",sp); foes.append(o)
	for a in o.find_children("*","AnimationPlayer",true,false):
		if a.get_animation_list().size()>0: a.play(a.get_animation_list()[-1])
func jump(i):
	m=i; hp=100; rad=0; ammo=8; t=0; boost=false; p.position=POS[i]; p.rotation=Vector3.ZERO; p.velocity=Vector3.ZERO; cam.rotation=Vector3.ZERO
	for f in foes: f.queue_free()
	foes=[]; if find: find.queue_free(); find=null
	torch.visible=i==4; env.background_color=Color(.4,.12,.06) if i==5 else Color(.35,.38,.38); env.fog_light_color=env.background_color
	if i==1: foe("mutant_walker.glb",Vector3(0,0,-22),.55,3,1.2)
	if i==2: find=mdl("models/vintage_oil_lamp/vintage_oil_lamp.gltf",Vector3(60+randf_range(-15,15),0,-18))
	if i==3:
		for k in 3: foe("soldier_heavy.glb",Vector3(-65+k*5,0,-16),1.15,2,1.0)
	if i==4: foe("mutant_crawler.glb",Vector3(0,0,-80),.01,4,2.2)
	if i==5: snd(300,700,3,0)
func _input(e):
	super(e)
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode>=KEY_F1 and e.keycode<=KEY_F5: jump(e.keycode-KEY_F1+1)
		if e.keycode==KEY_F6: jump(0)
		if e.keycode==KEY_F: torch.visible=!torch.visible
		if e.keycode==KEY_R: ammo=8; snd(900,300,.2,.5)
		if e.keycode==KEY_E and find and find.position.distance_to(p.position)<3: find.queue_free(); find=null; boost=true; snd(200,900,1,0)
		if e.keycode==KEY_G:
			var r:=RigidBody3D.new(); var c:=CollisionShape3D.new(); c.shape=SphereShape3D.new(); c.shape.radius=.06; r.add_child(c); var s:=CSGSphere3D.new(); s.radius=.06; r.add_child(s); add_child(r); r.global_position=cam.global_position-cam.global_basis.z; r.linear_velocity=-cam.global_basis.z*11; nuts.append(r)
	if e is InputEventMouseButton and e.pressed and e.button_index==1 and ammo>0:
		ammo-=1; cam.rotation.x+=.03; snd(140,40,.5,.7)
		for f in foes.duplicate():
			var v:Vector3=f.position+Vector3.UP-cam.global_position
			if (-cam.global_basis.z).angle_to(v)<.9/maxf(v.length(),1): hurt(f,1); break
func hurt(f,n):
	f.set_meta("h",f.get_meta("h")-n)
	if f.get_meta("h")<=0: foes.erase(f); f.queue_free()
func _process(d):
	t+=d; var trap:=Vector3(0,0,-10); var x:=""
	cam.fov=lerpf(cam.fov,45.0 if Input.is_mouse_button_pressed(2) else 75.0,d*10)
	for n in nuts.duplicate():
		if n.position.distance_to(trap)<3: n.queue_free(); nuts.erase(n); snd(60,900,.8,.4)
	if p.position.distance_to(trap)<2.5: hp-=60*d
	for f in foes.duplicate():
		var v:Vector3=p.position-f.position; v.y=0; f.look_at(f.position-v+Vector3(.001,0,0)); if v.length()>(9.0 if m==3 else 1.5): f.position+=v.normalized()*f.get_meta("s")*d
		else: hp-=5*d
		if f.position.distance_to(trap)<2.5: hurt(f,9); snd(60,900,.8,.4)
	if find: x="Прилад: %d м  %s"%[find.position.distance_to(p.position),["↑","←","↓","→"][wrapi(roundi((-p.basis.z).signed_angle_to(find.position-p.position,Vector3.UP)/(PI/2)),0,4)]]
	if boost: rad+=2*d; hp=minf(100,hp+4*d); x="Жар-камінь лікує, але фонить"
	if rad>60: hp-=5*d
	if m==5:
		x="До удару: %d с"%maxf(0,50-t)
		if t>50: x="Ти пережив бурю. КІНЕЦЬ. F6 — спочатку"; if p.position.distance_to(Vector3(60,0,-100))>7.5: hp-=40*d
	if hp<=0: jump(m)
	lab.text="%s\n%s\nЗдоров'я %d   Радіація %d   Набої %d"%[TXT[m],x,hp,rad,ammo]
