extends Node
var a
var duo=false
var screens=[]
var blurs=[]
var cams=[]
var bikes=[]
var brakes=[]
var boxes=[]
var speed=[0.,0.]
var gears=[1,1]
var side=[0.,0.]
var leaned=[0.,0.]
var evaded=[false,false]
var crash=[false,false]
var result=""
var subtitle=""
var locked=false
var initial=[0.,0.]
var since=0.
var ended=false
var crossed=false
var base=[Vector3.ZERO,Vector3.ZERO]
var cooldown=0.
var cpu_plan=0
var demo=[0.,0.]
var demo_slides=[false,false]
var demo_gas=[true,true]
func setup(game):
	a=game
	bikes=[a.player,a.rival]
	boxes=[a.gearbox,preload("res://cambio.gd").new()]
	brakes=[a.brake,preload("res://freios.gd").new()]
	for i in 2:
		var vp=SubViewport.new()
		vp.size=Vector2i(640,720)
		vp.world_3d=a.get_viewport().world_3d
		vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
		add_child(vp)
		var cam=Camera3D.new()
		cam.environment=a.camera.environment
		cam.cull_mask=3
		cam.fov=62
		cam.far=490
		vp.add_child(cam)
		var fx=a.smear.duplicate()
		fx.material=a.smear.material.duplicate()
		fx.size=Vector2(640,720)
		vp.add_child(fx)
		blurs.append(fx)
		cams.append(cam)
		screens.append(vp)
func stop():
	a.climate.streak.z_index=0
	for vp in screens: vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
func start(two):
	a.cockpit=false
	a.new_run()
	duo=two
	a.climate.streak.z_index=1 if duo else 0
	result=""
	subtitle=""
	ended=false
	crossed=false
	since=0.
	locked=false
	cpu_plan=a.rng.randi_range(0,3)
	cooldown=1.35
	for i in 2:
		var d=1-2*i
		speed[i]=0.
		side[i]=0.
		leaned[i]=0.
		gears[i]=1
		evaded[i]=false
		crash[i]=false
		brakes[i].clear()
		boxes[i].reset(true)
		brakes[i].wet=a.brake.wet
		var b=bikes[i]
		b.position=Vector3(0,0,720*d)
		b.rotation=Vector3(0,PI*i,0)
		b.get_node("Lanca").visible=true
		b.get_node("Lanca").rotation=Vector3(.018,-.075,0)
		brakes[i].pose(b,0.,PI*i,0.,0.,0.,0.)
		screens[i].render_target_update_mode=SubViewport.UPDATE_ALWAYS if duo else SubViewport.UPDATE_DISABLED
	a.distance=1440.
	a.switch(a.OPEN)
	a.camera.cull_mask=3
	a.smear.hide()
	a.cockpit_art.hide()
	frame()

func shift(i):
	if not ended and cooldown<=0: gears[i]=boxes[i].up(speed[i],gears[i])

