class_name FloatPilot
extends RefCounted
## Como um bot anda com a moto sem rodas (ADR-182): a mesma física e os mesmos comandos de quem joga. O cérebro
## diz para onde quer ir (`go`) e para onde olhar (`face`); `fly` vira a mira aos poucos e traduz isso em WASD.
##
## `duel` é a luta: INVESTE com a mira em você, CRUZA e já se vira, CONTORNA de lado à distância da arma dele, e
## investe de novo. Longe ou sem ver você, segue a pista pelo lado mais curto. Tudo em coordenadas da pista
## (metros à frente, metros de lado), para as curvas não enganarem.

enum Act { CHARGE, PASS, ORBIT }

const TURN := 3.4  ## rad/s com que ele vira a mira
const NEAR := 75.0  ## m: daqui para perto é duelo; além, viagem
const CROSS := 6.0  ## m: cruzou
const ALIGN := 32.0  ## m
const EDGE := 1.5  ## m da beira que ele não passa
const AHEAD := 1.3  ## × o tempo que a moto leva para obedecer: antecipação na beira
const ORBIT_RANGE := 19.0  ## m, sem arma de tiro
const GUN_ORBIT := 30.0
const RUN_UP := 24.0  ## m: mais perto que isso não dá embalo para investir
const CHANGE := 1.5  ## s a menos pelo outro lado para ele mudar de ideia na viagem

var act := Act.CHARGE
var go := Vector3.ZERO  ## mundo: rumo × fração da velocidade máxima
var face := Vector3.ZERO  ## mundo; zero = para onde anda
var way := 0  ## sentido da viagem
var side := 1.0  ## lado em que contorna
var left := 0.0  ## s até mudar de ideia
var _way_rest := 0.0  ## s até poder mudar de ideia de novo
var _run := Vector2.ZERO


func reset() -> void:
	go = Vector3.ZERO
	face = Vector3.ZERO


## Direção na pista (metros à frente em +s, metros em +x) → mundo.
static func world(me: BikeSim, v: Vector2) -> Vector3:
	return me.track.tangent(me.s) * v.x + me.track.side_at(me.s, me.x) * v.y


## O mesmo, para o rumo: conta que a moto leva `1 / hover_rate` s para obedecer, e já mira na curva de lá na frente.
static func _steer(me: BikeSim, v: Vector2) -> Vector3:
	var s := me.track.wrap_s(me.s + me.course().x / me.stats.hover_rate)
	return me.track.tangent(s) * v.x + me.track.side_at(s, me.x) * v.y


static func right(n: Vector2) -> Vector2:
	return Vector2(-n.y, n.x)


## Leva a moto: gira a mira até `face` e põe em `intent` o WASD que dá em `go`.
func fly(me: BikeSim, intent: BikeIntent, dt: float) -> void:
	var up := me.surface_up()
	var push := go * (0.0 if intent.brake > 0.0 else intent.throttle)
	var look := face if face != Vector3.ZERO else go
	look -= up * look.dot(up)
	if look.length() > 0.01:
		me.turn_aim(clampf(me.aim.signed_angle_to(look.normalized(), up), -TURN * dt, TURN * dt))
	var y := push.dot(me.aim)
	var stick := Vector2(push.dot(me.aim.cross(up)) / me.stats.hover_side, y if y > 0.0 else y / me.stats.hover_back).limit_length(1.0)
	intent.steer = stick.x
	intent.throttle = maxf(0.0, stick.y)
	intent.brake = maxf(0.0, -stick.y)


## Segue a pista no sentido `along`, a caminho da lateral `goal_x`.
func travel(me: BikeSim, along: int, goal_x: float) -> void:
	var limit := me.track.half_width - EDGE
	var drift := clampf((clampf(goal_x, 2.5 - limit, maxf(limit, goal_x)) - me.x) * 0.09, -0.6, 0.6)
	go = _steer(me, Vector2(along, drift)).normalized()
	face = Vector3.ZERO


## Fica no ponto a `off` (m, na pista) do alvo, andando junto com ele e de olho nele.
func shadow(me: BikeSim, target: BikeSim, off: Vector2, rush: float = 1.0) -> void:
	var gap := me.gap_to(target)
	var want := target.course() + (gap + off) * 2.2
	go = world(me, _inside(me, want / me.stats.max_speed)).limit_length(rush)
	face = world(me, gap)


## Tira do rumo o que leva para fora da pista.
func _inside(me: BikeSim, v: Vector2) -> Vector2:
	var there := me.x + me.course().y * AHEAD / me.stats.hover_rate
	var limit := me.track.half_width - EDGE
	if absf(there) > limit and v.y * there > 0.0:
		v.y = -signf(there) * 0.25
	return v


