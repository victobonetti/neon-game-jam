extends Node3D
enum {HOME, READY, LIVE, PASS, LOOT, LOST, WON, PAUSE, HELP, FREE, OPEN, FLIP}
const OPPONENTS=["VESPA","SENTINELA","CORVO","REGENTE"]
const MODS=[
	["Sobrecarga","+22 de dano por golpe."],
	["Célula extra","+40 de energia máxima."],
	["Reflexo","Parry dura 0,15 s a mais."],
	["Fôlego","+35 de vida e cura total."],
	["Precisão","Área de crítico 65% maior."],
	["Pulso","Pressão a partir de 230 km/h."]]
var player:Node3D
var rival:Node3D
var camera=Camera3D.new()
var hud=preload("res://painel.gd").new()
var fx=preload("res://impacto.gd").new()
var sun=DirectionalLight3D.new()
var rng=RandomNumberGenerator.new()
var mode=HOME
var previous=READY
var back_to=HOME
var stage=0
var order=[]
var choices=[]
var upgrades=[]
var lap=1
var wins=0
var score=0
var best=0
var trans=preload("res://transito.gd").new()
var gear=1
const LIMIT=preload("res://cambio.gd").LIM
var gearbox=preload("res://cambio.gd").new()
var brake=preload("res://freios.gd").new()
var fight=preload("res://desafio.gd").new()
var climate=preload("res://clima.gd").new()
var asphalt
var flip_dir
var demo_rear=false
var demo_back=false
var demo_fear=false
var helmet_on=false
var temp_yaw=0.
var odometer=0.
var demo_shift=false
var demo_turn=0.
var orbit=-1.48
var showroom=false
var show_blue=false
var bike_hp=100
var enemy_hp=100
var pressure=0.
var panic_time=0.
var ps=100
var es=100
var max_ps=100
var max_es=100
var energy=100.0
var cap=100
var time=0.0
var real_time=0.0
var speed=0.0
var enemy_speed=0.0
var distance=0.0
var side=0.0
var lean=0.0
var steering=0.0
var suspension=0.0

var cam_x=0.0
var look=Vector2.ZERO
var aim=Vector2(0.425,0.075)
var cockpit=false
var enemy_goal=0.0
var enemy_lock=0.0
var enemy_atk=true
var enemy_strong=false
var fear=false
var slow=false
var swing=false
var guard=0.0
var guard_cooldown=0.0
var dash=0.0
var dash_dir=0
var dash_used=false
var boosted=false
var slow_lock=false
var result=""
var reply=""
var toast=""
var toast_t=0.0
var fallen=null
var shake=0.0
var auto_demo=false
var auto_swing=false
var muted=false
var free_mode=false
var track=preload("res://pista.gd").new()
var city=Node3D.new()
var studio=Node3D.new()
var cockpit_art=preload("res://cabine.gd").new()
var smear=ColorRect.new()
var game_sky
var alpine=Sky.new()
var progress=0.0
var lateral=0.0
var yaw_offset=0.0
var heading=0.0
var handle=0.0
var acceleration=0.0
var spin=0.0
var effect_on=true
var camera_fov=0.0
var circuit_lap=1
var rode=0.0
var visual_lean=0.0
var demo_steer=0.0
var demo_gas=true
var demo_brake=false


