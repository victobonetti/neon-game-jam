class_name BikeSample
extends RefCounted
## Uma foto da moto de um jogador num instante do relógio da partida (ADR-76): o que o cliente
## manda ao servidor 60 vezes por segundo e o servidor repassa ao rival. Leva o movimento, os
## comandos (para prever o próximo instante), a pose da arma e os tiros dados desde a última foto.
## Formato binário fixo, little-endian; o servidor nunca confia no que chega (`read` confere tudo).

const TYPE := 1
const EVENTS: Array[StringName] = [&"launch", &"land", &"hard_land", &"crooked_land", &"smash", &"fall", &"respawn", &"field_in"]
enum Shot { GUN, GUN_TWIN, MACHINE_GUN, ROCKET, WAVE, SHOTGUN, SHOTGUN_AIR, NUKE, SHIELD, FLASH, BOLT, DRONE }  ## NUKE: `origin` é o alvo no chão
const MAX_SHOTS := 12
const HEAD_BYTES := 138
const SHOT_BYTES := 30
const FLAG_BACK := 1
const FLAG_ATTACK := 2
const FLAG_SHIELD := 4
const FLAG_FREE := 8
const FLAG_FLAME := 16
const FLAG_WALL := 32
const FLAG_ICE := 64
const FLAG_LOCK := 128

var t := 0.0
var mode := BikeSim.Mode.TRACK
var weapon := WeaponCatalog.LANCE
var direction := 1
var attack := false
var shield := false
var free_aim := false
var flame := false
var hit_wall := false
var iced := false
var events := 0  ## bits de EVENTS
var swings := 0  ## contadores (0–255): sobem a cada golpe e estocada
var thrusts := 0
var swing_charge := 0.0
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var steering := 0.0
var slide := 0.0
var s := 0.0
var x := 0.0
var speed := 0.0
var heading := 0.0
var roll := 0.0  ## inclinação já com o balanço dos impactos
var lateral := 0.0
var stagger := 0.0
var yaw := 0.0
var ghost := 0.0
var fall_time := 0.0
var pos := Vector3.ZERO  ## no platô, no ar ou caindo
var vel := Vector3.ZERO  ## no ar
var free_dir := Vector3.FORWARD
var aim_dir := Vector3.FORWARD  ## mundo: para onde a arma de fogo aponta (visual)
var body := Vector3.FORWARD  ## mundo: para onde o corpo do piloto está (ADR-182)
var nose := 0.0  ## a moto em relação à mira (ADR-184)
var aim_locked := false
var dodge := 0.0  ## s que faltam da esquiva
var assist_yaw := 0.0
var aim_pitch := 0.0
var magnet := 0.0
var shots: Array[Dictionary] = []  ## {kind, t, origin, dir, power (carga da besta, 0 a 1)}


func capture_sim(sim: BikeSim) -> void:
	mode = sim.mode as BikeSim.Mode
	direction = sim.direction
	hit_wall = sim.hit_wall
	iced = sim.grip < 1.0
	s = sim.s
	x = sim.x
	speed = sim.speed
	heading = sim.heading
	roll = sim.lean + sim.wobble_angle()
	lateral = sim.lateral_velocity
	stagger = sim.stagger
	steering = sim.steering
	slide = sim.slide
	body = sim.visual_forward()
	nose = sim.nose if sim.hover else 0.0
	dodge = sim.dodge
	yaw = sim.yaw
	ghost = sim.ghost
	fall_time = sim.fall_time
	pos = sim.field_pos if sim.mode == BikeSim.Mode.FIELD else sim.air_pos
	vel = sim.air_vel


## Põe a foto numa simulação (o espelho do rival, no servidor e no outro cliente).
func apply_sim(sim: BikeSim) -> void:
	sim.mode = mode
	sim.direction = direction
	sim.hit_wall = hit_wall
	sim.grip = 0.8 if iced else 1.0
	sim.s = s
	sim.x = x
	sim.speed = speed
	sim.heading = heading
	sim.lean = roll
	sim.wobble = 0.0
	sim.lateral_velocity = lateral
	sim.stagger = stagger
	sim.steering = steering
	sim.slide = slide
	sim.aim = body
	sim.nose = nose
	sim.dodge = dodge
	sim.yaw = yaw
	sim.ghost = ghost
	sim.fall_time = fall_time
	if mode == BikeSim.Mode.FIELD:
		sim.field_pos = pos
	elif mode != BikeSim.Mode.TRACK:
		sim.air_pos = pos
		sim.air_vel = vel
		if mode == BikeSim.Mode.FALLEN:
			sim.fall_point = pos


func intent() -> BikeIntent:
	return BikeIntent.new(throttle, brake, steer)


func world_position(track: RingTrack) -> Vector3:
	return track.to_world(s, x) if mode == BikeSim.Mode.TRACK else pos


func event_names() -> Array[StringName]:
	var out: Array[StringName] = []
	for i in EVENTS.size():
		if events & (1 << i):
			out.append(EVENTS[i])
	return out


static func event_bits(names: Array[StringName]) -> int:
	var bits := 0
	for n in names:
		var i := EVENTS.find(n)
		if i >= 0:
			bits |= 1 << i
	return bits


