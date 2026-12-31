extends SceneTree
# Полегшені люди: злиття поверхонь за матеріалом, спрощення meshopt, скелет у метрах із позою прив'язки
var budget := {"boots":1100,"helmet":1500,"face":1300,"eyes":160,"lambert1.003":220,"mask":700,"night_vis_goggles":700,"pouch":420}
var gunb := {"lambert1.003":1400,"material":900,"material_11":800,"material_12":2200,"material_13":600}
func _xf(n,top):
	var x=Transform3D.IDENTITY
	while n!=null and n!=top:
		if n is Node3D: x=n.transform*x
		n=n.get_parent()
	return x
func simp(arr:Array, prim_tris:int)->Array:
	var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
	if idx.size()/3 > prim_tris*1.3:
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
		im.generate_lods(60.0, 25.0, [])
		var best := idx
		for l in im.get_surface_lod_count(0):
			var li = im.get_surface_lod_indices(0,l)
			if li.size()/3 < prim_tris*0.55: break
			best = li
			if li.size()/3 <= prim_tris*1.25: break
		idx = best
	# лише вжиті вершини
	var remap := {}; var order := PackedInt32Array(); var out := PackedInt32Array()
	for i in idx:
		if not remap.has(i): remap[i]=order.size(); order.append(i)
		out.append(remap[i])
	var r := []; r.resize(Mesh.ARRAY_MAX)
	var v:PackedVector3Array=arr[0]; var n:PackedVector3Array=arr[1]
	var uv = arr[Mesh.ARRAY_TEX_UV]
	var V:=PackedVector3Array(); var N:=PackedVector3Array(); var U:=PackedVector2Array()
	var bw = 0 if arr[Mesh.ARRAY_BONES]==null else arr[Mesh.ARRAY_BONES].size()/v.size()
	var B:=PackedInt32Array(); var W:=PackedFloat32Array()
	for i in order:
		V.append(v[i]); N.append(n[i]); U.append(uv[i] if uv!=null else Vector2.ZERO)
		if bw:
			for k in 4: B.append(arr[Mesh.ARRAY_BONES][i*bw+k]); W.append(arr[Mesh.ARRAY_WEIGHTS][i*bw+k])
	return [V,N,U,B,W,out]
func commit(acc:Dictionary, skinned:bool)->ArrayMesh:
	var mesh := ArrayMesh.new()
	for k in acc:
		var a=acc[k]; var arr=[]; arr.resize(Mesh.ARRAY_MAX)
		arr[0]=a[0]; arr[1]=a[1]; arr[Mesh.ARRAY_TEX_UV]=a[2]; arr[Mesh.ARRAY_INDEX]=a[5]
		if skinned: arr[Mesh.ARRAY_BONES]=a[3]; arr[Mesh.ARRAY_WEIGHTS]=a[4]
		var st:=SurfaceTool.new(); st.create_from_arrays(arr); st.generate_tangents()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count()-1, a[6]); mesh.surface_set_name(mesh.get_surface_count()-1, k)
	return mesh
func add(acc:Dictionary,k:String,a:Array,m):
	if not acc.has(k): acc[k]=[PackedVector3Array(),PackedVector3Array(),PackedVector2Array(),PackedInt32Array(),PackedFloat32Array(),PackedInt32Array(),m]
	var d=acc[k]; var base=d[0].size()
	for i in 5: d[i].append_array(a[i])
	var ix:PackedInt32Array=a[5]
	for i in ix.size(): ix[i]+=base
	d[5].append_array(ix)
func short(s:String)->String:
	s=s.replace("mixamorig_","").replace("mott_var01_","")
	var p=s.rfind("_")
	return s.substr(0,p) if p>0 and s.substr(p+1).is_valid_int() else s
