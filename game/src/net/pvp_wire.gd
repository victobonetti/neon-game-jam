class_name PvpWire
extends RefCounted
## O que viaja entre cliente e servidor no PvP (ADR-76), fora a foto da moto (BikeSample).
## Controle e acontecimentos vão em texto (JSON, chave "m"); fotos e placar de vida, em bytes.

const VERSION := 1  ## muda quando o protocolo ou as regras mudam: versões diferentes não jogam
const SNAPSHOT := 2  ## primeiro byte do placar de vida
const NICK_MAX := 12
const CODE_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  ## sem 0/O e 1/I
const CODE_SIZE := 4
## Avisos do árbitro repassados aos clientes e quantos dos primeiros argumentos são lutadores
## (cada cliente se vê como 0 e o rival como 1).
const RELAYED := {&"struck": 2, &"collided": 2, &"rammed": 2, &"rearmed": 1, &"shot_hit": 2, &"shot_parried": 2,
	&"slashed": 2, &"slash_parried": 2, &"bullet_cut": 1, &"exploded": 1, &"blasted": 2, &"perk_fired": 0}


static func clean_nick(text: String) -> String:
	var out := ""
	for ch in text.strip_edges().to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or "ÁÀÃÂÉÊÍÓÕÔÚÇ _-".contains(ch):
			out += ch
	return out.left(NICK_MAX).strip_edges()


static func clean_code(text: String) -> String:
	return text.strip_edges().to_upper().replace(" ", "").left(CODE_SIZE)


static func pack(value: Variant) -> Variant:
	if value is Vector3:
		var v: Vector3 = value
		return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]
	if value is EncounterResolver.Result:
		return [pack(value.attacker), pack(value.defender)]
	if value is EncounterResolver.Effect:
		var e: EncounterResolver.Effect = value
		return [e.outcome, snappedf(e.rider_damage, 0.1), snappedf(e.bike_damage, 0.1), snappedf(e.stagger, 0.01), snappedf(e.wobble, 0.01),
				snappedf(e.push, 0.1), snappedf(e.knockback, 0.01), 1 if e.lance_breaks else 0, snappedf(e.speed_keep, 0.01)]
	if value is StringName:
		return str(value)
	if value is float:
		return snappedf(value, 0.001)
	return value


## Um acontecimento [nome, args...] como o jogador `slot` o vê.
static func seen_by(event: Array, slot: int, indices: int) -> Array:
	if slot == 0:
		return event
	var out := event.duplicate()
	for i in range(1, indices + 1):
		out[i] = 1 - int(out[i])
	return out


static func vector(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and (a as Array).size() == 3 else Vector3.ZERO


static func effect(a: Array) -> EncounterResolver.Effect:
	var e := EncounterResolver.Effect.new()
	e.outcome = int(a[0])
	e.rider_damage = a[1]
	e.bike_damage = a[2]
	e.stagger = a[3]
	e.wobble = a[4]
	e.push = a[5]
	e.knockback = a[6]
	e.lance_breaks = int(a[7]) == 1
	e.speed_keep = a[8]
	return e


static func result(a: Array) -> EncounterResolver.Result:
	var r := EncounterResolver.Result.new()
	r.attacker = effect(a[0])
	r.defender = effect(a[1])
	return r


## Vida dos dois na visão de `slot`: [relógio, atraso, (piloto, moto, boost, tanque, bits) × 2].
static func write_snapshot(fighters: Array, clock: float, delay: float, slot: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(SNAPSHOT)
	b.put_float(clock)
	b.put_float(delay)
	for k in 2:
		var f: Object = fighters[k if slot == 0 else 1 - k]
		b.put_float(f.get("rider"))
		b.put_float(f.get("machine"))
		b.put_float(maxf(0.0, float(f.get("boost_until")) - clock))
		b.put_float(f.get("fuel"))
		b.put_u8((1 if (f.get("lance") as LanceState).broken else 0) | (2 if f.call("burning", clock) else 0))
	return b.data_array


static func read_snapshot(data: PackedByteArray) -> Dictionary:
	if data.size() != 43 or data[0] != SNAPSHOT:
		return {}
	var b := StreamPeerBuffer.new()
	b.data_array = data
	b.seek(1)
	var out := {"clock": b.get_float(), "delay": b.get_float(), "fighters": []}
	for k in 2:
		var f := {"rider": b.get_float(), "machine": b.get_float(), "boost": b.get_float(), "fuel": b.get_float()}
		var bits := b.get_u8()
		f["broken"] = bits & 1 != 0
		f["burning"] = bits & 2 != 0
		out.fighters.append(f)
	return out