func _ready():
	rng.randomize()
	var config=ConfigFile.new()
	if config.load("user://records.cfg")==OK:
		best=config.get_value("game","best",0)
	var env=Environment.new()
	env.background_mode=Environment.BG_SKY
	var sky=Sky.new()
	var grad=ProceduralSkyMaterial.new()
	grad.sky_top_color=Color("142745")
	grad.sky_horizon_color=Color("6995bd")
	grad.sky_curve=0.42
	grad.ground_horizon_color=Color("ff9b67")
	grad.ground_bottom_color=Color("432947")
	sky.sky_material=grad
	env.sky=sky
	game_sky=sky
	var alpine_mat=ShaderMaterial.new()
	alpine_mat.shader=preload("res://cume.gdshader")
	alpine_mat.set_shader_parameter("ridge",preload("res://serra.webp"))
	alpine.sky_material=alpine_mat
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("ccc5ef")
	env.ambient_light_energy=0.68
	env.fog_enabled=true
	env.fog_density=0.0031
	env.fog_light_color=Color("b05a88")
	env.fog_sky_affect=0.0
	camera.environment=env
	camera.near=0.04
	camera.far=490
	add_child(camera)
	sun.rotation_degrees=Vector3(-38,-155,0)
	sun.light_color=Color("ffe9bb")
	sun.light_energy=1.43
	sun.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=30
	add_child(sun)
	var factory=preload("res://oficina.gd").new()
	add_child(studio)
	studio.hide()
	var g=preload("res://oficina.gd").new()
	g.rod(Vector3(0,-.25,0),Vector3(0,-.003,0),2.23,"353041",1,96)
	g.rod(Vector3(0,-.19,0),Vector3(0,-.161,0),2.242,"!ff7533",1,96)
	g.box(Vector3(0,-.32,0),Vector3(26,.14,26),"151522")
	for i in 64:
		var ang=i*TAU/64
		var v=Vector3(sin(ang),0,cos(ang))
		g.part(g.box_mesh,v*6.8+Vector3.UP*2.47,Vector3(.691,6,.28),"191929",Basis(Vector3.UP,ang))
		g.part(g.box_mesh,v*6.63+Vector3.UP*1.08,Vector3(.68,.025,.04),"655169",Basis(Vector3.UP,ang))
		if i%8==0:
			g.rod(v*6.55+Vector3.UP*.12,v*6.55+Vector3.UP*4.77,.048,"!ffbf74",1,6)
		g.part(g.box_mesh,v*2.077,Vector3(.022,.012,.178 if i%4==0 else .075),"a1979e",Basis(Vector3.UP,ang))
	g.flush(studio,"Oficina")
	add_child(city)
	var section=Node3D.new()
	city.add_child(section)
	asphalt=preload("res://vespera.gd").new().build(section)
	section.scale=Vector3(12./17.,.83,1.)
	section.position.z=114.5
	for k in range(-5,5):
		if k==0: continue
		var piece=section.duplicate()
		piece.position.z+=k*229
		city.add_child(piece)
	add_child(track)
	track.visible=false
	var mountains=MeshInstance3D.new()
	mountains.mesh=preload("res://serras.res")
	mountains.position.x=-mountains.mesh.get_aabb().end.x-44.
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("402454")
	mountains.material_override=mat
	mountains.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.add_child(mountains)
	player=factory.bike(self,false)
	rival=factory.bike(self,true)
	var designer=preload("res://detalhe.gd").new()
	designer.upgrade(player,false)
	designer.upgrade(rival,true)
	add_child(fx)
	add_child(trans)
	trans.setup(self)
	trans.load_config()
	smear.size=Vector2(1280,720)
	smear.mouse_filter=Control.MOUSE_FILTER_IGNORE
	smear.material=ShaderMaterial.new()
	smear.material.shader=preload("res://velocidade.gdshader")
	add_child(smear)
	add_child(climate)
	climate.setup(self)
	climate.spray(player)
	climate.spray(rival)
	add_child(fight)
	fight.setup(self)
	add_child(cockpit_art)
	add_child(hud)
	new_run()
	switch(HOME)
	refresh(0.0)
	print("JUSTA // ",ProjectSettings.get_setting("physics/3d/physics_engine")," // terreno ",mountains.mesh.surface_get_array_len(0))

func switch(state):
	mode=state
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if mode in [LIVE,FREE] and not auto_demo else Input.MOUSE_MODE_VISIBLE
	fx.freeze_all(mode in [PAUSE,HELP])
	hud.queue_redraw()

func style(free):
	fight.stop()
	free_mode=free
	showroom=false
	studio.hide()
	show_blue=false
	player.show()
	trans.show()
	city.visible=not free
	track.visible=free
	rival.visible=not free
	if free and track.length==0: track.build()
	camera.environment.sky=alpine if free else game_sky
	camera.environment.fog_density=0.0026 if free else 0.0049
	sun.rotation_degrees=Vector3(-31,-144,0) if free else Vector3(-41,-121,0)
	sun.light_energy=1.19 if free else 1.05
	if free:
		camera.environment.fog_light_color=Color("927895")
		camera.environment.ambient_light_color=Color("ddd6fe")
	else:
		camera.environment.ambient_light_color=Color("bbc8eb")

func ride():
	gearbox.reset(true)
	style(true)
	cockpit=true
	progress=0
	circuit_lap=1
	rode=0
	lateral=0
	yaw_offset=0
	reset_pass()
	switch(FREE)
	odometer=0.
	heading=track.yaw(0.)
	trans.start(true)
	pose_free()
	trans.tick(0.)
	refresh(0.0)

func home():
	style(false)
	new_run()
	switch(HOME)
	refresh(0.0)

func new_run():
	gearbox.reset(true)
	style(false)
	order=[0,1,2]
	order.shuffle()
	order.append(3)
	stage=0
	score=0
	wins=0
	upgrades=[]
	cap=100
	max_ps=100
	ps=100
	bike_hp=100
	energy=cap
	begin_enemy()

func foe():
	return order[stage]

func begin_enemy():
	lap=1
	ps=mini(max_ps,ps+30)
	bike_hp=mini(100,bike_hp+25)
	enemy_hp=100
	energy=cap
	max_es=88+stage*17+(15 if foe()==1 else 0)
	es=max_es
	camera.environment.fog_light_color=[Color("416182"),Color("564b75"),Color("36627c"),Color("86535c")][stage]
	reset_pass()
	switch(READY)

