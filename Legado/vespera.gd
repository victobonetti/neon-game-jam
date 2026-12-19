extends "res://oficina.gd"
const FE="562837"
const BRICK="763c37"
const EDGE="301f29"
const PAINT="983e27"
const OX="456062"
const COPPER="b46534"
const LIGHT="!ffd178"
const CANDLE="!ff873b"
const SKY="293851"
var rng=RandomNumberGenerator.new()
var lamp=SphereMesh.new()
var stone=PlaneMesh.new()
var signpost=QuadMesh.new()

func halo(p,r):
	part(lamp,p,Vector3.ONE*r,LIGHT)
	rod(p+Vector3.UP*r*.51,p+Vector3.UP*r*.67,r*.37,EDGE,1.3)

func build(section):
	rng.seed=174
	lamp.radial_segments=10
	lamp.rings=5
	stone.size=Vector2(34.,229.)
	var street=MeshInstance3D.new()
	street.mesh=stone
	section.add_child(street)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://asfalto.gdshader")
	mat.set_shader_parameter("duel",true)
	street.material_override=mat
	for d in [-1,1]:
		stands(section,d)
		city(d)
	span(-28.)
	flush(section,"Campanario")
	return mat

func stands(root,d):
	box(Vector3(d*17.28,.64,0),Vector3(.72,1.28,229),"5c4e57")
	box(Vector3(d*17.2,1.285,0),Vector3(.71,.147,229),EDGE)
	box(Vector3(d*20.4,6.84,0),Vector3(.88,7.34,229),BRICK)
	box(Vector3(d*19.64,10.59,0),Vector3(2.8,.44,229),FE)
	for h in [1.62,2.27,9.95,11.02,11.91]:
		box(Vector3(d*(17.46 if h<4 else 18.48),h,0),Vector3(.095,.075,229),COPPER)
	var art=StandardMaterial3D.new()
	art.albedo_texture=preload("res://arena.webp")
	art.uv1_offset=Vector3(.744,.419,0)
	art.uv1_scale=Vector3(.237,.169,1)
	art.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var q=QuadMesh.new()
	q.size=Vector2(11.49,3.54)
	q.material=art
	var step=229./20
	for i in 20:
		var z=-114.5+step*(i+.5)
		var people=MeshInstance3D.new()
		people.mesh=q
		people.rotation.y=-d*PI/2
		people.position=Vector3(d*19.82,2.91,z)
		root.add_child(people)
		for j in 7:
			var x=z-5.7+step*j/7
			box(Vector3(d*17.45,1.8,x),Vector3(.063,1.02,.066),EDGE)
			box(Vector3(d*18.47,11.35,x),Vector3(.104,1.46,.104),EDGE)
		for k in [-1,1]:
			var p=Vector3(19.12*d,3.2,z+k*5.32)
			box(p,Vector3(.91,6.4,.72),BRICK)
			box(p+Vector3.UP*2.22,Vector3(1.4,.34,.92),COPPER)
			var prev=Vector3(d*18.86,4.7,z+k*5.08)
			for j in range(1,8):
				var ang=PI*.5*j/7
				var to=Vector3(d*18.86,4.7+4.32*sin(ang),z+k*5.08*cos(ang))
				rod(prev,to,.39,FE,1,6)
				rod(prev+Vector3(-.39*d,0,0),to+Vector3(-.39*d,0,0),.063,COPPER,1,5)
				prev=to
			var at=Vector3(d*18.2,11.09,z+k*.58)
			rod(at,at+Vector3.UP, .092,EDGE)
			halo(at+Vector3.UP*.93,.81)
			halo(Vector3(d*19.47,5.09,z+k*1.22),.49)
			box(Vector3(d*16.86,.595,z+k*2.84),Vector3(.22,.35,.42),EDGE)
			box(Vector3(d*16.73,.595,z+k*2.84),Vector3(.09,.21,.24),"!5cfff7")
		for j in 5:
			box(Vector3(d*19.842,5.87,z-1.98+j*.99),Vector3(.09,2.3,.723),CANDLE)
		for j in range(0,3):
			rod(Vector3(d*18.23,10.94,z-5.62+j*3.78),Vector3(d*18.23,11.91,z-1.84+j*3.78),.069,EDGE,1,4)
		flag(root,d,z-3.39,i%2==0)
		flag(root,d,z+2.37,i%2!=0)
	flush(root,"Arquibancada")

func flag(root,d,z,orange):
	var pole=Vector3(17.87*d,10.49,z)
	var dir=Vector3(.236*d,0,1).normalized()
	rod(pole-dir*2.18,pole+dir*2.18,.065,COPPER)
	var mesh=MeshInstance3D.new()
	mesh.mesh=signpost
	mesh.position=pole-Vector3.UP*3.26
	mesh.scale=Vector3(3.89,6.41,1)
	mesh.rotation.y=-d*1.81
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://pendao.gdshader")
	mat.set_shader_parameter("rust",orange)
	mesh.material_override=mat
	root.add_child(mesh)