func go(i,dt):
	var d=1-2*i
	var b=bikes[i]
	var f=brakes[i]
	f.wet=a.brake.wet
	var key=Input.is_key_pressed
	var axis=a.direction() if i==0 else float(key.call(KEY_RIGHT))-float(key.call(KEY_LEFT))
	var gas=key.call(KEY_W if i==0 else KEY_UP)
	var front=a.braking() if i==0 else key.call(KEY_DOWN)
	var rear=key.call(KEY_SPACE if i==0 else KEY_SHIFT)
	if a.auto_demo:
		axis=demo[i]
		front=false
		rear=demo_slides[i]
		gas=demo_gas[i]
	if i==1 and not duo:
		gas=true
		front=false
		rear=false
		axis=0.
		if not locked: axis=clampf((b.position.x-a.player.position.x)*.51-side[i]*.096,-1,1)
		elif cpu_plan==3 and not crossed and a.distance<91:
			axis=-1.
			rear=true
	if (i==1 or a.auto_demo) and speed[i]>=a.LIMIT[gears[i]]*.91: shift(i)
	gears[i]=boxes[i].down(speed[i],gears[i])
	var request=(a.demo_back if a.auto_demo else key.call(KEY_S)) if i==0 else (duo and key.call(KEY_SLASH))
	if boxes[i].backing(dt,speed[i],request,gas,front or rear):
		gas=false
		gears[i]=1
		f.front_spin+=boxes[i].reverse*dt/.476
		f.rear_spin+=boxes[i].reverse*dt/.476
	var force=f.step(dt,speed[i],gas,front,rear,axis,gears[i])
	force=boxes[i].force(dt,speed[i],gears[i],gas,front or rear or f.timer>0.,force)
	speed[i]=clampf(speed[i]+force*dt,0.,boxes[i].top(gears[i]))
	if i==1 and not duo: speed[i]=minf(speed[i],136.)
	axis*=f.control(speed[i])
	leaned[i]=lerpf(leaned[i],-axis*f.bank_max(speed[i]),1.-exp(-dt*11))
	var target=(axis*f.lateral_limit(speed[i])+f.lateral*.92) if f.timer<=0 else f.sign_x*16.
	if boxes[i].reverse>0.: target=-axis*boxes[i].reverse*.65
	side[i]=lerpf(side[i],target,1-exp(-dt*(6. if f.wet else 10.)))
	b.position.x=clampf(b.position.x+side[i]*d*dt,-10.7,10.7)
	b.position.z=clampf(b.position.z-(speed[i]-boxes[i].reverse)*dt*d,-1128.,1128.)
	f.ground(dt,speed[i],leaned[i],axis)
	f.pose(b,leaned[i],PI*i-atan2(side[i],maxf(25,speed[i])),a.real_time,force,-axis*f.bar_max(speed[i]),speed[i])
	var shaft=b.get_node("Lanca")
	shaft.rotation.x=.035+f.skid*.44
	var offset=(bikes[1-i].position.x-b.position.x)*d+.42
	shaft.rotation.y=lerp_angle(shaft.rotation.y,-asin(clampf(offset/4.36,-.91,.91)),1.-exp(-dt*18.))
	if locked and not crossed and f.drift_time<=.63 and f.skid>.14 and absf(b.position.x-initial[i])>1.02 and absf(initial[0]-initial[1])<3.6:
		evaded[i]=true
	crash[i]=f.crash

func finish(winner,reason):
	ended=true
	since=0.
	subtitle=reason
	result=["REN VENCEU","AOI VENCEU","EMPATE"][winner]
	for i in 2:
		base[i]=bikes[i].position
		if crash[i]:
			a.fx.eject(bikes[i],Vector3.FORWARD*(1-2*i),speed[i],brakes[i].scraped)
			a.fx.sparks(base[i]+Vector3.UP,false)
	a.fx.play("hit" if crash.has(true) else "hack",.83)
func tick(dt):
	if ended:
		since+=dt
		for i in 2:
			if crash[i]: continue
			bikes[i].position.z=base[i].z-(1-2*i)*6.*(1.-exp(-since))
		frame()
		return
	if cooldown>0:
		cooldown-=dt
		frame()
		return
	a.time+=dt
	var closing=maxf(1.,speed[0]+speed[1])
	if not crossed and a.distance<closing*.61 and a.distance<240 and not locked:
		locked=true
		for i in 2: initial[i]=bikes[i].position.x
	var step=dt*(.31 if locked else 1.)
	for i in 2: go(i,step)
	a.speed=speed[0]
	a.gear=gears[0]
	a.distance=a.player.position.z-a.rival.position.z
	if crash.has(true):
		finish(2 if crash.has(false)==false else (1 if crash[0] else 0),"QUEDA NA CURVA" if brakes[0].scraped or brakes[1].scraped else "CAPOTAGEM")
	elif not crossed and a.distance<=3.4:
		crossed=true
		var gap=absf(a.player.position.x-a.rival.position.x)
		if gap<=1.14:
			crash=[true,true]
			finish(2,"COLISÃO FRONTAL")
		elif evaded[0]!=evaded[1]:
			finish(0 if evaded[0] else 1,"ESQUIVA E SLIDE")
		elif evaded[0] and evaded[1]:
			finish(2,"ESQUIVA DUPLA")
		elif gap<=3.45:
			if absf(speed[0]-speed[1])<1.4:
				crash=[true,true]
				finish(2,"GOLPE DUPLO")
			else:
				var hitter=0 if speed[0]>speed[1] else 1
				crash[1-hitter]=true
				finish(hitter,"GOLPE DE LANÇA")
		else: finish(2,"FORA DE ALCANCE")
	frame()