func reset_pass():
	gearbox.reset()
	brake.clear()
	temp_yaw=0.
	for b in [player,rival]:
		brake.pose(b,0.,0.,0.,0.,0.,0.)
	fx.clear()
	rival.visible=not free_mode
	fallen=null
	guard=0
	guard_cooldown=0
	dash=0
	dash_used=false
	boosted=false
	slow=false
	slow_lock=false
	fear=false
	pressure=0.
	panic_time=0.
	shake=0
	swing=false
	toast_t=0
	time=0
	speed=0
	gear=1
	enemy_speed=0
	steering=0
	handle=0
	acceleration=0
	heading=0
	visual_lean=0
	camera_fov=0
	lean=0
	side=0
	suspension=0
	look=Vector2.ZERO
	aim=Vector2(0.425,0.076)
	player.position=Vector3(1.28,0,1000)
	player.rotation=Vector3.ZERO
	cam_x=player.position.x
	enemy_goal=-rng.randf_range(0.99,1.82)
	rival.position=Vector3(enemy_goal,0,-1000)
	rival.rotation=Vector3(0,PI,0)
	distance=2000
	enemy_lock=1.28
	enemy_strong=lap%3==2
	enemy_atk=true
	if not free_mode: trans.start(false)
	for b in [player,rival]:
		for n in ["Corpo","Elmo","Lanca","Moto"]:
			b.get_node(n).visible=true
	refresh(0.0)

func choose(i):
	if mode!=LOOT: return
	var code=choices[i]
	upgrades.append(code)
	if code==1: cap+=40
	if code==3:
		max_ps+=35
		ps=max_ps
	stage+=1
	begin_enemy()

func begin_pass():
	time=0.0
	switch(LIVE)

func accept():
	match mode:
		HOME,LOST,WON: new_run()
		READY: begin_pass()
		PAUSE: switch(previous)
		HELP: switch(back_to)
		PASS:
			if time>0.65: finish_pass()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and mode in [LIVE,FREE] and not auto_demo:
		previous=mode
		switch(PAUSE)

func shift_up():
	var old=gear
	gear=gearbox.up(speed,gear)
	if gearbox.stalled: fx.play("block",.47)
	elif old!=gear:
		if gearbox.surge>0: shake=.022
		fx.play("block" if gearbox.surge>0 else "hack",.72 if gearbox.surge>0 else 1.65)

func ignite():
	if gearbox.stalled:
		gearbox.start()
		fx.play("hack",.77)

func reset_on_road():
	gearbox.reset()
	brake.clear()
	fallen=null
	fx.clear()
	player.get_node("Corpo").show()
	player.get_node("Elmo").show()
	suspension=0.
	acceleration=0.
	speed=0.
	gear=1
	steering=0.
	side=0.
	lean=0.
	visual_lean=0.
	lateral=0.
	heading=track.yaw(progress)
	yaw_offset=0.
	pose_free()
	refresh(0.)

