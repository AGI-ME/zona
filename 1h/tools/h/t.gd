extends Node3D
func _ready():
	var f=StaticBody3D.new(); var c=CollisionShape3D.new(); var b=BoxShape3D.new(); b.size=Vector3(200,1,200); c.shape=b; f.add_child(c); f.position.y=-0.55; add_child(f)
	var s=load("res://src/squad.gd").new(); add_child(s); s.build(); G.squad=s
	await get_tree().physics_frame
	var pl=CharacterBody3D.new(); pl.set_script(load("res://tools/h/pl.gd")); pl.collision_layer=2; add_child(pl); G.player=pl; pl.position=Vector3(13,0,0)
	G.moment=3; s.enter(3,true)
	Engine.time_scale=2.0
	var t0=Time.get_ticks_usec()
	for i in 200:
		for m in s.men: m.h._solve(0.016)
	print('solve us per human ',(Time.get_ticks_usec()-t0)/1000.0)
	for k in 30:
		await get_tree().create_timer(1.0).timeout
		var o=[]
		for m in s.men: o.append("%s %s m%d los%s d%.0f"%[m.st,str(m.h.global_position.snapped(Vector3.ONE*0.1)),m.mag,str(m.los).left(1),m.h.global_position.distance_to(pl.position)])
		print(k," hp=",pl.hp," hits=",pl.n," | ",o)
		if k==24: 
			for m in s.men: m.h.hit(200,m.h.chest_pos(),Vector3(1,0,0),"")
		if k==27: print("alive ",s.alive_count()); break
	get_tree().quit()
