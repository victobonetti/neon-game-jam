extends RefCounted
const LIM=[0.,27.,55.,92.,136.,183.,250.]
const GREEN=.80
const END=.96
var health=100
var stalled=false
var wait=0.
var cut=0.
const PULSE=.46
var surge=0.
var kick=0.
var reverse=0.
var throttle=0.
func backing(dt,v,request,gas,braking):
	var engage=request and not stalled and not gas and not braking and v<=.01
	reverse=move_toward(reverse,4.2 if engage else 0.,dt*(3.9 if engage else 14.))
	return reverse>0.

var feedback=""
var display=0.
var retarding=false
func reset(repair=false):
	reverse=0.
	kick=0.
	throttle=0.
	if repair:
		health=100
		stalled=false
	wait=0.
	cut=0.
	surge=0.
	display=0.
	feedback=""
	retarding=false
func say(msg,duration=.82):
	feedback=msg
	display=duration
func start():
	if not stalled: return
	stalled=false
	throttle=0.
	wait=.28
	say("MOTOR LIGADO")
func perfect(v,g):
	return g<6 and not stalled and v/LIM[g]>=GREEN and v/LIM[g]<=END
func up(v,g):
	if reverse>0. or stalled or wait>0. or g>=6: return g
	var ratio=v/LIM[g]
	wait=.33
	if g==1 and ratio<.64:
		stalled=true
		surge=0.
		cut=0.
		return 1
	if g>1 and ratio<.72:
		health=maxi(0,health-12)
		surge=PULSE
		wait=.59
		cut=.045
		say("TRANCO   /   MOTOR %d%%"%health,1.1)
	elif perfect(v,g):
		cut=.025
		say("TROCA PERFEITA")
	else:
		cut=.135
		say("TROCA TARDIA" if ratio>END else "MARCHA ENGATADA",.47)
	return g+1
func down(v,g):
	while g>1 and v<LIM[g-1]*.56 and wait<=0.:
		g-=1
		cut=.22
		surge=0.
	return g
func force(dt,v,g,gas,braking,thrust):
	wait=maxf(0.,wait-dt)
	display=maxf(0.,display-dt)
	retarding=false
	kick=0.
	throttle=move_toward(throttle,1. if gas and not braking and not stalled else 0.,dt*(1.8 if gas else 6.))
	var drag=(3.5+(7-g)*1.6)*clampf(v/LIM[g],0.,1.)*smoothstep(0.,3.,v)
	if stalled:
		return minf(thrust,-5.-drag) if braking else -5.-drag
	var clutch=cut>0.
	cut=maxf(0.,cut-dt)
	if braking:
		surge=0.
		return thrust-drag*.45
	if clutch or not gas:
		if not gas: surge=0.
		retarding=v>1.
		return -drag*(1.85 if clutch else 1.)-.000135*v*v-1.8
	var push=0.
	if surge>0.:
		var phase=1.-surge/PULSE
		kick=pow(sin(PI*phase),2.)
		push=kick*84.
		surge=maxf(0.,surge-dt)
	return thrust*throttle*(.43+.0057*health)+push
func top(g):
	return LIM[g]*(1. if g<6 else .68+.0032*health)