func _unhandled_input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_T:
			brake.wet=not brake.wet
			asphalt.set_shader_parameter("rain",brake.wet)
			if track.road_mat: track.road_mat.set_shader_parameter("rain",brake.wet)
		if e.keycode==KEY_V:
			helmet_on=not helmet_on
			for b in [player,rival]:
				for n in ["Cabelo","Rosto","Integral"]:
					b.get_node("Elmo/"+n).visible=helmet_on if n=="Integral" else not helmet_on
	if mode==OPEN:
		if e is InputEventKey and e.pressed and not e.echo:
			if e.keycode==KEY_ESCAPE: home()
			elif e.keycode==KEY_Q: fight.shift(0)
			elif e.keycode==KEY_R: ignite()
			elif e.keycode==KEY_B: effect_on=not effect_on
			elif e.keycode==KEY_ENTER and fight.ended: fight.start(fight.duo)
		return
	if mode==FLIP: return
	if mode==HOME and showroom:
		if e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			orbit-=e.relative.x*.009
		if e is InputEventKey and e.pressed and not e.echo:
			if e.keycode in [KEY_ESCAPE,KEY_G]: home()
			if e.keycode in [KEY_TAB,KEY_C]: show_blue=not show_blue
		return
	if e is InputEventMouseMotion:
		if mode not in [LIVE,FREE]: return
		if Input.is_key_pressed(KEY_ALT):
			look+=Vector2(-e.relative.x,-e.relative.y)*0.004
			look=look.clamp(Vector2(-1.65,-0.55),Vector2(1.65,0.55))
		else:
			aim+=Vector2(-e.relative.x,-e.relative.y)*0.00155
			limit_aim()
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_RIGHT and mode==LIVE: parry()
		elif e.button_index==MOUSE_BUTTON_LEFT:
			if mode==LOOT:
				for i in 3:
					if hud.card(i).has_point(e.position): choose(i)
			elif mode==HOME and Rect2(40,446,330,50).has_point(e.position): ride()
			elif mode==HOME and Rect2(40,500,330,50).has_point(e.position): fight.start(false)
			elif mode==HOME and Rect2(40,554,330,50).has_point(e.position): fight.start(true)
			elif mode==HOME and Rect2(42,606,303,65).has_point(e.position):
				back_to=HOME
				switch(HELP)
			elif mode not in [LIVE,FREE]: accept()
	if not (e is InputEventKey and e.pressed and not e.echo): return
	match e.keycode:
		KEY_ESCAPE:
			if mode==HELP: switch(back_to)
			elif mode==PAUSE: switch(previous)
			elif mode in [LIVE,READY,PASS,FREE]:
				previous=mode
				switch(PAUSE)
			elif mode in [LOST,WON]: home()
		KEY_H,KEY_F1:
			if mode==HELP: switch(back_to)
			else:
				back_to=mode
				switch(HELP)
		KEY_G:
			if mode==HOME:
				showroom=true
				studio.show()
				city.hide()
				orbit=-1.44
				trans.hide()
		KEY_U,KEY_P:
			if mode==HOME: fight.start(e.keycode==KEY_P)
		KEY_F2,KEY_F3,KEY_F4,KEY_F5:
			if free_mode and mode in [FREE,PAUSE]:
				trans.adjust(int(e.keycode==KEY_F3)-int(e.keycode==KEY_F2),10*(int(e.keycode==KEY_F5)-int(e.keycode==KEY_F4)))
				trans.tick(0.0)
				hud.queue_redraw()
		KEY_L:
			if mode==HOME: ride()
		KEY_B: effect_on=not effect_on
		KEY_TAB:
			if mode in [PAUSE,WON,LOST,LOOT]: home()
		KEY_M: muted=not muted
		KEY_R:
			if mode in [LIVE,FREE] and gearbox.stalled: ignite()
			elif mode==FREE: reset_on_road()
			elif mode==PAUSE:
				if free_mode: ride()
				else: new_run()
		KEY_C:
			cockpit=not cockpit
			camera_fov=0.0
		KEY_ENTER: accept()
		KEY_SPACE:
			if mode not in [FREE,LIVE,PASS]: accept()
		KEY_1,KEY_2,KEY_3: choose(e.keycode-KEY_1)
		KEY_Q:
			if mode in [FREE,LIVE]: shift_up()
		KEY_X: redirect()


func note(s):
	toast=s
	toast_t=0.75

func parry():
	if mode!=LIVE or guard_cooldown>0: return
	guard=0.245+(0.15 if 2 in upgrades else 0.0)
	guard_cooldown=1.12
	fx.play("block",0.72)

func direction():
	return float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))

func redirect():
	if mode!=LIVE or dash_used: return
	if distance>40:
		note("Vetorização disponível a 40 m")
		return
	if energy<25:
		note("Energia insuficiente")
		return
	dash_used=true
	energy-=25
	dash=0.14
	dash_dir=int(direction())
	if dash_dir==0: dash_dir=1 if player.position.x<1.57 else -1
	# Altera a trajetória lateral e reposiciona a lança no plano do adversário.
	boosted=true
	fx.play("hack",1.3)
	note("VETOR ATIVO")

func fear_speed():
	return 230 if 5 in upgrades else 300

func intimidate(dt,held):
	if fear:
		panic_time+=dt
		return
	var poised=held and energy>=30 and speed*3.6>=fear_speed() and distance<=320. and player.position.x<=2.35 and not brake.front and not brake.rear
	pressure=move_toward(pressure,1. if poised else 0.,dt*(1.96 if poised else 4.))
	if pressure>=1. and distance<=105. and poised:
		energy-=30
		fear=true
		fx.play("hack",.63)
		fx.sparks(rival.position+Vector3.UP*.24,true)
		note("RIVAL EM PÂNICO")

func low_hit():
	return error().y>.49

func assist(dt):
	# A atração só atua perto do alvo enquanto o jogador mantém o ataque.
	if not swing or distance>205. or brake.skid>.1: return
	var v=error()
	var low=v.y>.49
	if low: v.y-=.87
	if v.length()>1.95: return
	var before=aim
	auto_aim()
	if low: aim.y-=.20
	var preferred=aim
	aim=before.lerp(preferred,1.-exp(-dt*3.6)) if v.length()>.31 else before
	limit_aim()

func limit_aim():
	aim=aim.clamp(Vector2(-0.06,-0.21),Vector2(1.28,0.35))

func tip():
	return player.get_node("Lanca").to_global(Vector3(0,0,-4.36))

func target():
	return rival.to_global(Vector3(0,1.53,0))

func error():
	var v=tip()-target()
	return Vector2(v.x,-v.y)

func crit_radius():
	return 0.39 if 4 in upgrades else 0.245

