extends Node3D
var count=0
var pace=72
var riders=[]
var info=""
var delay=0.
var hits=0
var a
var traffic=Node3D.new()
var course
func setup(game):
	a=game
	course=a.track
	add_child(traffic)
func start(free):
	info=""
	hits=0
	delay=0
	traffic.visible=free
	if free:
		for npc in riders: npc.node.queue_free()
		riders.clear()
		fill()
func fill():
	while riders.size()>count:
		riders.pop_back().node.queue_free()
	while riders.size()<count:
		var i=riders.size()
		var b=(a.rival if i%2==0 else a.player).duplicate()
		traffic.add_child(b)
		b.get_node("Lanca").hide()
		b.get_node("Elmo").show()
		b.get_node("Corpo").show()
		for m in b.find_children("*","GeometryInstance3D",true,false):
			m.layers=1
			m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s=fposmod(a.progress+39.+(i*1683. if i%2==0 else (i-1)*1683.+67.),course.length)
		var lane=[-5.1,10.6,-10.6,5.1][i%4]
		riders.append({"node":b,"s":s,"x":lane,"lane":lane,"factor":.84+.077*(i%5),"cool":0.})
func adjust(n,v):
	count=clampi(count+n,0,24)
	pace=clampi(pace+v,30,150)
	if a.free_mode: fill()
	persist()
func persist():
	if a.auto_demo: return
	var cfg=ConfigFile.new()
	cfg.set_value("npc","count",count)
	cfg.set_value("npc","kmh",pace)
	cfg.save("user://trafego04.cfg")
func load_config():
	var cfg=ConfigFile.new()
	if cfg.load("user://trafego04.cfg")==OK:
		count=clampi(cfg.get_value("npc","count",0),0,24)
		pace=clampi(cfg.get_value("npc","kmh",72),30,150)
func tick(dt):
	if not a.free_mode: return
	var pos=a.progress
	var x=a.lateral
	delay=maxf(0.,delay-dt)
	if delay<=0: info=""
	for npc in riders:
		var velocity=pace*npc.factor/3.6
		npc.s=fposmod(npc.s+velocity*dt,course.length)
		var distance=wrapf(npc.s-pos,-course.length*.5,course.length*.5)
		npc.cool=maxf(0,npc.cool-dt)
		var b=npc.node
		b.visible=absf(distance)<235.
		if not b.visible: continue
		var goal=npc.lane
		npc.x=move_toward(npc.x,goal,dt*3.)
		b.position=course.loc(npc.s,npc.x,0)
		var angle=course.yaw(npc.s)
		var roll=clampf(angle_difference(angle,course.yaw(npc.s+10))*velocity*.12,-.47,.47)
		b.rotation=Vector3(0,angle,roll)
		for wheel in ["Frente","Tras"]: b.get_node(wheel).rotation.x-=velocity*dt/.476
		if dt>0 and absf(distance)<2.62 and absf(x-npc.x)<1.16 and npc.cool==0:
			npc.cool=1.6
			a.speed*=.68
			a.shake=.09
			a.fx.play("hit",.72)
			hits+=1
			delay=.9
			info="CONTATO    /    TRÂNSITO"

