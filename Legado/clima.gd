extends Node3D
var streak=ColorRect.new()
var fog
var tails=[]
func setup(main):
	streak.size=Vector2(1280,720)
	streak.mouse_filter=Control.MOUSE_FILTER_IGNORE
	streak.material=ShaderMaterial.new()
	streak.material.shader=preload("res://chuva.gdshader")
	main.add_child(streak)
func spray(b):
	var p=CPUParticles3D.new()
	b.add_child(p)
	p.position=Vector3(0,.13,1.08)
	p.amount=110
	p.lifetime=.32
	p.local_coords=false
	p.direction=Vector3(0,.39,1)
	p.spread=46
	p.initial_velocity_min=3
	p.initial_velocity_max=9
	p.gravity=Vector3(0,-9,0)
	p.scale_amount_min=.026
	p.scale_amount_max=.115
	var mesh=QuadMesh.new()
	mesh.size=Vector2(.19,.77)
	var mat=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color=Color(.75,.88,1,.30)
	var mist=GradientTexture2D.new()
	mist.width=32
	mist.height=32
	mist.fill=GradientTexture2D.FILL_RADIAL
	mist.fill_from=Vector2(.5,.5)
	mist.fill_to=Vector2(1.,.5)
	mist.gradient=Gradient.new()
	mist.gradient.colors=PackedColorArray([Color.WHITE,Color(1.,1.,1.,0.)])
	mat.albedo_texture=mist
	mesh.material=mat
	p.mesh=mesh
	p.emitting=false
	tails.append(p)
func apply(t,speed,lean,rain,showing,slide):
	streak.visible=rain and showing
	streak.material.set_shader_parameter("t",t)
	streak.material.set_shader_parameter("tilt",lean)
	streak.material.set_shader_parameter("pace",clampf(speed/180.,0.,1.))
	for p in tails:
		p.emitting=showing and speed>5 and (rain or slide>.12)
		p.lifetime=maxf(.076,.41-speed*.00142)
		p.initial_velocity_max=11.+slide*18.
		p.scale_amount_max=.083+slide*.065
