extends Node3D
const N=1536
const STEP=8.
const BORE=[[38,104],[398,505],[839,907],[1240,1336]]
var pts=PackedVector3Array()
var lengths=PackedFloat32Array()
var length=0.0
var rng=RandomNumberGenerator.new()
var f=preload("res://oficina.gd").new()
const STRUT="292741"
const METAL="625870"
const RUST="94253a"
const LIGHT="!ffcb74"
const IVORY="!ffe1a1"
var road_mat
var wet=preload("res://asfalto.gdshader")
func sample(s):
	s=fposmod(s,length)
	var i=clampi(lengths.bsearch(s)-1,0,N-1)
	return pts[i].lerp(pts[i+1],(s-lengths[i])/(lengths[i+1]-lengths[i]))
func yaw(s):
	var d=sample(s+STEP)-sample(s-STEP)
	return atan2(-d.x,-d.z)
func right(s):
	return Vector3.RIGHT.rotated(Vector3.UP,yaw(s))
func loc(s,x,h):
	return sample(s)+right(s)*x+Vector3.UP*h
func beam(a,b,w,h,col):
	var d=b-a
	f.part(f.box_mesh,(a+b)*0.5,Vector3(w,h,d.length()+0.035),col,Basis.looking_at(d.normalized(),Vector3.RIGHT if absf(d.normalized().y)>.99 else Vector3.UP))
func tube(i):
	for r in BORE:
		if i>=r[0] and i<r[1]: return true
	return false

func tunnel(i,s,n,d):
	var c="242236"
	var edge="5e5170"
	var light="!6bedf5" if i<398 or i>=1240 else "!ff9059"
	var x=d*16.24
	beam(loc(s,x,3.72),loc(n,x,3.72),.56,7.55,c)
	beam(loc(s,d*8.1,7.68),loc(n,d*8.1,7.68),16.94,.57,"17192c")
	for h in [.74,1.34,3.78]:
		beam(loc(s,d*15.88,h),loc(n,d*15.88,h),.11,.115,light if h==1.34 else edge)
	beam(loc(s,d*8.42,7.19),loc(n,d*8.42,7.19),.56,.23,edge)
	if i%3!=0: beam(loc(s,d*8.42,7.05),loc(n,d*8.42,7.05),.42,.08,LIGHT)
	var gate=not tube(i-1) or not tube(i+1)
	var thick=1.18 if gate else .27
	if gate or i%3==0:
		var m=s if tube(i+1) else n
		var b=loc(m,d*15.66,4.35)
		var roof=loc(m,d*12.86,7.15)
		beam(loc(m,d*15.66,0),b,.32,thick,edge)
		f.rod(b,roof,thick*.58,edge,1,6)
		beam(roof,loc(m,0,7.15),thick,.36,edge)
		if gate:
			f.rod(b,roof,.31,light,1,8)
			beam(loc(m,d*15.36,0),loc(m,d*15.36,4.4),.11,.16,light)
			beam(loc(m,d*12.91,6.61),loc(m,0,6.61),.38,.16,light)
			for t in 6:
				beam(loc(m,d*(.35+t*.68),5.70),loc(m,d*(.62+t*.68),6.21),.26,.21,LIGHT)
		else:
			f.rod(b+Vector3.DOWN*.42,roof+Vector3.DOWN*.42,.055,light)
	if i%5==1:
		for k in 3:
			var tip=loc(s+k*.67,d*15.62,2.46)
			for h in [-.4,.4]: f.rod(tip,loc(s-.49+k*.67,d*15.62,2.46+h),.083,LIGHT,1,4)

