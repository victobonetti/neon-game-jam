extends SceneTree
var a
var fail=0
const D=1./60.
func _initialize(): call_deferred("test")
func check(ok,title):
	print("OK " if ok else "FALHOU ",title)
	if not ok: fail+=1
func key(k):
	var e=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	a._unhandled_input(e)
func match_test(duo,x,v1,v2,evade,title):
	var f=a.fight
	f.start(duo)
	f.cooldown=0.
	f.cpu_plan=0
	f.speed=[v1,v2]
	f.gears=[5,5]
	a.player.position=Vector3(x,0,70)
	a.rival.position=Vector3(0,0,-70)
	a.distance=140.
	f.demo=[1. if evade==1 else 0.,1. if evade==2 else 0.]
	f.demo_slides=[evade==1,evade==2]
	for i in 210:
		f.tick(D)
		if f.ended: break
	check(f.ended and f.result+" / "+f.subtitle==title,"Confronto "+str(duo)+" "+f.result+" / "+f.subtitle+" esperado "+title)
func lean_tests():
	for rain in [true,false]:
		for d in [-1.,1.]:
			var f=preload("res://freios.gd").new()
			f.wet=rain
			var label=("chuva" if rain else "seco")+(" esquerda" if d<0. else " direita")
			var limit=51 if rain else 60
			var extreme=-d*f.bank_max(250.)
			for i in 150: f.ground(D,250.,-d*deg_to_rad(49.9),d)
			check(f.lean_risk==0. and not f.crash,"49,9 graus sem queda "+label)
			for i in limit-1: f.ground(D,250.,extreme,d)
			check(f.lean_risk>.95 and not f.crash,"Tempo de recuperação "+label)
			f.ground(D,250.,extreme,0.)
			check(not f.crash and f.lean_risk==0.,"Soltar no último momento "+label)
			for i in 28: f.ground(D,250.,extreme,d)
			f.ground(D,250.,extreme,-d)
			check(not f.crash and f.lean_risk==0.,"Contraesterço "+label)
			for i in 28: f.ground(D,250.,extreme,d)
			f.step(D,250.,false,false,true,d,6)
			f.ground(D,250.,extreme,d)
			check(f.lean_risk==0. and not f.crash,"Slide protegido "+label)
			f.clear()
			for i in limit: f.ground(D,250.,extreme,d)
			check(f.crash and f.scraped,"Queda por excesso prolongado "+label)
			f.clear()
			check(not f.crash and not f.scraped and f.lean_risk==0.,"Reinício "+label)