func auto_aim():
	var hand=player.get_node("Lanca").position
	var v=target()-player.to_global(hand)
	v.z=-sqrt(maxf(0.15,4.36*4.36-v.x*v.x-v.y*v.y))
	var offset=player.global_basis.inverse()*v
	aim.y=asin(clampf(offset.y/4.36,-0.8,0.8))
	aim.x=asin(clampf(-offset.x/(4.36*cos(aim.y)),-0.95,0.95))
	limit_aim()

func _physics_process(delta):
	real_time+=delta
	if mode==OPEN:
		fight.tick(delta)
		fx.engine_tick(speed*.066+speed/LIMIT[gear]*24.,not fight.ended,false,muted)
		if gearbox.stalled: fx.motor.volume_db=-80
		hud.queue_redraw()
		return
	if mode==FLIP:
		flip_tick(delta)
		hud.queue_redraw()
		return
	if mode==FREE:
		ride_step(delta)
	elif mode==LIVE:
		drive(delta)
	elif mode==PASS:
		time+=delta
		var amount=delta*(0.17 if time<0.32 else 0.7)
		for b in [player,rival]:
			var sign_z=-1 if b==player else 1
			if fx.wrecks.has(b): continue
			b.position.z+=sign_z*amount*minf(86.,speed if b==player else enemy_speed)*(0.31 if b==fallen else 1.0)
		shake=maxf(0,shake-delta*0.48)
		if time>=2.15: finish_pass()
	elif mode==HOME:
		time+=delta
		if showroom: orbit+=delta*(.13+direction()*1.63)
	fx.engine_tick(speed*.066+speed/LIMIT[gear]*24.,mode in [LIVE,FREE],slow,muted)
	if gearbox.stalled: fx.motor.volume_db=-80
	if mode not in [PAUSE,HELP,FLIP]: refresh(delta)
	hud.queue_redraw()

func dynamics(dt,gas,front,axis):
	var v0=speed
	gear=gearbox.down(speed,gear)
	if auto_demo and demo_shift and speed>=LIMIT[gear]*.90 and gear<6:
		gear=gearbox.up(speed,gear)
	var rear=demo_rear if auto_demo else Input.is_key_pressed(KEY_SPACE)
	var backing=gearbox.backing(dt,speed,demo_back if auto_demo else Input.is_key_pressed(KEY_S),gas,front or rear)
	if backing:
		gas=false
		gear=1
	var force=brake.step(dt,speed,gas,front,rear,axis,gear)
	if backing:
		brake.front_spin+=gearbox.reverse*dt/.476
		brake.rear_spin+=gearbox.reverse*dt/.476
	force=gearbox.force(dt,speed,gear,gas,front or rear or brake.timer>0.,force)
	speed=clampf(speed+force*dt,0.,gearbox.top(gear))
	acceleration=lerpf(acceleration,(speed-v0)/maxf(0.00001,dt),1-exp(-dt*10))
	var fast=brake.pace(speed)
	var response=lerpf(9.8,2.65,sqrt(fast))
	steering=move_toward(steering,axis*brake.control(speed),dt*(response if axis!=0 else 13.))
	handle=-steering*brake.bar_max(speed)
	var target_lean=-steering*brake.bank_max(speed)
	if dash>0: target_lean=-dash_dir*0.44
	lean=lerpf(lean,target_lean,1-exp(-dt*(16. if axis==0 else 12.5-fast*3.)))
	visual_lean=lerpf(visual_lean,lean,1-exp(-dt*10.0))
	brake.ground(dt,speed,visual_lean,axis)
	var target_side=steering*brake.lateral_limit(speed)+brake.lateral*.92
	if backing: target_side=-steering*gearbox.reverse*.65
	if brake.timer>0: target_side=brake.sign_x*10.
	side=lerpf(side,target_side,1-exp(-dt*(8.6-fast*(4.6 if brake.wet else 1.3))))
	spin=fposmod(spin-speed*dt/0.47,TAU)
	# Animar o conjunto suspenso mantendo os dois eixos em contato com a pista.
	suspension=brake.pitch-clampf(acceleration*.0014,0.,.053)

func pose_free():
	var s=progress
	player.position=track.loc(s,lateral,0.0)
	player.rotation=Vector3(0,heading,lean)

func braking():
	return Input.is_key_pressed(KEY_E)