func _init():
	for n in ["soldier_plain","soldier_heavy"]:
		var s = load("res://assets/people_creatures_props/%s.glb"%n).instantiate()
		var sk:Skeleton3D = s.find_children("*","Skeleton3D",true,false)[0]
		var A := Transform3D.IDENTITY.scaled(Vector3.ONE*(1.78/187.0 if n=="soldier_plain" else 0.985))
		if n=="soldier_heavy": A.origin=Vector3(-0.031,0,-0.02)
		var bg := {}
		var acc := {}; var gacc := {}
		var ns := Skeleton3D.new(); ns.name="Skeleton3D"
		for m:MeshInstance3D in s.find_children("*","MeshInstance3D",true,false):
			if m.skin:
				for b in m.skin.get_bind_count():
					var bn=m.skin.get_bind_name(b); var bi=sk.find_bone(bn) if bn!="" else m.skin.get_bind_bone(b)
					if not bg.has(bi): bg[bi]=m.skin.get_bind_pose(b).affine_inverse()
		for i in sk.get_bone_count():
			ns.add_bone(short(sk.get_bone_name(i)) if i>0 else "root"); 
		var glob := {}
		for i in sk.get_bone_count():
			var p=sk.get_bone_parent(i)
			if p>=0: ns.set_bone_parent(i,p)
			var g:Transform3D
			if bg.has(i): g=A*bg[i]; g=Transform3D(g.basis.orthonormalized(),g.origin)
			elif p<=0: g=Transform3D.IDENTITY
			else:
				var pg=(A*bg[p]) if bg.has(p) else glob[p]
				g=pg*sk.get_bone_rest(i); g=Transform3D(g.basis.orthonormalized(),g.origin)
				if not bg.has(p): print("no bind chain ",sk.get_bone_name(i))
			glob[i]=g
			var loc=g if p<0 else glob[p].affine_inverse()*g
			ns.set_bone_rest(i,loc); 
		ns.reset_bone_poses()
		var tot:=0
		for m:MeshInstance3D in s.find_children("*","MeshInstance3D",true,false):
			for si in m.mesh.get_surface_count():
				var arr=m.mesh.surface_get_arrays(si); var mt=m.mesh.surface_get_material(si); var k:String=mt.resource_name
				if m.skin==null:
					if k=="patch": continue
					var a=simp(arr,gunb.get(k,1000)); var x=_xf(m,s)
					for i in a[0].size(): a[0][i]=x*a[0][i]; a[1][i]=(x.basis*a[1][i]).normalized()
					add(gacc,k,a,mt)
				else:
					var a=simp(arr,budget.get(k,99999))
					for i in a[0].size(): a[0][i]=A*a[0][i]
					var rm:=[]
					for b in m.skin.get_bind_count():
						var bn=m.skin.get_bind_name(b); rm.append(sk.find_bone(bn) if bn!="" else m.skin.get_bind_bone(b))
					for i in a[3].size(): a[3][i]=rm[a[3][i]]
					add(acc,k,a,mt)
		for k in acc: tot+=acc[k][5].size()/3; print(k," ",acc[k][5].size()/3, " ", acc[k][6].albedo_texture.get_size() if acc[k][6].albedo_texture else "no tex", " tr=",acc[k][6].transparency)
		for k in gacc: tot+=gacc[k][5].size()/3; print("gun ",k," ",gacc[k][5].size()/3)
		var mi:=MeshInstance3D.new(); mi.name="Body"; mi.mesh=commit(acc,true); ns.add_child(mi); mi.owner=ns
		mi.skin=ns.create_skin_from_rest_transforms(); mi.skeleton=NodePath("..")
		var ps:=PackedScene.new(); ps.pack(ns); ResourceSaver.save(ps,"res://assets/lite/%s_lite.scn"%n, ResourceSaver.FLAG_COMPRESS)
		print(n," tris ",tot)
		for b in ["Hips","Spine","Spine2","Neck","Head","LeftArm","LeftForeArm","LeftHand","LeftHandMiddle1","LeftHandIndex1","LeftHandPinky1","LeftUpLeg","LeftLeg","LeftFoot","LeftToeBase"]:
			var i=ns.find_bone(b); print(b," ",i," ",glob[i].origin.snapped(Vector3.ONE*0.001) if i>=0 else "NONE")
		if gacc.size():
			gun("ak",gacc,sk,s)
	# рушниці
	for g in [["bolt","res://assets/models/bolt_action_rifle_7_62/bolt_action_rifle_7_62.gltf",5000,1.0],["shotgun","res://assets/people_creatures_props/shotgun_mr133.glb",4500,0.004]]:
		var s=load(g[1]).instantiate(); var gacc:={}
		var ms=s.find_children("*","MeshInstance3D",true,false); var tt:=0
		for m in ms: tt+=m.mesh.surface_get_array_index_len(0)/3
		for m in ms:
			if "bullet" in m.name or m.name=="Object001__0": continue
			for si in m.mesh.get_surface_count():
				var arr=m.mesh.surface_get_arrays(si); var mt=m.mesh.surface_get_material(si)
				var a=simp(arr,maxi(60,int(arr[Mesh.ARRAY_INDEX].size()/3.0*g[2]/tt))); var x=_xf(m,s)
				for i in a[0].size(): a[0][i]=x*a[0][i]*g[3]; a[1][i]=(x.basis*a[1][i]).normalized()
				add(gacc,mt.resource_name+str(mt.get_instance_id()),a,mt)
		gun(g[0],gacc,null,s)
	quit()