func test():
	lean_tests()
	a=load("res://arena.tscn").instantiate()
	root.add_child(a)
	a.auto_demo=true
	a.set_physics_process(false)
	key(KEY_L)
	check(a.mode==a.FREE and a.trans.riders.size()==0,"Represa sem NPCs")
	key(KEY_F3)
	check(a.trans.riders.size()==1,"Trânsito opcional")
	key(KEY_F2)
	var box=a.gearbox
	a.demo_back=true
	a.demo_gas=false
	for i in 100: a.ride_step(D)
	check(box.reverse>4 and a.odometer< -3 and a.speed==0.,"Ré no S")
	a.demo_gas=true
	for i in 100: a.ride_step(D)
	check(box.reverse==0. and a.speed>10,"W retoma a marcha à frente")
	a.demo_gas=false
	a.ride_step(D)
	check(box.reverse==0.,"Bloqueio de ré em movimento")
	a.demo_gas=true
	a.demo_back=false
	a.ride()
	a.speed=14.
	key(KEY_Q)
	for i in 180: a.ride_step(D)
	check(box.stalled and a.speed==0. and a.gear==1,"Troca prematura em primeira mantém motor desligado")
	key(KEY_R)
	for i in 90: a.ride_step(D)
	check(not box.stalled and box.perfect(a.speed,a.gear),"Ignição R e faixa ideal")
	key(KEY_Q)
	check(a.gear==2 and box.feedback=="TROCA PERFEITA" and box.health==100,"Q perfeito sem desgaste")
	for i in 21: a.ride_step(D)
	var initial=a.speed
	key(KEY_Q)
	var pulse=[]
	for i in 35:
		a.ride_step(D)
		pulse.append(box.kick)
	check(pulse[3]<.1 and pulse[17]>.90 and pulse[32]<.01,"Pulso de torque progressivo")
	check(a.gear==3 and a.speed>initial+16 and box.health==88,"Troca antecipada provoca tranco e desgaste")
	a.demo_gas=false
	var before=a.speed
	for i in 40: a.ride_step(D)
	check(box.retarding and before>a.speed+4,"Freio motor ao soltar W")
	a.speed=28.
	a.ride_step(D)
	check(a.gear==2 and box.cut>0. and box.retarding,"Redução com freio motor")
	a.demo_gas=true
	key(KEY_R)
	check(box.health==88 and box.top(6)<250.,"Reposicionamento não repara motor")
	a.new_run()
	a.accept()
	a.gear=4
	a.speed=79.
	key(KEY_Q)
	a.reset_pass()
	check(box.health==88 and not box.stalled,"Dano persiste na passagem seguinte")
	a.begin_enemy()
	check(box.health==88,"Desgaste ao mudar de duelo")
	a.ride()
	check(box.health==100,"Nova tentativa repara o motor")
	var b=a.brake
	var t=a.track
	var min_radius=100000.
	for i in t.N:
		var s=i*t.STEP
		min_radius=minf(min_radius,t.STEP/maxf(.00001,absf(angle_difference(t.yaw(s),t.yaw(s+t.STEP)))))
	print("Raio mínimo ",min_radius," m, extensão ",t.length)
	check(min_radius>500 and t.length==12288.,"Curvas longas")
	var head=a.heading
	for j in 114: a.ride_step(D)
	check(absf(angle_difference(head,a.heading))<.0001,"Sem correção de curva")
	var last=0.
	var rate=10.
	var bar=10.
	for v in [8.,28.,70.,150.,250.]:
		a.reset_on_road()
		a.speed=v
		a.gear=6
		for j in 60:
			a.speed=v
			a.dynamics(D,true,false,1.)
		var r=absf(b.yaw_rate(v,a.steering,a.lean))
		print("%d km/h, inclinação %.2f graus, giro %.2f graus/s, guidão %.2f graus"%[roundi(v*3.6),rad_to_deg(absf(a.lean)),rad_to_deg(r),rad_to_deg(absf(a.handle))])
		check(rate>r and absf(a.lean)>last and absf(a.handle)<bar,"Direção progressiva")
		last=absf(a.lean)
		rate=r
		bar=absf(a.handle)
	a.reset_on_road()
	a.demo_shift=true
	var elapsed=0.
	for i in 1900:
		a.dynamics(D,true,false,0.)
		elapsed+=D
		if a.speed>=250.: break
	print("0 a 900 km/h %.2f s"%elapsed)
	check(elapsed>15. and elapsed<24.,"Aceleração gradual")
	check(a.gear==6 and a.speed==250.,"900 km/h")
	a.refresh(0.)
	check(a.camera.fov==98. and a.smear.visible,"FOV e blur em primeira pessoa")
	key(KEY_C)
	a.refresh(0.)
	check(a.camera.fov==86.,"FOV em terceira pessoa")
	key(KEY_B)
	a.refresh(0.)
	check(not a.smear.visible,"Blur desligável")
	key(KEY_B)
	var f=preload("res://freios.gd").new()
	var rear=preload("res://freios.gd").new()
	var dry=preload("res://freios.gd").new()
	dry.wet=false
	var stop=[0.,0.,0.]
	for i in 22:
		stop[0]+=f.step(D,180.,false,true,false,1.,6)
		stop[1]+=rear.step(D,180.,false,false,true,0.,6)
		stop[2]+=dry.step(D,180.,false,true,false,1.,6)
	check(stop[0]<stop[1] and f.pitch>0. and rear.pitch<0. and f.control(180)<rear.control(180),"Dianteira transfere peso e limita direção")
	check(stop[0]>stop[2] and f.lateral>dry.lateral,"Chuva reduz aderência")
	a.demo_brake=true
	for i in 40:
		if a.mode==a.FREE: a.ride_step(D)
	check(a.mode==a.FLIP and a.fx.ejected!=null,"Capotagem")
	for i in 200:
		if a.mode==a.FLIP: a.flip_tick(D)
	check(a.mode==a.FREE and a.speed==0. and a.fallen==null,"Recuperação")
	a.gear=6
	a.speed=245.
	for i in 16: a.ride_step(D)
	check(b.danger,"Aviso de queda")
	a.demo_rear=true
	a.demo_steer=1.
	for i in 23: a.ride_step(D)
	check(b.skid>.9 and not b.danger and a.mode==a.FREE,"Slide evita capotagem")
	a.demo_brake=false
	a.demo_rear=false
	a.demo_steer=0.
	a.ride()
	# Piloto de teste externo. Injeta apenas guidão, acelerador e câmbio.
	var peak=0.
	a.demo_shift=false
	for i in 7500:
		if a.gear<4 and a.speed>=a.LIMIT[a.gear]*.9: a.shift_up()
		var v=maxf(4.,a.speed)
		var delta=angle_difference(a.heading,t.yaw(a.progress+v*.33))
		var error=-delta-a.lateral*.009+.13*b.yaw_rate(a.speed,a.steering,a.lean)
		if i%5==0: a.demo_steer=sign(error) if absf(error)>.018 else 0.
		a.ride_step(D)
		peak=maxf(peak,absf(a.lateral))
		if a.mode!=a.FREE or a.circuit_lap>1: break
	print("Volta ",a.circuit_lap," deslocamento máximo ",peak," m")
	check(a.circuit_lap==2 and peak<14.82,"Volta sem contato nas muretas")
	a.ride()
	a.gear=6
	a.speed=247.
	a.demo_steer=1.
	for i in 60: a.ride_step(D)
	check(a.mode==a.FREE and a.brake.lean_risk>0.,"Curva de um segundo a cerca de 900 km/h sem queda")
	a.demo_steer=0.
	a.ride_step(D)
	check(a.mode==a.FREE and a.brake.lean_risk==0.,"Risco zerado ao soltar A/D")
	a.ride()
	a.gear=6
	a.speed=247.
	a.demo_steer=1.
	for i in 135:
		if a.mode==a.FREE: a.ride_step(D)
	check(a.mode==a.FLIP and a.brake.scraped,"Pedaleira em contato prolongado")
	check(a.fx.wrecks.size()==1 and a.fx.joints.size()==11,"Nove articulações e dois eixos")
	var torso=a.fx.ejected
	var start=torso.global_position
	var rot=torso.basis
	for i in 63: await physics_frame
	print("Deslocamento ",torso.global_position.distance_to(start)," altura ",torso.global_position.y)
	check(torso.global_position.distance_to(start)>2 and not torso.basis.is_equal_approx(rot) and torso.position.y>0.,"Queda com física Jolt")
	a.demo_steer=0.
	match_test(true,0.,145.,145.,1,"REN VENCEU / ESQUIVA E SLIDE")
	match_test(true,0.,145.,145.,2,"AOI VENCEU / ESQUIVA E SLIDE")
	match_test(true,0.,145.,145.,0,"EMPATE / COLISÃO FRONTAL")
	match_test(true,2.,175.,140.,0,"REN VENCEU / GOLPE DE LANÇA")
	match_test(true,2.,140.,175.,0,"AOI VENCEU / GOLPE DE LANÇA")
	match_test(false,0.,150.,136.,1,"REN VENCEU / ESQUIVA E SLIDE")
	key(KEY_ESCAPE)
	check(a.mode==a.HOME,"Retorno ao menu")
	print("Falhas: ",fail)
	quit(fail)