func ride_step(dt):
	time+=dt
	toast_t=maxf(0,toast_t-dt)
	shake=maxf(0,shake-dt*.4)
	dynamics(dt,demo_gas if auto_demo else Input.is_key_pressed(KEY_W),demo_brake if auto_demo else braking(),demo_steer if auto_demo else direction())
	# A curva da pista nunca altera o rumo. A direção depende apenas do guidão e da inclinação.
	if brake.crash:
		start_flip()
		return
	var turn_rate=brake.yaw_rate(speed,steering,lean)
	if gearbox.reverse>0.: turn_rate=-gearbox.reverse*tan(handle)/2.12
	if brake.wet: turn_rate*=.94
	heading=wrapf(heading+turn_rate*dt,-PI,PI)
	var travel=dt*(speed-gearbox.reverse)
	var next=player.position+Vector3.FORWARD.rotated(Vector3.UP,heading)*travel+Vector3.RIGHT.rotated(Vector3.UP,heading)*brake.lateral*dt*5.8
	# Projeta o deslocamento no trecho de asfalto mais próximo sem rodar a moto.
	var s=progress
	for it in 3:
		s+=(next-track.sample(s)).dot(Vector3.FORWARD.rotated(Vector3.UP,track.yaw(s)))
	lateral=(next-track.sample(s)).dot(track.right(s))
	odometer+=s-progress
	progress=fposmod(s,track.length)
	circuit_lap=maxi(circuit_lap,1+floori(odometer/track.length))
	yaw_offset=angle_difference(track.yaw(progress),heading)
	if absf(lateral)>14.82:
		lateral=sign(lateral)*14.82
		speed=maxf(0,speed-dt*(16.+37.*absf(sin(yaw_offset))))
		shake=.022
		note("MURETA    /    R  REPOSICIONAR")
	if not Input.is_key_pressed(KEY_ALT): look=look.lerp(Vector2.ZERO,1-exp(-dt*7))
	var old=player.position
	pose_free()
	rode+=old.distance_to(player.position)
	trans.tick(dt)

func drive(delta):
	slow=Input.is_key_pressed(KEY_SHIFT) and energy>0 and not slow_lock
	if slow:
		energy=maxf(0,energy-delta*24)
		if energy<=0: slow_lock=true
	var dt=delta*(0.27 if slow else (0.31 if distance<130 and speed>40. else 1.0))
	time+=dt
	guard=maxf(0.0,guard-dt)
	guard_cooldown=maxf(0.0,guard_cooldown-dt)
	toast_t=maxf(0,toast_t-delta)
	swing=(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_J) or auto_swing) and guard<=0
	var throttle=demo_gas if auto_demo else Input.is_key_pressed(KEY_W)
	var front=demo_brake if auto_demo else braking()
	dynamics(dt,throttle,front,demo_turn if auto_demo else direction())
	if brake.crash:
		start_flip()
		return
	intimidate(dt,demo_fear if auto_demo else Input.is_key_pressed(KEY_F))
	enemy_speed=move_toward(enemy_speed,32. if fear else 80.0+stage*3.+(4 if foe()==0 else 0),dt*(108. if fear else 19.))
	var x=player.position.x+side*dt
	if dash>0:
		x+=dash_dir*minf(dt,dash)*5.1
		dash=maxf(0,dash-dt)
	if x<0.86 or x>10.88:
		speed=maxf(0.,speed-16*dt)
		side=0
	player.position.x=clampf(x,0.86,10.88)
	player.position.z=minf(1128.,player.position.z-(speed-gearbox.reverse)*dt)
	temp_yaw=-atan2(side,maxf(speed,6))
	player.rotation=Vector3(0,temp_yaw-brake.skid*brake.sign_x*1.32,lean)
	rival.position.z+=enemy_speed*dt
	distance=player.position.z-rival.position.z
	trans.tick(dt)
	var weave=0.31 if foe()==2 else 0.14
	var lane=enemy_goal+sin(time*3+lap)*weave
	if fear: lane-=.75
	rival.position.x=move_toward(rival.position.x,lane,dt*1.5)
	rival.rotation.z=(lane-rival.position.x)*0.39+cos(time*3+lap)*weave*0.21
	if fear:
		var slip=smoothstep(0.,.42,panic_time)
		rival.rotation=Vector3(0,PI-slip*.84,-slip*.61)
	if distance>16.0-stage*1.9: enemy_lock=player.position.x
	aim+=Input.get_vector("ui_right","ui_left","ui_down","ui_up")*delta*0.56
	limit_aim()
	update_lances()
	assist(delta)
	if dash>0 or (boosted and dash==0 and dash_dir!=0):
		auto_aim()
		if dash<=0: dash_dir=0
	if not Input.is_key_pressed(KEY_ALT): look=look.lerp(Vector2.ZERO,1-exp(-delta*7))
	update_lances()
	if distance<=maxf(3.2,player.position.z-tip().z+0.18):
		resolve()

func update_lances():
	var lance=player.get_node("Lanca")
	lance.rotation=Vector3(aim.y,aim.x,0)
	if guard>0: lance.rotation=Vector3(0.55,1.17,0.0)
	elif not swing and mode!=PASS: lance.rotation.x+=0.18
	var opponent=rival.get_node("Lanca")
	var offset=enemy_lock-rival.position.x-0.51
	opponent.rotation=Vector3(0.075,asin(clampf(offset/4.36,0.05,0.94)),0)
	if fear: opponent.rotation.x=0.43

