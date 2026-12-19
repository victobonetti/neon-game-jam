extends Node3D
var pieces=[]
var ejected=null
var motor=AudioStreamPlayer.new()
var effects=AudioStreamPlayer.new()
var sounds={}
func _ready():
	var floor_body=StaticBody3D.new()
	var floor_shape=CollisionShape3D.new()
	floor_shape.shape=BoxShape3D.new()
	floor_shape.shape.size=Vector3(6400,0.5,6400)
	floor_shape.position.y=-0.25
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	add_child(motor)
	add_child(effects)
	for s in ["motor","hit","hack","block"]:
		sounds[s]=load("res://som/"+s+".wav")
	motor.stream=sounds.motor
	motor.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	motor.stream.loop_end=motor.stream.get_length()*motor.stream.mix_rate
	motor.volume_db=-45
	motor.play()
func engine_tick(speed,active,slow,muted):
	motor.pitch_scale=(0.69+speed*0.042)*(0.56 if slow else 1.0)
	motor.volume_db=-80 if muted else (-16 if active else -35)
	effects.volume_db=-80 if muted else -6
func play(s,pitch):
	effects.stream=sounds[s]
	effects.pitch_scale=pitch
	effects.play()
func debris(at,size,velocity):
	var body=RigidBody3D.new()
	var col=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=size
	body.add_child(col)
	body.collision_layer=2
	body.collision_mask=1
	add_child(body)
	body.global_position=at
	body.linear_velocity=velocity
	body.angular_velocity=Vector3(4,-3,6)
	pieces.append(body)
	return body
func sparks(at,enemy):
	for i in 16:
		var size=Vector3(0.035,0.038,randf_range(0.11,0.34))
		var shard=debris(at,size,Vector3(randf_range(-6,6),randf_range(0.5,7),randf_range(-6,6)))
		var visual=MeshInstance3D.new()
		visual.mesh=BoxMesh.new()
		visual.mesh.size=size
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=Color("fff3a6") if i%3==0 else Color("6cfaff" if enemy else "ff6639")
		visual.material_override=mat
		visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.add_child(visual)
var wrecks={}
var riders={}
var joints=[]
func rigid(b,origin,size,mass_kg,velocity,spin):
	var body=debris(b.to_global(origin),size,velocity)
	body.basis=b.global_basis.orthonormalized()
	# As partes de cada conjunto ignoram as próprias sobreposições.
	body.collision_layer=4 if b.name=="Piloto" else 8
	body.collision_mask=9 if b.name=="Piloto" else 5
	body.mass=mass_kg
	body.angular_velocity=spin
	body.linear_damp=.65
	body.angular_damp=.76
	body.continuous_cd=true
	body.physics_material_override=PhysicsMaterial.new()
	body.physics_material_override.friction=.64
	body.physics_material_override.bounce=.23
	return body

func copy_piece(body,source):
	var model=source.duplicate()
	body.add_child(model)
	model.global_transform=source.global_transform
	model.visible=true
	return model

func connect_parts(parent,child,pos,angle):
	var joint=ConeTwistJoint3D.new()
	joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN,angle)
	joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN,.52)
	add_child(joint)
	joint.global_position=pos
	joint.global_basis=parent.global_basis
	joint.node_a=joint.get_path_to(parent)
	joint.node_b=joint.get_path_to(child)
	joints.append(joint)

func eject(b,dir,v,scrape=false):
	if wrecks.has(b): return
	# A velocidade na queda é comprimida para manter o acidente enquadrado.
	var side=dir.cross(Vector3.UP)
	var signx=-1. if b.rotation.z>0 else 1.
	var vel=dir*(8.+minf(11.,v*.07))
	var spin=side*(-5.4 if not scrape else -2.)+dir*signx*(6.8 if scrape else 2.4)
	var launch=vel+Vector3.UP*(2. if scrape else 4.3)+side*signx*2.3
	var torso=rigid(b,Vector3(0,1.46,-.04),Vector3(.57,.74,.53),26.,launch,spin)
	ejected=torso
	riders[b]=torso
	var suit=b.get_node("Corpo")
	for item in suit.get_children():
		if item.name.begins_with("Casaco") or item.name in ["Piloto","Lenco"] or item is MeshInstance3D:
			copy_piece(torso,item)
	var head=rigid(b,Vector3(0,2.03,-.41),Vector3(.4,.44,.44),5.,launch,spin)
	copy_piece(head,b.get_node("Elmo"))
	connect_parts(torso,head,b.to_global(Vector3(0,1.83,-.26)),.59)
	for d in [-1,1]:
		var tag="E" if d<0 else "D"
		var knee=suit.to_global(Vector3(.509*d,.862,-.308))
		var elbow=suit.to_global(Vector3(.563*d,1.373,-.343))
		var leg=rigid(b,Vector3(.31*d,1.,-.065),Vector3(.21,.25,.52),8.,launch,spin)
		var shin=rigid(b,Vector3(.41*d,.64,-.06),Vector3(.17,.32,.46),5.,launch,spin+side*d)
		var arm=rigid(b,Vector3(.37*d,1.52,-.26),Vector3(.22,.36,.22),4.,launch,spin)
		var forearm=rigid(b,Vector3(.43*d,1.32,-.59),Vector3(.19,.21,.48),3.,launch,spin+dir*d)
		copy_piece(leg,suit.get_node("Coxa"+tag))
		copy_piece(shin,suit.get_node("Bota"+tag))
		copy_piece(arm,suit.get_node("Braco"+tag))
		copy_piece(forearm,suit.get_node("Luva"+tag))
		connect_parts(torso,leg,suit.to_global(Vector3(.254*d,1.124,.19)),1.38)
		connect_parts(leg,shin,knee,1.14)
		connect_parts(torso,arm,suit.to_global(Vector3(.345*d,1.67,-.174)),1.65)
		connect_parts(arm,forearm,elbow,1.25)
	var impulse=vel*.86+Vector3.UP*(1.7 if scrape else 4.)-side*signx*1.1
	var chassis=rigid(b,Vector3(0,.77,0),Vector3(.65,.81,2.48),121.,impulse,spin*1.1)
	copy_piece(chassis,b.get_node("Moto"))
	wrecks[b]=chassis
	for n in ["Frente","Tras"]:
		var tire=b.get_node(n)
		var wheel=rigid(b,tire.position,Vector3.ONE,14.,impulse,side*-17.)
		var shape=wheel.get_child(0)
		shape.shape=CylinderShape3D.new()
		shape.shape.height=.24
		shape.shape.radius=.476
		shape.rotation.z=PI*.5
		copy_piece(wheel,tire)
		var joint=HingeJoint3D.new()
		add_child(joint)
		joint.global_position=wheel.global_position
		joint.global_basis=b.global_basis*Basis(Vector3.UP,PI*.5)
		joint.node_a=joint.get_path_to(chassis)
		joint.node_b=joint.get_path_to(wheel)
		joints.append(joint)
	b.hide()

func freeze_all(flag):
	for body in pieces: body.freeze=flag

func clear():
	ejected=null
	for bike in wrecks: bike.show()
	wrecks.clear()
	riders.clear()
	for joint in joints: joint.queue_free()
	joints.clear()
	for b in pieces: b.queue_free()
	pieces.clear()