func gun(nm:String,gacc:Dictionary,sk,s):
	# вісь ствола: найдовша (степенева ітерація)
	var c:=Vector3.ZERO; var cnt:=0
	for k in gacc:
		for v in gacc[k][0]: c+=v; cnt+=1
	c/=cnt
	var d:=Vector3(0.3,0.5,0.7)
	for it in 30:
		var q:=Vector3.ZERO
		for k in gacc:
			for v in gacc[k][0]: q+=(v-c)*(v-c).dot(d)
		d=q.normalized()
	var mn:=INF; var mx:=-INF
	for k in gacc:
		for v in gacc[k][0]: mn=minf(mn,(v-c).dot(d)); mx=maxf(mx,(v-c).dot(d))
	print("gun ",nm," c=",c," dir=",d," range ",mn," ",mx)
	# канонічно: +Z ствол, +Y верх, початок — руків'я
	var X:=Transform3D.IDENTITY
	if nm=="ak":
		var wt=_xf(s.find_children("Object_142","MeshInstance3D",true,false)[0],s).orthonormalized()
		X=Transform3D(Basis(Vector3(1,0,0),Vector3(0,0,1),Vector3(0,-1,0)),Vector3(0,0.04,0.2))*wt.affine_inverse()
	elif nm=="bolt": X=Transform3D(Basis(Vector3(0,0,1),Vector3(0,1,0),Vector3(-1,0,0)),Vector3(0,0.02,0.30))
	else: X=Transform3D(Basis.IDENTITY,Vector3(-0.151,0.10,0.56))
	for k in gacc:
		for i in gacc[k][0].size(): gacc[k][0][i]=X*gacc[k][0][i]; gacc[k][1][i]=(X.basis*gacc[k][1][i]).normalized()
	var mi=commit(gacc,false)
	ResourceSaver.save(mi,"res://assets/lite/gun_%s.res"%nm, ResourceSaver.FLAG_COMPRESS)
	print("aabb ",mi.get_aabb()," surf ",mi.get_surface_count())
	if sk:
		var w=s.find_children("Object_142","MeshInstance3D",true,false)[0]
		var x=_xf(w,s); print("weapon xf ",x.orthonormalized(), " local aabb ",w.get_aabb()); var p=w
		while p!=s: print("  ",p.name," ",p.get_class()); p=p.get_parent()
		for b in ["RightHand","LeftHand","Spine2"]:
			for i in sk.get_bone_count():
				if short(sk.get_bone_name(i))==b: print(b," pose ",(_xf(sk,s)*sk.get_bone_global_pose(i)).origin)