func resolve():
	var deflect=guard>0 and enemy_atk and not fear and absf(enemy_lock-player.position.x)<0.78
	var incoming=enemy_atk and not fear and absf(enemy_lock-player.position.x)<0.58 and enemy_lock-rival.position.x<4.56
	var miss=error()
	var low=low_hit()
	if low: miss.y-=.87
	var good=swing and miss.length()<=.84 and speed>=6 and absf(player.position.x-rival.position.x)<5.47
	var critical=good and miss.length()<=crit_radius() and speed>=22
	var dmg=0
	var received=0
	var dealt_bike=0
	var taken_bike=0
	if deflect:
		dmg=52+stage*4
		energy=minf(cap,energy+28)
		result="PARRY  /  CONTRA-ATAQUE"
	elif good:
		dmg=roundi(24+minf(speed,68.)*0.9)+(22 if 0 in upgrades else 0)
		if critical: dmg=roundi(dmg*1.73)
		result="CRÍTICO" if critical else "GOLPE CERTO"
	else:
		result="SEM ALCANCE" if speed<9 else ("FORA DO ALVO" if swing else "SEM ATAQUE")
	if good and low and not deflect:
		dealt_bike=dmg
		dmg=0
		result="MOTO  /  CRÍTICO" if critical else "GOLPE NA MOTO"
	if fear:
		dealt_bike+=22
		if not good: result="RIVAL EM PÂNICO"
	if incoming and not deflect:
		if enemy_strong:
			taken_bike=53+stage*5
		else:
			received=34+stage*4
			taken_bike=9
	if dealt_bike>0:
		enemy_hp=maxi(0,enemy_hp-dealt_bike)
		score+=dealt_bike
		fx.sparks(rival.position+Vector3.UP*.6,true)
	if taken_bike>0:
		bike_hp=maxi(0,bike_hp-taken_bike)
		fx.sparks(player.position+Vector3.UP*.62,false)
	if dmg>0:
		es=maxi(0,es-dmg)
		score+=dmg
		fx.sparks(target(),true)
	if received>0:
		ps=maxi(0,ps-received)
		fx.sparks(player.position+Vector3(-0.52,1.36,-0.55),false)
	reply="Rival   −%d P   −%d M      /      Você   −%d P   −%d M"%[dmg,dealt_bike,received,taken_bike]
	if fear: reply+="   •   Pressão"
	elif not incoming and enemy_atk: reply+="     •     Esquiva"
	if dmg+received+dealt_bike+taken_bike>0:
		shake=0.12 if critical or deflect else 0.076
		fx.play("block" if deflect else "hit",0.86 if critical else 1.0)
	var down=ps==0 or bike_hp==0
	var other=es==0 or enemy_hp==0
	if down or other:
		fallen=player if down else rival
		if other: fx.eject(rival,Vector3.BACK,enemy_speed)
		if down: fx.eject(player,Vector3.FORWARD,speed)
		if down and other: result="QUEDA DUPLA"
		elif down: result="MOTO DESTRUÍDA" if bike_hp==0 else "VOCÊ CAIU"
		else: result="MOTO RIVAL DESTRUÍDA" if enemy_hp==0 else "RIVAL DERRUBADO"
	time=0
	slow=false
	switch(PASS)

func finish_pass():
	if mode!=PASS: return
	if ps==0 or bike_hp==0:
		end_run(LOST)
	elif es==0 or enemy_hp==0:
		wins+=1
		score+=250
		if stage==3:
			end_run(WON)
		else:
			choices=[]
			for i in MODS.size():
				if not upgrades.has(i): choices.append(i)
			choices.shuffle()
			choices.resize(3)
			switch(LOOT)
	else:
		lap+=1
		energy=minf(cap,energy+32)
		reset_pass()
		begin_pass()

func end_run(state):
	if score>best and not auto_demo:
		best=score
		var config=ConfigFile.new()
		config.set_value("game","best",best)
		config.save("user://records.cfg")
	switch(state)

