class_name AimHelp
extends RefCounted
## Ajuda de acerto para quem joga (ADR-98), no PC, no controle, no celular e no servidor. As motos se
## cruzam a mais de 100 m/s e os alvos têm tamanho de gente: sem a parada de tempo quase tudo passava ao
## lado. Quatro ajudas, todas só para gente (os rivais seguem com a mira deles):
## - alvo folgado: passar perto conta como peito ou moto; capacete só no lugar certo;
## - ímã da bala: o tiro que sai quase no alvo dobra um pouco para o peito, já com o avanço;
## - mira que acompanha: com uma arma de fogo na mão o olhar segue parte do movimento do alvo;
## - linha de passagem: de mãos soltas e arma branca na mão, a moto vai para a distância certa.

const REACH := 0.35  ## m a mais para lança, espada, bastão e machado
const SHOT_REACH := 0.3  ## m a mais para balas e foguetes
const REACH_ONLINE := 0.5  ## online a posição do outro chega com atraso
const SHOT_REACH_ONLINE := 0.5
const DAMAGE_IN := 0.68  ## na campanha: as armas dos rivais subiram junto, e esta parte não volta contra você
const CHEST_FROM := 0.95  ## m do chão: raspão daqui para cima é peito, abaixo é moto
const LOOK_PAST := 2.5  ## m: antes de aceitar um raspão, confere se o golpe ainda vai pegar em cheio

## Ímã da bala: [cone em que ele age, quanto ele dobra], em graus.
const MAGNET := {
	WeaponCatalog.GUN: [4.0, 2.6],
	WeaponCatalog.MACHINE_GUN: [4.5, 2.4],
	WeaponCatalog.SHOTGUN: [8.0, 5.0],
	WeaponCatalog.BAZOOKA: [6.0, 4.0],
	WeaponCatalog.CROSSBOW: [4.0, 2.4],
}
const HEAD := 0.33  ## m do peito ao capacete
const LOCKED := 0.35  ## do ímã que sobra com a mira travada: ela já segue o alvo
const NEAR_MISS := 0.7  ## m: de perto, errar por menos que isso também dobra

const STICK_ANGLE := 13.0  ## graus do centro da tela em que a mira acompanha
const STICK := 0.6  ## parte do movimento do alvo que o olhar segue
const STICK_PULL := 0.9  ## 1/s: quanto ela escorrega para o alvo
const STICK_RANGE := 130.0  ## m
const LANCE_ANGLE := 17.0  ## graus entre o olhar e a linha do golpe em que a ponta encaixa
const LANCE_PULL := 0.7  ## quanto ela encaixa na reta final
const LINE_REACH := 4.5  ## m para os lados da linha certa em que a moto se alinha sozinha
const LINE_STEER := 0.32  ## guidão que essa ajuda usa, no máximo


static func apply(player: Object, online: bool = false) -> void:
	player.set("aim_help", true)
	player.set("assist_reach", REACH_ONLINE if online else REACH)
	player.set("assist_shot_reach", SHOT_REACH_ONLINE if online else SHOT_REACH)
	if not online:
		player.set("assist_in", DAMAGE_IN)


## Primeira zona tocada de a até b com a folga `grow`. O acerto de verdade vale sempre; o raspão só conta
## quando o golpe, seguindo reto, não vai mais pegar em cheio.
static func hit(a: Vector3, b: Vector3, grow: float) -> Array:
	var exact := HitZones.first_hit(a, b)
	if exact[0] != HitZones.Zone.NONE or grow <= 0.0:
		return exact
	var wide := HitZones.first_hit(a, b, grow)
	if wide[0] == HitZones.Zone.NONE:
		return wide
	var step := b - a
	if step.length_squared() > 1e-6 and HitZones.first_hit(b, b + step.normalized() * LOOK_PAST)[0] != HitZones.Zone.NONE:
		return [HitZones.Zone.NONE, -1.0]
	return [HitZones.Zone.CHEST if a.lerp(b, wide[1]).y >= CHEST_FROM else HitZones.Zone.BIKE, wide[1]]


## O tiro com o ímã. `targets`: [ponto onde o peito vai estar, já acerta sozinho?], um por adversário.
static func bend(origin: Vector3, direction: Vector3, weapon: StringName, targets: Array, share: float = 1.0) -> Vector3:
	if not MAGNET.has(weapon) or targets.is_empty():
		return direction
	var best := Vector3.ZERO
	var best_angle := INF
	var pull := deg_to_rad(MAGNET[weapon][1]) * share
	for t: Array in targets:
		if t[1]:
			return direction
		var to: Vector3 = (t[0] as Vector3) - origin
		var near := atan(NEAR_MISS / maxf(to.length(), 1.0)) * share
		var angle := direction.angle_to(to)
		if angle < maxf(deg_to_rad(MAGNET[weapon][0]) * share, near) and angle < best_angle:
			best_angle = angle
			best = to.normalized()
			pull = maxf(deg_to_rad(MAGNET[weapon][1]) * share, near)
	if best_angle == INF or best_angle < 0.0001:
		return direction
	return direction.slerp(best, minf(1.0, pull / best_angle)).normalized()


## O olhar depois de um passo em que o alvo foi de `before` para `at` na tela (guinada e arfagem).
static func follow(look: Vector2, before: Vector2, at: Vector2, delta: float) -> Vector2:
	var off := Vector2(wrapf(at.x - look.x, -PI, PI), at.y - look.y)
	var weight := 1.0 - smoothstep(0.35, 1.0, off.length() / deg_to_rad(STICK_ANGLE))
	var moved := Vector2(wrapf(at.x - before.x, -PI, PI), at.y - before.y).limit_length(2.5 * delta)
	return look + (moved * STICK + off * minf(1.0, STICK_PULL * delta)) * weight


## Guidão (−1 a 1) que leva a moto para passar a `ideal` m, com o rival a `lateral` m à esquerda.
static func line_steer(lateral: float, ideal: float) -> float:
	var off := lateral - ideal
	if absf(off) > LINE_REACH:
		return 0.0
	return clampf(-off * 0.22, -LINE_STEER, LINE_STEER)
