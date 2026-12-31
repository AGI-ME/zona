extends CharacterBody3D
var hp:=1000.0
var n:=0
var cam: Camera3D
func _ready():
	cam=Camera3D.new(); cam.position.y=1.65; add_child(cam); cam.rotation.y=-PI/2
	var c=CollisionShape3D.new(); var b=CapsuleShape3D.new(); b.radius=0.3; b.height=1.75; c.shape=b; c.position.y=0.87; add_child(c)
func hurt(d,_f,_k): hp-=d; n+=1