func build():
	rng.seed=101
	var v=Vector3.ZERO
	var center=Vector3.ZERO
	for i in N+1:
		pts.append(v)
		if i<N: center+=v
		lengths.append(i*STEP)
		var t=TAU*i/N
		var ang=t+.18*sin(6*t-1.45)+.085*sin(10*t+1.5)+.20*sin(4*t-2)
		v+=Vector3(sin(ang),0,-cos(ang))*STEP
	for i in N: pts[i]-=center/N
	pts[N]=pts[0]
	length=N*STEP
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in N:
		var s=lengths[i]
		var next=lengths[i+1]
		for pair in [[i,-1],[i,1],[i+1,-1],[i+1,-1],[i,1],[i+1,1]]:
			var u=lengths[pair[0]]
			st.set_uv(Vector2(pair[1]*16.,u))
			st.set_normal(Vector3.UP)
			st.add_vertex(loc(u,16.*pair[1],0))
		for signx in [-1,1]:
			var outer=signx*15.97
			beam(loc(s,outer,-1.5),loc(next,outer,-1.5),0.52,3.8,METAL)
			beam(loc(s,outer,1.02),loc(next,outer,1.02),0.11,0.115,STRUT)
			beam(loc(s,outer,0.57),loc(next,outer,0.57),0.089,0.07,METAL)
			f.box(loc(s,outer,0.68),Vector3(0.135,0.93,0.135),STRUT)
			if i%2==0: f.box(loc(s,outer-0.16*signx,0.56),Vector3(0.12,0.15,0.125),IVORY)
			if tube(i):
				tunnel(i,s,next,signx)
				continue
			if i%8==0:
				var base=loc(s,outer,0.1)
				var top=loc(s,outer,5.7)
				var tip=loc(s,signx*13.68,6.35)
				f.rod(base,top,0.095,STRUT,0.6)
				f.rod(top,tip,0.076,STRUT)
				f.rod(top-Vector3.UP*0.57,tip,0.043,METAL)
				beam(tip,loc(s,signx*12.74,6.35),0.36,0.16,STRUT)
				beam(tip-Vector3.UP*0.1,loc(s,signx*12.74,6.25),0.32,0.061,LIGHT)
				if i%16==0:
					var banner=loc(s,signx*15.19,3.45)
					flag(banner,yaw(s),signx,1.06,2.09)
			if i%8==0 and i%128<40:
				var pole=loc(s,outer,5.6)
				f.box(loc(s,outer,3.5),Vector3(0.41,7.0,0.41),RUST)
				beam(pole,loc(s,signx*11,8.2),0.36,0.42,RUST)
				beam(loc(s,signx*11,8.2),loc(s,0,8.2),0.43,0.42,RUST)
				beam(loc(s,signx*10.9,7.96),loc(s,signx*5.8,7.96),0.28,0.052,LIGHT)
			if i%4==0 and (signx==1 or i%160>98):
				for j in 2:
					var x=rng.randf_range(27,71)
					var h=rng.randf_range(5.5,17.0)
					var o=loc(s+rng.randf_range(-2,2),x*signx,-5)
					if j==0:
						f.rod(o-Vector3.UP*20,o+Vector3.UP*rng.randf_range(1,5),8.4,"403953",0.56,6)
					f.rod(o,o+Vector3.UP*h,0.23,"271f32",0.09,5)
					for k in 6:
						var p=o+Vector3.UP*(h*(0.32+0.104*k))
						f.rod(p,p+Vector3.UP*h*0.265,h*(0.176-0.019*k),["142636","23354a","304157"][k%3],0,8)
						if j!=2: f.rod(p+Vector3.UP*h*0.039,p+Vector3.UP*h*0.273,h*(0.155-0.016*k),"9e99b7" if j==1 else "736c8b",0,8)
		if (i+1)%48==0:
			var sector=f.flush(self,"Setor"+str(i))
			for m in sector.get_children(): m.visibility_range_end=430
	var road=MeshInstance3D.new()
	road.mesh=st.commit()
	add_child(road)
	finish_road(road,false)
	f.box(Vector3(0,-32,0),Vector3(6400,0.22,6400),"363d6a")
	f.flush(self,"Lago")

func finish_road(surface,duel):
	var m=ShaderMaterial.new()
	m.shader=wet
	m.set_shader_parameter("duel",duel)
	surface.material_override=m
	road_mat=m

func flag(at,angle,signx,w,h):
	var p=MeshInstance3D.new()
	var q=QuadMesh.new()
	q.size=Vector2(w,h)
	var m=StandardMaterial3D.new()
	m.albedo_texture=preload("res://ren.webp") if signx<0 else preload("res://aoi.webp")
	m.uv1_offset=Vector3(0.875,0.158,0) if signx<0 else Vector3(0.869,0.095,0)
	m.uv1_scale=Vector3(0.100,0.146,1)
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material=m
	p.mesh=q
	p.position=at
	p.rotation.y=angle-signx*0.32
	add_child(p)
	var side=Vector3.RIGHT.rotated(Vector3.UP,p.rotation.y)*w*0.61
	f.rod(at+Vector3.UP*h*0.51-side,at+Vector3.UP*h*0.51+side,0.053,LIGHT)