func city(d):
	for i in 19:
		var z=-110.+12*i
		var x=d*rng.randf_range(29.,56.)
		var h=rng.randf_range(14.,49.)
		var col=[SKY,"3d4255","344257","464356"][i%4]
		box(Vector3(x,h*.5,z),Vector3(12,h,13),col)
		box(Vector3(x,h+1,z),Vector3(6,2,7),EDGE)
		for j in range(12,int(h),3):
			box(Vector3(x-6.11*d,j,z),Vector3(.26,.32,13),SKY)
			for k in 5:
				var w=[LIGHT,"!a5c3d5",EDGE,EDGE,"!ca8d5f"][rng.randi()%5]
				box(Vector3(x-6.05*d,j-1.3,z-5+k*2.44),Vector3(.15,.69,1.51),w)
				box(Vector3(x-4.7+k*2.3,j-1.33,z+6.57),Vector3(1.46,.68,.16),w)
		for k in 3:
			var top=Vector3(x-2.62+k*2,h+3+k*1.8,z+1)
			rod(Vector3(top.x,h,top.z),top,.116,EDGE,.62,6)
			box(top,Vector3(.2,.22,.19),RED)
		var chimney=Vector3(d*23,11.4,z)
		rod(chimney,chimney+Vector3.UP*3.36,1.67,FE,.84,12)
		rod(chimney+Vector3.UP*3.1,chimney+Vector3.UP*3.26,1.56,CANDLE,1,12)

func span(z):
	for d in [-1,1]:
		for k in [-1,1]:
			var p=Vector3(18.6*d,0,z+2.4*k)
			var q=Vector3(12.21*d,32,z+2.4*k)
			rod(p,q,1.08,PAINT,.43,6)
			rod(p+Vector3(3.9*d,0,0),q+Vector3(2.59*d,0,0),1.,FE,.47,6)
			var last=Vector3(d*17.,9.39,z+2.4*k)
			for j in range(1,17):
				var t=PI*.5*j/16
				var next=Vector3(17*d*cos(t),9.39+15.69*sin(t),z+2.4*k)
				rod(last,next,.667,PAINT,1,8)
				rod(last-Vector3.UP*.61,next-Vector3.UP*.61,.153,COPPER)
				last=next
			for j in 9:
				var left=p.lerp(q,j/9.)
				var right=p.lerp(q,(j+1)/9.)
				var side=Vector3(d*(3.9-j*.15),0,0)
				rod(left,right+side,.213,PAINT,1,5)
				rod(left+side,right,.213,PAINT,1,5)
				rod(left,left+side,.243,FE,1,5)
				if j%2==0: halo(left+Vector3(0,0,.8*k),.61)
			for l in 3:
				var o=Vector3(d*(7.8+l*2.48),24.61-l*1.28,z+2.4*k)
				var r=1.03+.21*l
				for j in 12:
					var t=TAU*j/12
					rod(o+Vector3(cos(t),sin(t),0)*r,o+Vector3(cos(t+.524),sin(t+.524),0)*r,.12,PAINT,1,5)
		rod(Vector3(d*12.51,26,z),Vector3(d*12.51,36,z),.91,EDGE,.05,6)
		halo(Vector3(d*12.51,35.55,z),.6)
	box(Vector3(0,26,z),Vector3(31.8,1.7,6.06),FE)
	box(Vector3(0,27.07,z),Vector3(32,.44,6.43),PAINT)
	for k in [-1,1]:
		for j in 31: box(Vector3(j-15,28.24,z+k*2.95),Vector3(.097,2.32,.092),EDGE)
		box(Vector3(0,29.39,z+2.95*k),Vector3(31,.11,.1),COPPER)
	var o=Vector3(0,0,z)
	var rows=[[11.26,5.66],[11.68,5.84],[12.28,5.18],[13.09,4.78],[15.18,4.25],[19.58,3.69],[20.29,3.52],[21.11,2.75],[21.68,1.32],[25.6,.91]]
	for j in rows.size()-1:
		var u=rows[j]
		var v=rows[j+1]
		rod(o+Vector3.UP*u[0],o+Vector3.UP*v[0],u[1],COPPER if j in [0,2,5,7] else OX,v[1]/u[1],48)
	for h in [13.21,13.62,18.94,19.3,20.62]:
		var r=4.81 if h<14 else 3.85
		rod(o+Vector3.UP*h,o+Vector3.UP*(h+.105),r,COPPER,1,48)
	for i in 24:
		var t=TAU*i/24
		var dir=Vector3(sin(t),0,cos(t))
		var a=o+dir*4.53+Vector3.UP*14.17
		var b=o+dir*3.96+Vector3.UP*18.41
		for k in [-1,1]:
			var c=o+dir.rotated(Vector3.UP,.078*k)*4.19+Vector3.UP*17.13
			rod(a,c,.063,COPPER,1,5)
			rod(c,b,.063,COPPER,1,5)
		halo(o+dir*5.68+Vector3.UP*11.67,.227)
	rod(o+Vector3.UP*11.19,o+Vector3.UP*11.33,5.67,LIGHT,1,48)
	rod(o+Vector3.UP*11.1,o+Vector3.UP*11.19,5.11,"693626",1,48)
	rod(o+Vector3.UP*9.36,o+Vector3.UP*11.32,.31,EDGE,1,12)
	part(lamp,o+Vector3.UP*9.34,Vector3.ONE*1.45,COPPER)
