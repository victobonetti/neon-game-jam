extends SceneTree
var a
var fail=0
func _initialize():
	call_deferred("test")
func check(ok,title):
	print("OK " if ok else "FALHOU ",title)
	if not ok: fail+=1
func approach():
	if a.mode==a.READY: a.accept()
	for i in 4400:
		if a.distance<12.0 or a.mode!=a.LIVE: break
		a.drive(1.0/60)
func contact():
	for i in 120:
		if a.mode!=a.LIVE: break
		if a.auto_swing and a.guard<=0: a.auto_aim()
		a.drive(1.0/60)
func test():
	a=load("res://arena.tscn").instantiate()
	root.add_child(a)
	a.auto_demo=true
	a.demo_shift=true
	a.set_physics_process(false)
	a.accept()
	approach()
	a.parry()
	contact()
	check(a.ps==100 and a.es<a.max_es,"Parry e contra-ataque")
	a.finish_pass()
	a.demo_fear=true
	approach()
	check(a.fear and a.energy==70,"Custo da pressão")
	a.redirect()
	check(a.dash_used and a.energy==45,"Hack de vetor")
	a.demo_fear=true
	check(a.fear and a.energy==45,"Intimidação")
	a.auto_swing=true
	contact()
	check(a.ps==100 and a.es<a.max_es,"Crítico direto")
	a.new_run()
	a.auto_swing=false
	a.demo_fear=false
	for i in 15:
		approach()
		contact()
		a.finish_pass()
		if a.mode==a.LOST: break
	check(a.mode==a.LOST and (a.ps==0 or a.bike_hp==0) and a.fallen==a.player,"Queda e derrota")
	a.accept()
	check(a.ps==100 and a.es>0 and a.upgrades.is_empty() and a.stage==0,"Reinício")
	a.auto_swing=true
	a.demo_fear=true
	for i in 30:
		approach()
		a.demo_fear=true
		contact()
		a.finish_pass()
		if a.mode==a.LOOT:
			check(a.choices.size()==3 and a.choices[0]!=a.choices[1],"Sorteio de melhorias")
			a.choose(0)
		if a.mode==a.WON or a.mode==a.LOST: break
	check(a.mode==a.WON and a.wins==4 and a.upgrades.size()==3,"Vitória contra os quatro rivais")
	a.new_run()
	a.demo_fear=false
	a.auto_swing=true
	a.aim=Vector2(.31,-.14)
	approach()
	for i in 300:
		if a.mode!=a.LIVE: break
		a.drive(1./60)
	check(a.es==a.max_es and a.enemy_hp<100,"Mira baixa atinge a moto")
	a.new_run()
	a.aim=Vector2(.27,.074)
	approach()
	for i in 300:
		if a.mode!=a.LIVE: break
		a.drive(1./60)
	check(a.es<a.max_es and a.enemy_hp==100,"Assistência sem mira automática de teste")
	a.new_run()
	a.accept()
	a.distance=230.
	a.player.position.x=5.
	a.speed=140.
	for i in 60: a.intimidate(.016,true)
	check(not a.fear and a.pressure==0,"Sem pressão longe do centro")
	print("Falhas: ",fail)
	quit(fail)