func refresh(dt):
	if mode!=PASS and not free_mode: update_lances()
	player.get_node("Lanca").visible=not free_mode and fallen!=player
	if mode in [FREE,LIVE,READY]:
		brake.pose(player,visual_lean,heading if free_mode else temp_yaw,real_time,acceleration,handle,speed)
	if track.road_mat: track.road_mat.set_shader_parameter("rain",brake.wet)
	var exposed=not free_mode or not track.tube(int(progress/track.STEP))
	climate.apply(real_time,speed,lean,brake.wet and exposed,not showroom and mode in [HOME,FREE,LIVE,READY,PASS],brake.skid)
	for wheel in ["Frente","Tras"]: rival.get_node(wheel).rotation.x=spin
	var first=cockpit and brake.skid<.04 and fallen==null and mode!=HOME
	camera.cull_mask=1 if first else 3
	for m in player.get_node("Lanca").get_children(): m.layers=1 if first else 2
	cockpit_art.sync(dt,first,heading if free_mode else player.rotation.y)
	var ratio=clampf(speed/250.0,0.,1.)
	smear.visible=effect_on and mode in [LIVE,FREE] and speed>7
	smear.material.set_shader_parameter("speed",smoothstep(7,250,speed)*(0.24 if slow else 1.0))
	smear.material.set_shader_parameter("turn",lean)
	smear.material.set_shader_parameter("first",first)
	player.get_node("Elmo").visible=not first and fallen!=player
	var p=player.position
	if mode==HOME:
		if showroom:
			player.visible=not show_blue
			rival.visible=show_blue
			var model=rival if show_blue else player
			model.position=Vector3.ZERO
			model.rotation=Vector3.ZERO
			model.get_node("Lanca").hide()
			var center=model.position+Vector3(0,1.135,0)
			camera.position=center+Vector3(0,.51,4.21).rotated(Vector3.UP,orbit)
			camera.look_at(center)
			camera.fov=42
			return
		var angle=0.13*sin(time*0.47)
		camera.position=p+Vector3(-4.12,1.62,-3.64).rotated(Vector3.UP,angle)
		camera.look_at(p+Vector3(0.18,1.09,-1.51))
		camera.fov=39
		return
	if fallen!=null and fx.ejected!=null:
		var focus=fx.ejected.global_position
		var eye=focus+Vector3(4.0 if fallen==rival else -4.0,1.3,-3.9 if fallen==rival else 3.9)
		eye.x=clampf(eye.x,-11.,11.)
		camera.position=eye
		camera.look_at(focus+Vector3(0,-0.28,0))
		camera.fov=54
		return
	var yaw=heading if free_mode else temp_yaw*.37
	var forward=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var right=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	var target_fov=gearbox.kick*6.+(65.0 if first else 51.0)+smoothstep(0,250.,speed)*(33. if first else 35.)
	if camera_fov==0 or dt==0: camera_fov=target_fov
	else: camera_fov=lerpf(camera_fov,target_fov,1-exp(-dt*5.5))
	camera.fov=camera_fov
	if first:
		camera.position=p+Vector3.UP*(1.89-suspension-.08*ratio)-right*lean*.94+forward*.36
		var pitch=-.147-suspension*.48+gearbox.kick*.054
		camera.look_at(camera.position+forward+Vector3.UP*pitch-right*(.0 if free_mode else .094))
		camera.rotate_object_local(Vector3.UP,look.x)
		camera.rotate_object_local(Vector3.RIGHT,look.y)
	else:
		var center=p+Vector3.UP*1.34
		var arm=Vector3(-.84 if not free_mode else 0.,1.33,4.98+ratio*.13+gearbox.kick*.55)
		arm=arm.lerp(Vector3(brake.sign_x*.37,.34,3.29),brake.skid)
		camera.position=center+arm.rotated(Vector3.RIGHT,-look.y).rotated(Vector3.UP,yaw+look.x)
		if free_mode:
			var away=track.right(progress)
			var off=(camera.position-track.sample(progress)).dot(away)
			camera.position+=away*(clampf(off,-15.,15.)-off)
		camera.look_at(center+Vector3(-.48 if not free_mode else 0.,-.37,lerpf(-4.8,-.4,brake.skid)).rotated(Vector3.UP,yaw+look.x))
	camera.rotate_object_local(Vector3.BACK,lean*(0.63 if first else .18))
	camera.position.y+=sin(real_time*47)*ratio*0.005+shake*sin(real_time*92)
	camera.position.x+=shake*cos(real_time*67)


func start_flip():
	if mode==FLIP: return
	switch(FLIP)
	time=0.
	flip_dir=Vector3.FORWARD.rotated(Vector3.UP,heading if free_mode else 0.)
	fallen=player
	fx.eject(player,flip_dir,speed,brake.scraped)
	fx.sparks(player.position+Vector3.UP*.4,false)
	fx.play("hit",.52)
	camera.cull_mask=3
	cockpit_art.hide()
	smear.hide()
	speed=0.
	fx.engine_tick(0.,false,false,muted)

func flip_tick(dt):
	time+=dt
	var center=fx.ejected.position.lerp(fx.wrecks[player].position,.32)+Vector3.UP*.35
	camera.position=center-flip_dir*6.7+flip_dir.cross(Vector3.UP)*2.77+Vector3.UP*1.5
	camera.fov=57.
	camera.look_at(center+flip_dir*1.23)
	climate.apply(real_time,0.,0.,brake.wet,true,0.)
	if time>=3.15:
		player.rotation=Vector3.ZERO
		if free_mode:
			switch(FREE)
			reset_on_road()
		else:
			ps=0
			end_run(LOST)
