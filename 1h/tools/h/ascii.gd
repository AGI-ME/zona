extends SceneTree
func _init():
	var W := Transform3D(Basis(Vector3(-0.219298, -0.052406, 0.974249),Vector3(0.184714, 0.978267, 0.094201),Vector3(-0.958013, 0.200615, -0.204852)),Vector3(-0.014265, 1.072971, 0.220422))
	for g in [["ak",W.affine_inverse(),1,2],["bolt",Transform3D.IDENTITY,0,1],["shotgun",Transform3D.IDENTITY,2,1]]:
		var m=load("res://assets/lite/gun_%s_raw.res"%g[0]); var pts=[]
		var bb:=AABB(); var f=true
		for s in m.get_surface_count():
			for v in m.surface_get_arrays(s)[0]:
				var q=g[1]*v; pts.append(q)
				if f: bb=AABB(q,Vector3.ZERO); f=false
				else: bb=bb.expand(q)
		print(g[0]," local aabb ",bb," end ",bb.end)
		var cols=110; var st=bb.size[g[2]]/cols; var rows=int(bb.size[g[3]]/(st*2))+1; var gr=[]
		for r in rows: gr.append(" ".repeat(cols+1))
		for q in pts:
			var c=int((q[g[2]]-bb.position[g[2]])/st); var r=int((q[g[3]]-bb.position[g[3]])/(st*2)); gr[r][c]="#"
		for r in range(rows-1,-1,-1): print("%6.3f |"%(bb.position[g[3]]+r*st*2),gr[r])
	quit()
