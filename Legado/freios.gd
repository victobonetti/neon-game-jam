extends RefCounted
const LIMIAR=300.0/3.6
const SLIDE=180.0/3.6
var wet=true
var front=false
var rear=false
var skid=0.
var sign_x=1.
var timer=0.
var locked=false
var balance=0.
var danger=false
var pitch=0.
var lateral=0.
var front_spin=0.
var rear_spin=0.
var grace=0.
var lean=0.
var crash=false
var scraped=false
const LEAN_LIMIT=50.*PI/180.
var lean_risk=0.
var drift_time=0.

func ground(dt,v,bank,axis):
	# Só conta a inclinação extrema mantida. Soltar a tecla já é uma
	# correção, mesmo enquanto a animação ainda volta à vertical.
	if v<110. or absf(bank)<=LEAN_LIMIT or bank*axis>=0. or grace>0. or skid>=.04:
		lean_risk=0.
		return
	lean_risk=minf(1.,lean_risk+dt/(.85 if wet else 1.))
	if lean_risk>=.999999:
		scraped=true
		crash=true

func clear():
	scraped=false
	lean_risk=0.
	front=false
	rear=false
	skid=0.
	timer=0.
	locked=false
	balance=0.
	danger=false
	pitch=0.
	lateral=0.
	grace=0.
	lean=0.
	crash=false
	drift_time=0.
func window():
	return .56 if wet else .76
func step(dt,v,gas,front_key,rear_key,axis,gear):
	front=front_key
	rear=rear_key
	if not rear: locked=false
	if rear and not locked and absf(axis)>.08 and v>=SLIDE and timer<=0:
		sign_x=sign(axis)
		timer=1.31 if wet else 1.12
		locked=true
		grace=timer+.33
		drift_time=0.
	var active=timer>0
	timer=maxf(0.,timer-dt)
	grace=maxf(0.,grace-dt)
	if active: drift_time+=dt
	skid=move_toward(skid,1. if timer>.31 and v>6. else 0.,dt*(4.3 if timer>.31 and v>6. else 3.3))
	if (front or rear) and not locked and grace<=0 and v>=LIMIAR: danger=true
	if not (front or rear) or active or grace>0. or v<16.:
		danger=false
		balance=0.
	if danger:
		balance+=dt*(1. if front else .73)/window()
		if balance>=1.: crash=true
	var speed_ratio=clampf(v/250.,0,1)
	var drive=(19.6-gear*.38 if gas else -3.3)-.000135*v*v
	var grip=.72 if wet else 1.
	if front or rear or active:
		var force=((39. if front else 0.)+(16. if rear else 0.))*grip
		if active: force=maxf(force,64.*grip)
		drive=-force*(1.-.32*speed_ratio)-.00011*v*v
	var load=clampf(v/10.,0.,1.)
	var target=load*((.066+.19*balance) if front else (-.018 if rear else 0.))
	pitch=lerpf(pitch,target,1.-exp(-dt*12))
	var slip=axis*speed_ratio*(.86 if wet else .23)
	if rear: slip*=1.64
	if active: slip=sign_x*(1. if wet else .6)
	lateral=lerpf(lateral,slip,1.-exp(-dt*(3.2 if wet else 8.2)))
	front_spin=fposmod(front_spin-v*dt/.476*(.59 if front else 1.),TAU)
	rear_spin=fposmod(rear_spin-v*dt/.476*(.06 if rear or active else 1.),TAU)
	return drive

# Velocidades em m/s. O raio mínimo cresce com a velocidade.
func pace(v):
	return clampf(v/250.,0.,1.)

func bank_max(v):
	return smoothstep(0.,3.,v)*(.043+.91*pow(pace(v),.68))

func bar_max(v):
	return .021+.59/(1.+pow(v/17.,1.69))

func yaw_rate(v,input,bank):
	var turn=lerpf(1.63,.295,pow(pace(v),.52))
	var fraction=bank/maxf(.01,bank_max(v))
	var request=lerpf(-input,fraction,smoothstep(4.,46.,v))
	return request*minf(v*tan(.611)/2.12,turn)*(1.-.49*skid)

func lateral_limit(v):
	return minf(v*.78,lerpf(17.,5.1,pow(pace(v),.62)))

func control(v):
	if not front: return 1.
	return 1.-smoothstep(4.,76.,v)*(.42 if wet else .26)

func pose(b,bank,forward_yaw,clock,accel,handle,v):
	var sk=skid*sign_x
	var lean_angle=lerpf(bank,-sign_x*.48,skid)
	var yaw=forward_yaw-sk*1.32
	b.rotation=Vector3(0,yaw,lean_angle)
	var lift=clampf(-accel*.0014,-.044,0.)
	var pivot=b.get_node("Moto")
	pivot.rotation.x=lift-pitch*.66
	pivot.position.y=-lift*.94-pitch*.66
	var body=b.get_node("Corpo")
	body.rotation.z=bank*.135+sk*.32
	body.rotation.x=-pitch*.44
	body.position=Vector3(bank*.124+sk*.25,-lift-pitch*.69,-pitch*.34)
	var head=b.get_node("Elmo")
	head.position=Vector3(-bank*.105+sk*.25,-lift-pitch*.68,-.065*clampf(v/73.,0.,1.)-pitch*.8)
	head.rotation.y=sk*1.08
	head.rotation.z=sk*.32
	var neck=Vector3(0,1.84,-.29)
	head.position+=body.basis*neck-head.basis*neck+Vector3(bank*.23,0,pitch*.7)
	head.get_node("Cabelo").rotation.x=sin(clock*22.)*minf(.029,v*.00038)
	body.get_node("Lenco").rotation.x=sin(clock*13.)*.16-.55*(1.-smoothstep(0.,17.,v))
	body.get_node("Lenco").rotation.y=sin(clock*7.)*.21+sk*.54
	for d in [-1,1]:
		var leg=body.get_node("BotaE" if d<0 else "BotaD")
		leg.rotation.x=skid*1.51 if d==int(sign_x) else 0.
		leg.rotation.z=sk*.83 if d==int(sign_x) else 0.
	b.get_node("Frente").rotation=Vector3(front_spin,handle+sk*.69,0)
	b.get_node("Tras").rotation.x=rear_spin
	return yaw