func write() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(TYPE)
	b.put_u8((FLAG_BACK if direction < 0 else 0) | (FLAG_ATTACK if attack else 0) | (FLAG_SHIELD if shield else 0)
			| (FLAG_FREE if free_aim else 0) | (FLAG_FLAME if flame else 0) | (FLAG_WALL if hit_wall else 0) | (FLAG_ICE if iced else 0) | (FLAG_LOCK if aim_locked else 0))
	b.put_u8(mode)
	b.put_u8(maxi(0, WeaponCatalog.DATA.keys().find(weapon)))
	b.put_u8(events)
	b.put_u8(swings & 255)
	b.put_u8(thrusts & 255)
	b.put_u8(int(clampf(swing_charge, 0.0, 1.0) * 255.0))
	for v: float in [throttle, brake, steer, steering, slide]:
		b.put_8(int(clampf(v, -1.0, 1.0) * 127.0))
	for v: float in [t, s, x, speed, heading, roll, lateral, stagger, yaw, ghost, fall_time]:
		b.put_float(v)
	for v: Vector3 in [pos, vel, free_dir, aim_dir, body]:
		_put_vector(b, v)
	for v: float in [assist_yaw, aim_pitch, magnet, dodge, nose]:
		b.put_float(v)
	b.put_u8(mini(shots.size(), MAX_SHOTS))
	for i in mini(shots.size(), MAX_SHOTS):
		var shot := shots[i]
		b.put_u8(shot.kind)
		b.put_float(shot.t)
		_put_vector(b, shot.origin)
		_put_vector(b, shot.dir)
		b.put_u8(int(clampf(float(shot.get("power", 1.0)), 0.0, 1.0) * 255.0))
	return b.data_array


## null se os bytes não são uma foto válida (tamanho, número infinito, enum fora da faixa).
static func read(data: PackedByteArray) -> BikeSample:
	if data.size() < HEAD_BYTES or data[0] != TYPE:
		return null
	var count := data[HEAD_BYTES - 1]
	if count > MAX_SHOTS or data.size() != HEAD_BYTES + count * SHOT_BYTES:
		return null
	var b := StreamPeerBuffer.new()
	b.data_array = data
	b.seek(1)
	var o := BikeSample.new()
	var flags := b.get_u8()
	o.direction = -1 if flags & FLAG_BACK else 1
	o.attack = flags & FLAG_ATTACK != 0
	o.shield = flags & FLAG_SHIELD != 0
	o.free_aim = flags & FLAG_FREE != 0
	o.flame = flags & FLAG_FLAME != 0
	o.hit_wall = flags & FLAG_WALL != 0
	o.iced = flags & FLAG_ICE != 0
	o.aim_locked = flags & FLAG_LOCK != 0
	var m := b.get_u8()
	var w := b.get_u8()
	if m > BikeSim.Mode.FALLEN or w >= WeaponCatalog.DATA.size():
		return null
	o.mode = m as BikeSim.Mode
	o.weapon = WeaponCatalog.DATA.keys()[w]
	o.events = b.get_u8()
	o.swings = b.get_u8()
	o.thrusts = b.get_u8()
	o.swing_charge = b.get_u8() / 255.0
	o.throttle = clampf(b.get_8() / 127.0, 0.0, 1.0)
	o.brake = clampf(b.get_8() / 127.0, 0.0, 1.0)
	o.steer = clampf(b.get_8() / 127.0, -1.0, 1.0)
	o.steering = clampf(b.get_8() / 127.0, -1.0, 1.0)
	o.slide = clampf(b.get_8() / 127.0, 0.0, 1.0)
	var f := PackedFloat32Array()
	for i in 11:
		f.append(b.get_float())
	o.pos = _get_vector(b)
	o.vel = _get_vector(b)
	o.free_dir = _get_vector(b)
	o.aim_dir = _get_vector(b)
	o.body = _get_vector(b)
	for i in 5:
		f.append(b.get_float())
	for v in f:
		if not is_finite(v):
			return null
	if not (o.pos.is_finite() and o.vel.is_finite() and o.free_dir.is_finite() and o.aim_dir.is_finite() and o.body.is_finite()):
		return null
	if o.free_dir.length() < 0.5 or o.aim_dir.length() < 0.5 or o.body.length() < 0.5:
		return null
	o.free_dir = o.free_dir.normalized()
	o.aim_dir = o.aim_dir.normalized()
	o.body = o.body.normalized()
	o.t = f[0]
	o.s = f[1]
	o.x = f[2]
	o.speed = maxf(0.0, f[3])
	o.heading = clampf(f[4], -PI, PI)
	o.roll = clampf(f[5], -1.6, 1.6)
	o.lateral = clampf(f[6], -60.0, 60.0)
	o.stagger = clampf(f[7], 0.0, 5.0)
	o.yaw = clampf(f[8], -PI, PI)
	o.ghost = clampf(f[9], 0.0, BikeSim.RESPAWN_GHOST)
	o.fall_time = clampf(f[10], 0.0, 10.0)
	o.assist_yaw = clampf(f[11], -0.6, 0.6)
	o.aim_pitch = clampf(f[12], -0.6, 0.6)
	o.magnet = clampf(f[13], 0.0, 1.5)
	o.dodge = clampf(f[14], 0.0, 1.0)
	o.nose = wrapf(f[15], -PI, PI)
	b.seek(HEAD_BYTES)
	for i in count:
		var kind := b.get_u8()
		var at := b.get_float()
		var origin := _get_vector(b)
		var dir := _get_vector(b)
		var power := b.get_u8() / 255.0
		if kind > Shot.DRONE or not is_finite(at) or not origin.is_finite() or not dir.is_finite() or dir.length() < 0.5:
			return null
		o.shots.append({"kind": kind, "t": at, "origin": origin, "dir": dir.normalized(), "power": power})
	return o


static func _put_vector(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_float(v.x)
	b.put_float(v.y)
	b.put_float(v.z)


static func _get_vector(b: StreamPeerBuffer) -> Vector3:
	var a := b.get_float()
	var c := b.get_float()
	return Vector3(a, c, b.get_float())