func frame():
	for i in 2:
		var cam=cams[i] if duo else a.camera
		if i==1 and not duo: break
		var d=1-2*i
		var p=bikes[i].position
		if ended and crash[i]: p=a.fx.wrecks[bikes[i]].position.lerp(a.fx.riders[bikes[i]].position,.52)
		var k=brakes[i].skid
		var at=p+Vector3(0,1.23,0)
		var x=clampf(p.x+k*brakes[i].sign_x*d*.37,-11.,11.)
		cam.position=Vector3(x,2.74+float(ended)*.7,p.z+d*(6.4-1.6*k-.55*boxes[i].kick))
		var pace=smoothstep(0,250.,speed[i])
		cam.fov=(56 if duo else 51)+pace*(28 if duo else 35)+boxes[i].kick*5.
		var blur=blurs[i] if duo else a.smear
		blur.visible=a.effect_on and not ended and speed[i]>7.
		blur.material.set_shader_parameter("speed",pace*(.35 if locked else 1.))
		blur.material.set_shader_parameter("turn",leaned[i])
		blur.material.set_shader_parameter("first",false)
		cam.look_at(at+Vector3(0,-.33,-d*(.7 if ended or k>.1 else 5.)))
	a.climate.apply(a.real_time,0. if ended else a.speed,0.,a.brake.wet,true,brakes[0].skid)
func hud(h):
	if duo:
		for i in 2: h.draw_texture_rect(screens[i].get_texture(),Rect2(i*640,0,640,720),false)
		h.draw_rect(Rect2(638,0,4,720),h.INK)
	for i in 2:
		var x=28+i*968
		h.quad(x,23,248,72,h.INK)
		h.txt(x+16,52,"01    REN" if i==0 else ("02    AOI" if duo else "02    AOI  /  CPU"),22,h.HOT if i==0 else h.CYAN,-1,true)
		h.txt(x+16,80,"%03d km/h    •    %dª"%[int(speed[i]*3.6),gears[i]],19)
		if boxes[i].reverse>0. and i==1: h.txt(x+147,52,"RÉ",19,h.GOLD)
		if brakes[i].danger: h.bar(x,99,249,9,brakes[i].balance,h.HOT)
		elif not ended and brakes[i].lean_risk>0.:
			h.bar(x,99,249,9,brakes[i].lean_risk,h.GOLD)
			h.quad(x,177,248,33,h.INK)
			h.txt(x+14,200,"ALIVIE A DIREÇÃO",17,h.GOLD,-1,true)
	if not ended: h.motor_strip(28,115,248,speed[0],gears[0],boxes[0])
	h.quad(487,22,297,55,h.INK)
	h.mid(57,"CONFRONTO     /     %d m"%maxi(0,ceili(a.distance)),21,h.GOLD,true)
	if ended:
		h.quad(336,514,600,155,h.INK)
		h.mid(571,result,43,h.GOLD,true)
		h.mid(606,subtitle,21)
		h.mid(644,"Enter   Nova partida                Esc   Menu",18,h.CYAN)
	else:
		h.quad(112,607,1046,84,h.INK)
		if locked: h.mid(641,"ESQUIVE AGORA    /    SLIDE",24,h.GOLD,true)
		else: h.mid(639,"REN     W  Acelerar     Q  Marcha     E  Frente     A / D + Espaço  Slide",19,h.PAPER)
		h.mid(673,"AOI     ↑  Acelerar     ↓  Frente     ← / → + Shift  Slide     •     Câmbio automático" if duo else "Passe rente com mais velocidade ou escape no último instante com um slide.",18,h.CYAN)
