class_name PvpWire
extends RefCounted
## O que viaja entre cliente e servidor no PvP (ADR-76), fora a foto da moto (BikeSample).
## Controle e acontecimentos vão em texto (JSON, chave "m"); fotos e placar de vida, em bytes.

const VERSION := 29  ## muda quando o protocolo ou as regras mudam: versões diferentes não jogam
const SNAPSHOT := 2  ## primeiro byte do placar de vida
const RELAY := 3  ## [RELAY, lutador] + foto de outro jogador
const BOT := 4  ## [BOT, lutador, mira, alvo, desvio] + foto de um chefe ou lacaio
const NICK_MAX := 12
const CODE_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  ## sem 0/O e 1/I
const CODE_SIZE := 4
## Avisos do árbitro repassados aos clientes e quantos dos primeiros argumentos são lutadores
## (cada cliente se vê como 0: ver `index_for`).
const RELAYED := {&"struck": 2, &"collided": 2, &"rammed": 2, &"bashed": 2, &"shielded": 2, &"shield_perfect": 2, &"disc_hit": 2, &"slid": 2, &"rearmed": 1, &"shot_hit": 2, &"shot_parried": 2,
	&"slashed": 2, &"slash_parried": 2, &"bullet_cut": 1, &"exploded": 1, &"blasted": 2, &"perk_fired": 0, &"run_over": 1, &"quake_hit": 2, &"quake_parried": 1,
	&"flash_burst": 1, &"hole_opened": 1, &"blinded": 2, &"drone_locked": 1, &"drone_shot": 1, &"drone_struck": 1, &"drone_down": 1}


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


## O lutador `index` do servidor na numeração de quem está no lugar `slot`: ele mesmo é o 0, os
## outros seguem na ordem. Chefes e lacaios vêm depois de todos os jogadores e não mudam.
static func index_for(index: int, slot: int) -> int:
	if index == slot:
		return 0
	return index + 1 if index >= 0 and index < slot else index


## Um acontecimento [nome, args...] como o jogador `slot` o vê.
static func seen_by(event: Array, slot: int, indices: int) -> Array:
	if slot == 0 or indices == 0:
		return event
	var out := event.duplicate()
	for i in range(1, indices + 1):
		out[i] = index_for(int(out[i]), slot)
	return out


## Os jogadores na ordem em que `slot` os vê: ele primeiro.
static func view_order(slot: int, count: int) -> Array:
	var out: Array = [slot]
	for i in count:
		if i != slot:
			out.append(i)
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


const FIGHTER_BYTES := 17
const MAX_FIGHTERS := 24


## Vida de todos na visão de `slot`: [relógio, atraso, quantos, (piloto, moto, boost, tanque, bits) × n].
static func write_snapshot(fighters: Array, clock: float, delay: float, slot: int, players: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(SNAPSHOT)
	b.put_float(clock)
	b.put_float(delay)
	var order := view_order(slot, players)
	order.append_array(range(players, fighters.size()))
	b.put_u8(order.size())
	for k: int in order:
		var f: Object = fighters[k]
		b.put_float(f.get("rider"))
		b.put_float(f.get("machine"))
		b.put_float(maxf(0.0, float(f.get("boost_until")) - clock))
		b.put_float(f.get("fuel"))
		b.put_u8((1 if (f.get("lance") as LanceState).broken else 0) | (2 if f.call("burning", clock) else 0))
	return b.data_array


static func read_snapshot(data: PackedByteArray) -> Dictionary:
	if data.size() < 10 or data[0] != SNAPSHOT or data[9] > MAX_FIGHTERS or data.size() != 10 + data[9] * FIGHTER_BYTES:
		return {}
	var b := StreamPeerBuffer.new()
	b.data_array = data
	b.seek(1)
	var out := {"clock": b.get_float(), "delay": b.get_float(), "fighters": []}
	for k in b.get_u8():
		var f := {"rider": b.get_float(), "machine": b.get_float(), "boost": b.get_float(), "fuel": b.get_float()}
		var bits := b.get_u8()
		f["broken"] = bits & 1 != 0
		f["burning"] = bits & 2 != 0
		out.fighters.append(f)
	return out


static func write_relay(index: int, sample: PackedByteArray) -> PackedByteArray:
	return PackedByteArray([RELAY, index]) + sample


## `aim` 0–1, `target`: lutador na mira na numeração de quem recebe, `miss` em metros.
static func write_bot(index: int, aim: float, locked: bool, target: int, miss: float, sample: PackedByteArray) -> PackedByteArray:
	return PackedByteArray([BOT, index, int(clampf(aim, 0.0, 1.0) * 255.0), clampi(target, 0, 63) | (128 if locked else 0),
			int(clampf(miss, -12.0, 12.0) * 10.0) + 128]) + sample


## {index, sample} de outro jogador; de um bot também {aim, locked, target, miss}. {} = lixo.
static func read_relay(data: PackedByteArray) -> Dictionary:
	if data.size() < 6:
		return {}
	var bot := data[0] == BOT
	var sample := BikeSample.read(data.slice(5 if bot else 2))
	if sample == null:
		return {}
	var out := {"index": int(data[1]), "sample": sample}
	if bot:
		out.merge({"aim": data[2] / 255.0, "locked": data[3] & 128 != 0, "target": data[3] & 63, "miss": (data[4] - 128) / 10.0})
	return out