func duel(b: RivalBrain, dt: float) -> void:
	var me := b.me
	var target := b.target
	var gap := me.gap_to(target)
	var far := gap.length()
	left -= dt
	_way_rest -= dt
	if b.pull != 0:  # a zona chama: vai por ali, de olho em quem estiver perto
		travel(me, b.pull, clampf(target.x, -4.0, 4.0))
		if far < NEAR:
			face = world(me, gap)
		return
	if far > NEAR or target.is_off_track() or me.track.blocks(me.world_position() + me.surface_up() * 1.3, target.world_position() + target.surface_up() * 1.3):
		_travel_to(b, gap)
		return
	way = 0
	var n := gap / maxf(far, 0.01)
	match act:
		Act.CHARGE:
			_charge(b, gap, far, n)
		Act.PASS:
			go = world(me, _inside(me, _run))
			face = world(me, _run if gap.dot(_run) > -1.0 else gap)
			if left <= 0.0:
				_next(b, far)
		Act.ORBIT:
			_orbit(b, far, n)


func _travel_to(b: RivalBrain, gap: Vector2) -> void:
	var me := b.me
	# O lado por onde o encontro chega antes: quem foge no máximo só se pega dando a volta por trás da pista.
	var length := me.track.length()
	var pace := b.target.course().x
	var top := me.stats.max_speed
	var times := [0.0, 0.0]
	for k in 2:
		var dir := 1 if k == 0 else -1
		times[k] = fposmod(gap.x * dir, length) / maxf(top - pace * dir, 4.0)
	var best := 1 if times[0] <= times[1] else -1
	if way == 0 or _way_rest <= 0.0 and best != way and absf(times[0] - times[1]) > CHANGE:
		way = best
		_way_rest = 5.0
	act = Act.CHARGE
	b.release()
	if b._lane_goal != null:  # vai saltar: a faixa da junção, no sentido em que já vai
		travel(me, me.direction, me.x)
		go = _steer(me, Vector2(me.direction, clampf((float(b._lane_goal) - me.x) * 0.09, -0.6, 0.6))).normalized()
		return
	travel(me, way, float(b.seek_x) if b.seek_x != null else b.clear_of_fire(0.0 if b.target.is_off_track() else b.target.x))


func _charge(b: RivalBrain, gap: Vector2, far: float, n: Vector2) -> void:
	var me := b.me
	var pass_by := b.rules.ideal_distance if is_nan(b.pass_distance) else b.pass_distance
	var meet := minf(far / maxf(b.closing(), 12.0), 0.7)
	var goal := gap + b.target.course() * meet + right(n) * (pass_by + b._line_offset)
	_run = _inside(me, goal.normalized())
	go = world(me, _run)
	face = world(me, gap if far > ALIGN else _run)  # na reta final, a lança aponta para onde ele vai e você passa à esquerda
	if far < CROSS or b.closing() < -4.0 and far < 16.0:
		act = Act.PASS
		left = b.rng.randf_range(0.35, 0.7)


## Cruzou, ou cansou de contornar: o que vem agora.
func _next(b: RivalBrain, far: float) -> void:
	b.release()
	if act == Act.ORBIT and far > RUN_UP * 0.8:
		act = Act.CHARGE
		return
	if act == Act.PASS and far > RUN_UP and b.rng.randf() < 0.3 * b.read_chance:
		act = Act.CHARGE
		return
	act = Act.ORBIT
	side = 1.0 if b.rng.randf() < 0.5 else -1.0
	left = b.rng.randf_range(3.0, 5.4) * lerpf(1.35, 0.75, b.read_chance)  # quem lê melhor volta antes


func target_comes(b: RivalBrain, n: Vector2) -> bool:
	return -b.target.course().dot(n) > 12.0


func _orbit(b: RivalBrain, far: float, n: Vector2) -> void:
	var me := b.me
	var reach := ORBIT_RANGE
	if b.armed():
		reach = clampf(GUN_ORBIT, b.gun_reach.x + 4.0, maxf(b.gun_reach.x + 5.0, b.gun_reach.y - 8.0)) if b.gun_reach != Vector2.ZERO else GUN_ORBIT
	reach = maxf(reach, RUN_UP)
	var around := right(n) * side
	var there := me.x + me.course().y * AHEAD / me.stats.hover_rate
	if absf(there) > me.track.half_width - EDGE - 1.0 and around.y * there > 0.0:
		side = -side
		around = -around
	go = world(me, _inside(me, (around + n * clampf((far - reach) / 9.0, -1.0, 1.0)).limit_length(1.0)))
	face = world(me, n)
	if left < 1.6 and far < 45.0 and b.closing() > 14.0 and target_comes(b, n):  # você vem para cima: aceita o encontro
		b.release()
		act = Act.CHARGE
		return
	if left <= 0.0:
		_next(b, far)
