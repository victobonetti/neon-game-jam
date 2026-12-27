extends Node
## Árbitro da justa (ADR-17, ADR-27, ADR-29). Vários lutadores no anel, todos contra todos,
## último de pé vence (ADR-16). A cada tick leva os pontos de cada lança para o espaço de cada
## moto que vem de frente e varre o movimento contra as zonas de acerto (HitZones): ONDE a ponta
## pegou decide o golpe. Também cuida dos choques, do escudo, da quebra e da troca de lança nos
## escudeiros, da câmera lenta do jogador (gasta energia, ganha acertando), do hit-stop e do fim.
## Fica por último na árvore para rodar depois das motos.

signal struck(attacker: int, defender: int, result: EncounterResolver.Result, world_point: Vector3)
signal collided(a: int, b: int, world_point: Vector3)
signal boost_changed(index: int, on: bool)  ## ADR-48
signal slid(a: int, b: int, precise: bool, world_point: Vector3)  ## a, derrapando, acertou b com a moto (ADR-120)
signal bashed(a: int, b: int, power: float, world_point: Vector3)  ## a, de escudo aberto, bateu em b (ADR-136)
signal shielded(index: int, owner: int, left: float, world_point: Vector3)  ## o escudo segurou um golpe; `left`: reserva que sobrou
signal disc_thrown(owner: int, point: Vector3)  ## ADR-137
signal disc_bounced(owner: int, point: Vector3)
signal disc_hit(owner: int, target: int, force: float, world_point: Vector3)
signal disc_caught(owner: int, point: Vector3)
signal shield_perfect(index: int, owner: int, world_point: Vector3)  ## abriu em cima da hora: nada passou e nada gastou
signal rammed(a: int, b: int, world_point: Vector3)  ## a, de boost, atropelou b
signal rearmed(index: int, world_point: Vector3)
signal eliminated(index: int)
signal finished(player_won: bool)
## Armas de fogo (ADR-46).
signal shot_fired(owner: int, origin: Vector3, direction: Vector3)
signal shot_hit(owner: int, target: int, result: EncounterResolver.Result, world_point: Vector3)
signal shot_parried(owner: int, target: int, perfect: bool, world_point: Vector3)
## Rastro de fogo (ADR-51).
signal burned(owner: int, target: int, world_point: Vector3)  ## contato com a chama de `owner`
signal extinguished(index: int, world_point: Vector3)  ## aura, boost, gelo ou água apagaram
signal flame_changed(index: int, on: bool)
## Salto da represa (ADR-52). `kind`: &"land", &"hard_land", &"crooked_land", &"smash".
signal launched(index: int, world_point: Vector3)
signal landed(index: int, kind: StringName, world_point: Vector3)
signal fell(index: int, world_point: Vector3)  ## caiu do mapa (ADR-62)
signal respawned(index: int, world_point: Vector3)  ## voltou à pista depois da queda
## Bazuca (ADR-55): foguete disparado, explosão e cada um que ela pegou.
signal rocket_fired(owner: int, origin: Vector3, direction: Vector3)
const SWALLOW := 0.2  ## carga que o HORIZONTE DE EVENTOS gasta por bala (ADR-89)
const ECHO_DELAY := 0.6  ## s até o ECO DO VAZIO repetir o golpe
const COLLAPSE_RADIUS := 9.0  ## m do COLAPSO (ADR-89)

signal perk_fired(id: StringName, point: Vector3)  ## uma melhoria agiu: aviso na tela (ADR-73)
signal exploded(owner: int, world_point: Vector3)
signal nuke_called(owner: int, world_point: Vector3)  ## apertaram o botão (ADR-92)
signal nuked(owner: int, world_point: Vector3)  ## a bomba chegou ao chão
signal blasted(owner: int, target: int, strength: float, world_point: Vector3)
## Espada de neon (ADR-63)
signal slashed(owner: int, target: int, result: EncounterResolver.Result, world_point: Vector3)
signal slash_parried(owner: int, target: int, perfect: bool, world_point: Vector3)
signal bullet_cut(owner: int, world_point: Vector3)  ## `owner` cortou uma bala com a lâmina
## Blindado (ADR-68): `a` passou por cima de `b`.
signal crushed(a: int, b: int, world_point: Vector3)
signal run_over(index: int, world_point: Vector3)  ## o trem da LINHA ZERO pegou `index` (ADR-164)
## Skills (ADR-97). `until`: s de relógio do árbitro.
signal skill_used(index: int, id: StringName, until: float)
signal skill_denied(wait: float)  ## s que faltam, sem acertar ninguém
signal ghost_changed(index: int, on: bool)
signal dragged(index: int, rate: float, until: float)
## Onda no chão (ADR-115): começou; pegou alguém; a aura segurou.
signal quake_started(owner: int, point: Vector3)
signal quake_hit(owner: int, target: int, point: Vector3)
signal quake_parried(target: int, perfect: bool, point: Vector3)
signal guard_opened(index: int, until: float, mult: float)
## Granada de luz e drone (ADR-142), avisados por `Gadgets`.
signal flash_thrown(owner: int, origin: Vector3)
signal flash_burst(owner: int, point: Vector3)
signal hole_opened(owner: int, point: Vector3, since: float)  ## ANTIMATÉRIA (ADR-152); `since`: relógio em que abriu
signal blinded(index: int, owner: int, seconds: float)
signal drone_launched(owner: int, id: int, s: float, x: float, high: float, way: int)
signal drone_locked(target: int, id: int)  ## −1: voltou a procurar
signal drone_shot(target: int, id: int, hit: bool)
signal drone_struck(by: int, point: Vector3)
signal drone_down(owner: int, id: int, point: Vector3, shot: bool)

const HOMING_TURN := 240.0  ## °/s do foguete teleguiado (ele voa a 140 m/s)
const MAX_HEALTH := 100.0
const HIT_STOP_SCALE := 0.03
const HIT_STOP_MS := 60
const END_SLOW_MS := 1600
const PREDICT_STEP := 0.05  ## s entre amostras da previsão do golpe
const RACK_X_MARGIN := 0.8  ## m do muro externo até o escudeiro
const CHASE_GAP := 0.9  ## s entre duas espetadas em quem vai no mesmo sentido
const QUAKE_SPEED := 30.0  ## m/s: a onda no chão
const CHASE_POWER := 0.55  ## a força vem do encontro: por trás ela é menor
const DISC_HEIGHT := 1.1  ## m do chão: o disco corre rente à pista
const DISC_RADIUS := 1.25  ## m do peito do rival que ele pega
const DISC_AIM := 22.0  ## graus em que o arremesso de quem joga procura o rival
const DISC_SEEK := 38.0  ## m: depois de um ricochete, procura outro rival até aqui
const DISC_CATCH := 2.6
const DISC_LIFE := 6.0  ## s: passou disso, reaparece na mão
const BASH_FRONT := 1.2  ## m que o escudo de choque vai à frente da moto (ADR-136)
const BASH_ARC := 170.0  ## graus à frente em que a batida pega
const BASH_TIE := 0.06  ## escudo contra escudo: diferença menor que isso é empate
const BLOCKS: Array[StringName] = [&"melee", &"bullet", &"blast", &"collision"]  ## o escudo não segura fogo nem queda
const COLLISION_COOLDOWN := 1.0  ## s entre dois choques do mesmo par


## Um piloto no anel: o nó (bike.gd ou rival_bike.gd), a simulação, a lança e a vida dupla.
class Fighter:
	var node: Node3D
	var sim: BikeSim
	var lance: LanceState
	var sword: SwordState  ## null para quem não tem espada (ADR-63)
	var guard: ShieldState  ## null para quem não tem escudo (ADR-136)
	## Veículos maiores (ADR-68): as zonas de acerto (HitZones) crescem por `hit_scale`, o choque
	## pega `body_reach` m mais longe, `crusher` passa por cima e `bullet_damage` escala as balas.
	var hit_scale := Vector3.ONE
	var body_reach := 0.0
	var hull := Vector2.ZERO  ## meia largura e meio comprimento do casco que gira com o corpo (ADR-116); zero = moto
	var crusher := false
	var bullet_damage := 1.0
	var team: Color
	var side := -1  ## equipe (ADR-78): quem tem o mesmo lado não se fere; −1 = cada um por si
	var rider := MAX_HEALTH
	var machine := MAX_HEALTH
	## Melhorias do roguelike (ADR-73): comportamentos ativos, dano recebido por tipo e contadores.
	var perks: Array[StringName] = []
	var plate := 0.0  ## couraça da arma na mão: 0 aberta, 1 fechada (ADR-109)
	var in_kind := {}  ## tipo de dano (KIND_*) → multiplicador
	var unseat_scale := 1.0  ## força dos golpes que arrancam este piloto × isso
	var is_boss := false
	var crew := false  ## da gangue que faz as vezes de chefe (ADR-170): só as cartas contra chefes o tratam como um
	var last_hit_by := -1  ## quem causou o último dano (para contar a derrubada)
	var player_struck := false  ## já levou um golpe do jogador (PRIMEIRO SANGUE)
	var frenzy_until := -1.0
	var swap_until := -1.0
	var melee_hits := 0
	var phoenix_used := false
	var broken_for := 0.0
	var slide_for := 0.0  ## s nesta derrapagem; 0 = não está
	var slid_into: Array[int] = []  ## quem ela já acertou: uma vez cada
	var down := false
	var unseated := false  ## arrancado da moto por um golpe (ADR-35)
	var fall_push := Vector3.ZERO  ## m/s no mundo: para onde o corpo voa ao cair
	## Campanha (ADR-45): vida máxima própria e modificadores de melhorias e chefes.
	var max_rider := MAX_HEALTH
	var max_machine := MAX_HEALTH
	var dmg_out := 1.0  ## multiplica todo dano que este lutador causa
	var dmg_bonus := 0.0  ## CANHÃO DE VIDRO; soma com os outros bônus (ADR-138)
	var rider_dmg_out := 1.0  ## multiplica só o dano no piloto adversário
	var dmg_in := 1.0  ## multiplica todo dano que este lutador recebe
	var parry_bonus := 0.0  ## s a mais na janela da aparada perfeita
	## Ajuda do celular (ADR-57), à parte dos modificadores da campanha.
	var assist_in := 1.0
	var assist_unseat := 1.0
	var aim_help := false  ## gente jogando: ímã da bala e lança que pega quem vai no mesmo sentido (ADR-98)
	var assist_reach := 0.0  ## m que as zonas do adversário crescem para a lança deste lutador (ADR-58)
	var assist_shot_reach := 0.0  ## m que crescem para as balas e foguetes dele
	var thorns := 0.0  ## dano no piloto de quem bate na aura deste lutador
	var counter_time := 0.0  ## s de golpes com dano dobrado depois de uma aparada perfeita
	var counter_until := -1.0
	var adrenaline := false  ## +30% de dano com menos de 30% de vida no piloto
	var titanium := false  ## metade das quebras de lança não acontece
	## Skill (ADR-97): a escolhida, quanto custa, quanto demora a encher e quanto um acerto devolve.
	var skill := SkillCatalog.TEMPO
	var skill_cost := 1.0
	var skill_recharge := 1.0
	var skill_refill := 0.0
	var ghost_until := -1.0
	var edge_until := -1.0  ## até quando vale o dano a mais do Fantasma
	var ghost_touched: Array[int] = []  ## quem já foi atravessado neste uso (ASSOMBRAÇÃO)
	var pulse_until := -1.0  ## até quando vale o último pulso deste lutador
	var drag_until := -1.0  ## moto lenta pelo Pulso de alguém
	var drag_rate := 1.0
	var open_until := -1.0
	var open_mult := 1.0
	var boost_until := -1.0  ## s de relógio do árbitro até o fim do boost (ADR-48)
	## Rastro de fogo (ADR-51): tanque, se está soltando agora e a queimadura.
	var fire_owned := false
	var fuel := 1.0
	var flaming := false
	var fire_idle := 0.0
	var burn_until := -1.0
	var volley_target := -1  ## último rival que levou um tiro da escopeta (SEGUNDA DOSE)
	var volley_id := 0
	var volley_at := -10.0
	var burn_owner := -1
	var next_touch := -1.0
	var blind_until := -1.0  ## cego pelo clarão (ADR-142)
	var blind_total := 0.0
	var blind_rest := -1.0  ## até quando outra granada de um rival não o cega (ADR-154)
	var blind_bonus := 0.0  ## dano a mais de cada golpe que ele levar cego

	func blinded(clock: float) -> bool:
		return clock < blind_until

	func has_perk(id: StringName) -> bool:
		return perks.has(id)

	## Regras da arma `id` deste lutador: o jogador tem as próprias (melhorias, ADR-73).
	func rules_for(id: StringName, base: JoustRules) -> JoustRules:
		return node.call("rules_of", id) if node != null and node.has_method("rules_of") else base

	## m que o alvo cresce para o bastonete: a arma de golpe de maior alcance (ADR-119).
	func lance_reach() -> float:
		return assist_reach + (0.15 if aim_help else 0.0) + (0.2 if has_perk(&"ponta_ima") else 0.0)

	func melee_id() -> StringName:
		return node.call("melee_id") if node != null and node.has_method("melee_id") else WeaponCatalog.SWORD

	## A arma na mão agora; vazia para quem não tem (o Blindado e os dublês dos testes): sem couraça.
	func held() -> StringName:
		return node.call("held_weapon") if node != null and node.has_method("held_weapon") else &""

	## Quanto do dano `kind` passa pela couraça. A placa própria do chefe não soma com ela.
	func armor(kind: StringName, by: StringName) -> float:
		var k := Armor.taken(plate, held(), kind, by)
		return maxf(k, 0.9) if is_boss and dmg_in < 1.0 else k

	## O machado na mão engole a bala que chega, se tem carga para isso.
	func swallows() -> bool:
		return has_perk(&"horizonte") and sword != null and sword.charge >= SWALLOW and melee_id() == WeaponCatalog.AXE

	func heal(r: float, m: float) -> void:
		if not down:
			rider = minf(max_rider, rider + r)
			machine = minf(max_machine, machine + m)

	## s de aura acesa que contam para a aparada deste defensor (janela maior, REFLEXO TOTAL).
	func shield_now() -> float:
		var t := lance.shield_time
		if t <= 0.0:
			return 0.0
		if has_perk(&"reflexo_total"):
			return 0.0001
		return maxf(0.0001, t - parry_bonus) if parry_bonus > 0.0 else t

	## Força do escudo aberto agora (ADR-136); 0 = fechado, ou de guarda aberta pelo PULSO.
	func holo(clock: float, base: JoustRules) -> float:
		return guard.strength(rules_for(WeaponCatalog.SHIELD, base)) if guard != null and guard.open and not down and not opened(clock) else 0.0

	func boosted(clock: float) -> bool:
		return clock < boost_until

	## Atravessa motos e nada fere (FANTASMA, ADR-97).
	func ghosted(clock: float) -> bool:
		return clock < ghost_until

	func immune(clock: float) -> bool:
		return boosted(clock) or ghosted(clock)

	## Sem guarda e levando mais dano (PULSO, ADR-97).
	func opened(clock: float) -> bool:
		return clock < open_until

	func burning(clock: float) -> bool:
		return clock < burn_until

	## Multiplicador do dano causado agora (`clock`: s de jogo do árbitro).
	## Os bônus das melhorias somam entre si, com `extra` junto (ADR-138): multiplicados, passavam de 6×.
	func out_mult(clock: float, extra: float = 0.0) -> float:
		var bonus := dmg_bonus + extra
		if clock <= counter_until:
			bonus += 1.0
		if adrenaline and rider < max_rider * 0.3:
			bonus += 0.3
		if clock <= frenzy_until:
			bonus += 0.4
		if clock <= swap_until:
			bonus += 0.35
		return dmg_out * (1.0 + bonus)

	func _init(p_node: Node3D, p_team: Color) -> void:
		node = p_node
		team = p_team
		sim = p_node.get("sim")
		lance = p_node.get("lance_state")
		sword = p_node.get("sword")
		guard = p_node.get("guard")
		var hs: Variant = p_node.get("hit_scale")
		if hs is Vector3:
			hit_scale = hs
		body_reach = float(p_node.get("body_reach")) if p_node.get("body_reach") != null else 0.0
		hull = p_node.get("hull") if p_node.get("hull") is Vector2 else Vector2.ZERO
		crusher = bool(p_node.get("crusher")) if p_node.get("crusher") != null else false
		bullet_damage = float(p_node.get("bullet_damage")) if p_node.get("bullet_damage") != null else 1.0

	## Ponto do espaço da moto deste lutador para o espaço das HitZones (veículo maior, ADR-68).
	func zone_space(p: Vector3) -> Vector3:
		return p / hit_scale


var skills_allowed := true  ## falso: a regra da sala desligou as skills (ADR-104)
var rules: JoustRules
var fighters: Array[Fighter] = []  ## 0 = jogador
var over := false
var endless := false  ## sandbox (ADR-66): a luta nunca termina
var player_won := false
## A ponta do jogador vai pegar o capacete de alguém (brilho dourado).
var player_helmet_line := false
var player_spray_hit := false  ## o jato do jogador está pegando alguém agora (ADR-60)
## Losango de alvo (ADR-31): rival de frente, ponto (mundo) onde a ponta vai bater ou, sem
## acerto previsto, a zona escolhida; zona prevista (NONE = não acerta).
var player_aim_target: Fighter = null
var player_aim_point := Vector3.ZERO
var player_aim_zone: int = HitZones.Zone.NONE
## Carga da skill do jogador (ADR-29, ADR-97): 0 a 1, enche com o tempo, acertando e aparando.
var energy := SkillCatalog.START_CHARGE
var slow_active := false  ## a parada de tempo está ligada
var _online := false  ## a carga é da sala (ADR-97)
var _mirror := false  ## só desenha: quem decide é o servidor
var _gadgets: Gadgets
var _slow_left := 0.0  ## quanto falta dela (1 = inteira)
var clock := 0.0  ## s de jogo desde o início
var _rng := RandomNumberGenerator.new()
## Balas em voo: {pos, vel, owner, traveled, reflected}. Mundo, m e m/s.
var _echoes: Array[Dictionary] = []  ## golpes do ECO DO VAZIO a caminho
var bullets: Array[Dictionary] = []
var _volley_id := 0
var _stopped := {}  ## (tiro da escopeta, alvo) que a aura, a lâmina ou o boost já parou
## Bombas caindo (ADR-92): {owner, point, left, delay}.
var nukes: Array[Dictionary] = []
var quakes: Array[Dictionary] = []  ## ondas correndo pelo chão (ADR-115)
## Foguetes da bazuca em voo (ADR-55): {pos, vel, owner, traveled}.
var rockets: Array[Dictionary] = []
## Explosões marcadas para daqui a pouco (FOGUETE DE CACHO, REAÇÃO EM CADEIA): {t, owner, point, power, radius}.
## Escudos arremessados (ADR-137): {pos, vel, up, s, high, owner, force, left, bounces, back, hit, age}.
var discs: Array[Dictionary] = []
var _pending_blasts: Array[Dictionary] = []
var last_blast_radius := 10.0  ## m da última explosão (o visual usa)
var _fire_trails: FireTrails  ## chamas no chão (ADR-51); criado no primeiro uso

var _prev := {}  ## "a>d" → PackedVector3Array: lança de a no espaço de d no tick anterior
var _struck := {}  ## "a>d" → já golpeou neste encontro
var _chase_at := {}  ## "a>d" → quando foi a última espetada no mesmo sentido
var _collision_cooldown := {}  ## "a<b" → s
var _hit_stop_until := 0
var _end_slow_until := 0
var _time_scale := 1.0
var _last_usec := 0
var _dt := 1.0 / 120.0  ## s do passo atual


func add_fighter(node: Node3D, team: Color) -> int:
	fighters.append(Fighter.new(node, team))
	return fighters.size() - 1


## Põe um lutador novo no lugar de `index` (sandbox, ADR-66: o boneco caído renasce).
func replace_fighter(index: int, node: Node3D, team: Color) -> void:
	fighters[index] = Fighter.new(node, team)


## Vida máxima própria (campanha, ADR-45). `fill`: começa cheio.
func set_max_health(index: int, rider: float, machine: float, fill: bool = true) -> void:
	var f := fighters[index]
	f.max_rider = rider
	f.max_machine = machine
	if fill:
		f.rider = rider
		f.machine = machine


func player() -> Fighter:
	return fighters[0]


func player_sim() -> BikeSim:
	return fighters[0].sim


func player_lance() -> LanceState:
	return fighters[0].lance


func alive_rivals() -> Array[Fighter]:
	return alive_enemies(0)


## Adversários de pé do lutador `index`.
func alive_enemies(index: int) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for i in fighters.size():
		if not fighters[i].down and not allied(i, index):
			out.append(fighters[i])
	return out


## `a` e `b` são o mesmo lutador ou da mesma equipe (ADR-78): não se acertam.
func allied(a: int, b: int) -> bool:
	return a == b or (a >= 0 and b >= 0 and fighters[a].side >= 0 and fighters[a].side == fighters[b].side)


## Distância de `to` à frente de `from` (positiva = à frente), só quando vêm de frente.
static func approach(from: BikeSim, to: BikeSim) -> float:
	if from.direction == to.direction:
		return INF
	var d := RivalBrain.along_distance(from, to)
	return d if d > 0.0 else INF


## Rival vivo mais próximo vindo de frente para o jogador (ou null).
func next_opponent() -> Fighter:
	var best: Fighter = null
	var best_d := INF
	for f: Fighter in alive_rivals():
		var d := approach(player_sim(), f.sim)
		if d < best_d:
			best_d = d
			best = f
	return best


## Quem o lutador `index` deve enfrentar: o mais próximo vindo de frente; senão, o mais
## próximo no anel (para dar meia-volta até ele). Todos contra todos, sem preferência.
func choose_target(index: int) -> Fighter:
	var me := fighters[index].sim
	var best: Fighter = null
	var best_score := INF
	for i in fighters.size():
		var f := fighters[i]
		if allied(i, index) or f.down:
			continue
		var d := approach(me, f.sim)
		var score := d if d != INF else 1000.0 + absf(RivalBrain.along_distance(me, f.sim))
		if score < best_score:
			best_score = score
			best = f
	return best


## Distância lateral, para a esquerda de `from`, em que `to` vai passar.
static func lateral_left_of(from: BikeSim, to: BikeSim) -> float:
	return (to.x - from.x) * -from.direction


func rack_positions(track: RingTrack) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in rules.rack_count:
		out.append(track.length() * (i + 0.25) / rules.rack_count)
	return out


func rack_x(track: RingTrack) -> float:
	return track.half_width - RACK_X_MARGIN


## O jogador apertou o botão da skill (ADR-97). A parada de tempo desliga antes da hora e guarda o que
## sobrou da carga; as outras gastam tudo de uma vez.
func use_skill() -> void:
	if over or fighters.is_empty() or fighters[0].down:
		return
	var me := fighters[0]
	if slow_active:
		slow_active = false
	elif energy < me.skill_cost - 0.001:
		skill_denied.emit((me.skill_cost - energy) * SkillCatalog.recharge(me.skill, me.skill_recharge) / rules.skill_charge_scale)
	elif skill_active(0):
		return
	elif me.skill == SkillCatalog.TEMPO:
		slow_active = true
		_slow_left = 1.0
		skill_used.emit(0, SkillCatalog.TEMPO, clock)
	else:
		energy = maxf(0.0, energy - me.skill_cost)
		cast(0)


## A skill de `index` está valendo agora?
func skill_active(index: int) -> bool:
	return _slowed_by(index) or fighters[index].ghosted(clock) or clock < fighters[index].pulse_until


## FANTASMA ou PULSO de `index` (ADR-97), já pago. No online quem chama é a sala.
func cast(index: int) -> void:
	var me := fighters[index]
	if me.down or over:
		return
	match me.skill:
		SkillCatalog.FANTASMA:
			var until := clock + SkillCatalog.ghost_time(me.perks)
			_start_ghost(index, until)
		SkillCatalog.PULSO:
			_pulse(index)


func _start_ghost(index: int, until: float) -> void:
	var f := fighters[index]
	f.ghost_until = until
	f.edge_until = until + SkillCatalog.ghost_linger(f.perks)
	f.ghost_touched.clear()
	f.burn_until = -1.0
	_free(f)
	f.node.set("spectral", true)
	_set_speed(f)
	skill_used.emit(index, SkillCatalog.FANTASMA, until)
	ghost_changed.emit(index, true)


## O Fantasma e o boost soltam do Pulso.
func _free(f: Fighter) -> void:
	f.drag_until = -1.0
	f.drag_rate = 1.0
	f.sim.pace = 1.0
	if f.opened(clock):
		f.open_until = -1.0
		f.lance.guard_lock = 0.0


## A moto anda a `rate` do ritmo; armas e guarda seguem no tempo normal (ADR-138).
## Um vagaroso mais forte não perde para um mais fraco.
func _drag(index: int, rate: float, until: float) -> void:
	var f := fighters[index]
	if until <= clock:
		_let_go(index)
		return
	f.drag_rate = minf(rate, f.drag_rate) if clock < f.drag_until else rate
	f.drag_until = maxf(until, f.drag_until)
	dragged.emit(index, f.drag_rate, f.drag_until)


## Explosão ou nuke a caminho: a moto volta ao ritmo, para o Pulso não garantir a bomba (ADR-139).
func _let_go(index: int) -> void:
	var f := fighters[index]
	if clock >= f.drag_until:
		return
	f.drag_until = -1.0
	f.drag_rate = 1.0
	dragged.emit(index, 1.0, 0.0)


func _pulse(index: int) -> void:
	var me := fighters[index]
	var until := clock + SkillCatalog.pulse_time(me.perks)
	me.pulse_until = until
	skill_used.emit(index, SkillCatalog.PULSO, until)
	var at := me.sim.world_position()
	var reach := SkillCatalog.pulse_radius(me.perks)
	for i in fighters.size():
		var f := fighters[i]
		if allied(i, index) or f.down or f.sim.untouchable() or f.immune(clock) or f.sim.world_position().distance_to(at) > reach + f.body_reach:
			continue
		_open_guard(i, until, SkillCatalog.pulse_mult(me.perks))
		if me.has_perk(&"buraco_negro") and not f.crusher and not f.is_boss:
			_pull(i, at)
		elif not nukes.any(func(n: Dictionary) -> bool: return int(n.owner) == index):
			_drag(i, SkillCatalog.PULSE_DRAG_BOSS if f.is_boss else SkillCatalog.PULSE_DRAG, clock + SkillCatalog.PULSE_TIME)
		f.sim.apply_impact(0.0, 0.35, 0.35, 0.92)
		if me.has_perk(&"descarga"):
			_hurt(i, index, SkillCatalog.PULSE_SHOCK, SkillCatalog.PULSE_SHOCK, &"blast")


## BURACO NEGRO (ADR-141): a moto é puxada para `to`; mais longe, mais forte. De perto, quase nada.
func _pull(index: int, to: Vector3) -> void:
	var f := fighters[index]
	var way := to - f.sim.world_position()
	var up := f.sim.world_up()
	way -= up * way.dot(up)
	if way.length() > 2.5:
		f.sim.blast(way.normalized() * minf(way.length() * 0.9, SkillCatalog.PULL_MAX) + up * 3.0)


func _open_guard(index: int, until: float, mult: float) -> void:
	var f := fighters[index]
	f.open_mult = maxf(mult, f.open_mult) if f.opened(clock) else mult
	f.open_until = maxf(until, f.open_until)
	f.lance.drop_guard(f.open_until - clock)
	guard_opened.emit(index, f.open_until, f.open_mult)


## Velocidade de embalo: a do boost ganha da do Fantasma.
func _set_speed(f: Fighter) -> void:
	if f.boosted(clock):
		f.sim.boost_speed = f.sim.stats.max_speed * rules.boost_speed_factor
		f.sim.boost_accel = rules.boost_accel
	elif f.ghosted(clock):
		f.sim.boost_speed = f.sim.stats.max_speed * SkillCatalog.GHOST_SPEED
		f.sim.boost_accel = SkillCatalog.GHOST_ACCEL
	else:
		f.sim.boost_speed = 0.0


func _step_skills() -> void:
	for i in fighters.size():
		var f := fighters[i]
		if f.ghost_until > 0.0 and (not f.ghosted(clock) or f.down or over):
			if f.has_perk(&"estouro") and not f.down and not over:
				_ghost_burst(i)
			f.ghost_until = -1.0
			f.node.set("spectral", false)
			_set_speed(f)
			ghost_changed.emit(i, false)
		if f.drag_until > 0.0 and (clock >= f.drag_until or f.down or over):
			f.drag_until = -1.0
			f.drag_rate = 1.0
		f.sim.pace = move_toward(f.sim.pace, f.drag_rate, _dt * 5.0)  # entra e sai em 0,16 s, sem tranco
		f.sim.brake_scale = SkillCatalog.PULSE_BRAKE if clock < f.pulse_until else 1.0


## VOLTA EXPLOSIVA (ADR-141). No cliente do online não faz nada: a explosão chega do servidor.
func _ghost_burst(index: int) -> void:
	var f := fighters[index]
	explode(index, f.sim.world_position() + f.sim.surface_up() * 0.8, -1, 0.6, SkillCatalog.GHOST_BURST)
	perk_fired.emit(&"estouro", chest_of(index))


## ASSOMBRAÇÃO: atravessar um rival fere, uma vez por uso.
func _haunt(a: int, b: int) -> void:
	var me := fighters[a]
	if not me.ghosted(clock) or fighters[b].immune(clock) or not me.has_perk(&"assombracao") or me.ghost_touched.has(b):
		return
	me.ghost_touched.append(b)
	_hurt(b, a, SkillCatalog.GHOST_TOUCH, SkillCatalog.GHOST_TOUCH, &"collision")
	fighters[b].sim.apply_impact(0.0, 0.4, 0.4, 0.85)
	perk_fired.emit(&"assombracao", chest_of(b))


## Carga ganha por `index` num acerto ou aparada. Aqui só o jogador tem skill.
func _gain(index: int, amount: float) -> void:
	if index == 0:
		energy = clampf(energy + amount, 0.0, 1.0)


## Golpe corpo a corpo que pegou, com a skill do atacante valendo.
func _skill_hit(index: int) -> void:
	if not skill_active(index):
		return
	_gain(index, fighters[index].skill_refill)  # REFLUXO
	if fighters[index].has_perk(&"tempo_roubado"):
		fighters[index].heal(8.0, 8.0)


## A parada de tempo de agora é de `owner`? Fora do online, só o jogador tem.
func _slowed_by(owner: int) -> bool:
	return slow_active and owner == 0


func _ready() -> void:
	process_priority = 100
	_last_usec = Time.get_ticks_usec()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _physics_process(delta: float) -> void:
	step(delta)


## Um passo da luta. O servidor do PvP (ADR-76) chama direto, no relógio da partida.
func step(delta: float) -> void:
	if fighters.size() < 2:
		return
	_dt = delta
	clock += delta
	if not over:
		if not slow_active and not _online:
			var me := fighters[0]
			_gain(0, rules.skill_charge_scale / SkillCatalog.recharge(me.skill, me.skill_recharge) * delta / maxf(Engine.time_scale, 0.01))
		for f: Fighter in fighters:
			f.plate = 0.0 if f.immune(clock) or f.down else Armor.step(f.plate, f.held(), delta)
	# Os golpes do mesmo tick são decididos antes de aplicar qualquer efeito.
	var pending: Array[Dictionary] = []
	for a in fighters.size():
		for d in fighters.size():
			if not allied(a, d):
				_check_lance(a, d, pending)
	_predict_player()
	for hit: Dictionary in pending:
		_apply_strike(hit.a, hit.d, hit.result, float(hit.ratio))
		struck.emit(hit.a, hit.d, hit.result, hit.point)
		_hit_stop()
	_step_swords()
	_check_collisions(delta)
	_step_bullets(delta)
	_step_rockets(delta)
	_step_discs(delta)
	_step_nukes(delta)
	_step_quakes(delta)
	gadgets().step(delta)
	_step_train()
	_step_jump_events()
	_step_fire(delta)
	_step_boosts()
	_step_skills()
	for i in fighters.size():
		_check_racks(i)
	_push_health()
	_check_end()


# --- O trem da LINHA ZERO (ADR-164) ---------------------------------------------------------------

var train: MetroTrain  ## null fora da LINHA ZERO
var _train_hit := {}  ## lutador → última passagem que o pegou


## Quem está no trilho quando o trem passa cai, com aura, boost ou o que for; só o Fantasma e quem acabou de
## voltar atravessam. Um chefe perde parte da vida. O abate é de quem bateu nele por último.
func _step_train() -> void:
	if train == null or over or not train.moving(clock):
		return
	var k := train.pass_at(clock)
	for i in fighters.size():
		var f := fighters[i]
		if f.down or f.sim.untouchable() or f.ghosted(clock) or _train_hit.get(i, -1) == k or not train.hits(f.sim.world_position(), clock):
			continue
		_train_hit[i] = k
		var point := chest_of(i)
		var push := train.way(k) * 24.0 + Vector3.UP * 7.0
		_let_go(i)
		if f.is_boss or f.crusher:
			f.rider -= f.max_rider * MetroTrain.BOSS_BITE
			f.machine -= f.max_machine * MetroTrain.BOSS_BITE
		else:
			f.rider = 0.0
		f.fall_push = push
		f.sim.blast(push * 0.6)
		run_over.emit(i, point)


## Boost (ADR-48): velocidade extra, imortal, choque que machuca quem leva; sem armas.
func grant_boost(index: int) -> void:
	var f := fighters[index]
	if f.down or over:
		return
	var was := f.boosted(clock)
	f.boost_until = clock + rules.boost_time + (2.0 if f.has_perk(&"ima") else 0.0)
	_free(f)
	_set_speed(f)
	f.node.set("boosting", true)
	if not was:
		boost_changed.emit(index, true)


func _step_boosts() -> void:
	for i in fighters.size():
		var f := fighters[i]
		if f.boost_until > 0.0 and (not f.boosted(clock) or f.down or over):
			f.boost_until = -1.0
			_set_speed(f)
			f.node.set("boosting", false)
			boost_changed.emit(i, false)


## Dispara uma bala de `owner` (ADR-46). `direction` no mundo, normalizada.
## `damage` escala o dano desta bala (metralhadora, ADR-72).
## `weapon`: de que arma saiu (regras e melhorias dela). `wave`: leque de luz da espada (ciano).
func fire(owner: int, origin: Vector3, direction: Vector3, damage: float = 1.0, weapon: StringName = WeaponCatalog.GUN, wave: bool = false) -> void:
	if over or fighters[owner].down:
		return
	var speed := rules.bullet_speed
	var drop := Vector3.ZERO
	if weapon == WeaponCatalog.CROSSBOW:  # o virote é lento e cai (ADR-142)
		var own := fighters[owner].rules_for(weapon, rules)
		speed = own.xb_speed * lerpf(0.55, 1.0, inverse_lerp(own.xb_min, 1.0, damage))
		drop = fighters[owner].sim.world_up() * -own.xb_drop
	direction = magnet(owner, origin, direction.normalized(), weapon, speed, drop) if not wave else direction
	bullets.append({"pos": origin, "vel": direction.normalized() * speed, "owner": owner,
			"traveled": 0.0, "reflected": false, "damage": damage, "weapon": weapon, "wave": wave, "skip": []})
	if drop != Vector3.ZERO:
		bullets.back().drop = drop
	shot_fired.emit(owner, origin, direction.normalized())


## O tiro de quem joga procura o peito de quem está quase na mira (ADR-98).
func magnet(owner: int, origin: Vector3, direction: Vector3, weapon: StringName, speed := -1.0, drop := Vector3.ZERO) -> Vector3:
	if not fighters[owner].aim_help or not AimHelp.MAGNET.has(weapon):
		return direction
	if speed <= 0.0:
		speed = rules.bullet_speed if weapon != WeaponCatalog.BAZOOKA else fighters[owner].rules_for(weapon, rules).rocket_speed
	var targets := []
	for i in fighters.size():
		var f := fighters[i]
		if allied(i, owner) or f.down or f.sim.untouchable() or f.ghosted(clock):
			continue
		var chest := chest_of(i)
		var lead := (f.sim.air_vel if f.sim.mode == BikeSim.Mode.AIR else f.sim.forward_vector() * f.sim.speed) * f.sim.pace * (origin.distance_to(chest) / speed)
		if drop != Vector3.ZERO:  # o virote sobe o que vai cair no caminho
			lead -= drop * 0.5 * pow((chest + lead).distance_to(origin) / speed, 2.0)
		if chest.distance_to(origin) > rules.bullet_range or direction.dot(chest - origin) <= 0.0:
			continue
		var inv := f.sim.pose().affine_inverse()
		var from := origin - lead
		var straight := HitZones.first_hit(f.zone_space(inv * from), f.zone_space(inv * (from + direction * (chest.distance_to(origin) + 4.0))))
		targets.append([chest + lead, straight[0] != HitZones.Zone.NONE])
	return AimHelp.bend(origin, direction, weapon, targets)


## Um cartucho da escopeta (ADR-91): vários chumbos num cone, contados como um golpe só.
func fire_volley(owner: int, origin: Vector3, direction: Vector3, damage: float = 1.0) -> void:
	if over or fighters[owner].down:
		return
	var own := fighters[owner].rules_for(WeaponCatalog.SHOTGUN, rules)
	direction = magnet(owner, origin, direction.normalized(), WeaponCatalog.SHOTGUN)
	_volley_id += 1
	for d in ShotgunState.pellets(direction, own.sg_pellets, own.sg_spread):
		bullets.append({"pos": origin, "vel": d * rules.bullet_speed, "owner": owner, "traveled": 0.0, "reflected": false,
				"damage": damage * own.sg_damage, "weapon": WeaponCatalog.SHOTGUN, "wave": false, "skip": [], "volley": _volley_id, "reach": own.sg_range})
	shot_fired.emit(owner, origin, direction.normalized())


## Os chumbos de um tiro que pegaram em `v.target` neste passo viram um golpe só.
func _apply_volley(v: Dictionary) -> void:
	var atk := fighters[int(v.owner)]
	var def := fighters[int(v.target)]
	var result: EncounterResolver.Result = v.result
	var e := result.defender
	e.wobble = minf(e.wobble, 0.45)
	if atk.has_perk(&"segunda_dose"):
		if atk.volley_target == int(v.target) and atk.volley_id != int(v.id) and clock - atk.volley_at < 0.6:
			e.rider_damage *= 1.6
			e.bike_damage *= 1.6
	atk.volley_target = int(v.target)
	atk.volley_id = int(v.id)
	atk.volley_at = clock
	if atk.has_perk(&"coice_mula") and int(v.hits) >= 3 and chest_of(int(v.target)).distance_to(chest_of(int(v.owner))) < 15.0:
		e.push = 9.0
		e.stagger = 0.9
		e.wobble = 0.7
		e.speed_keep = 0.75
	if atk.has_perk(&"cartucho_fogo"):
		def.burn_until = maxf(def.burn_until, clock + 3.0)
		def.burn_owner = int(v.owner)
	_apply_effect(e, int(v.target), int(v.owner), &"bullet", WeaponCatalog.SHOTGUN)
	_gain(int(v.owner), 0.06)
	shot_hit.emit(int(v.owner), int(v.target), result, v.point)


## Peito de um lutador no mundo (alvo das balas devolvidas e da mira automática).
func chest_of(index: int) -> Vector3:
	return fighters[index].sim.pose() * Vector3(0.0, LanceState.CHEST_HEIGHT, 0.0)


## Move as balas e testa cada passo contra as zonas de acerto de todos (menos de quem atirou).
func _step_bullets(delta: float) -> void:
	if over:
		bullets.clear()
		return
	var alive: Array[Dictionary] = []
	var volleys := {}  # (tiro, alvo) → chumbos que pegaram neste passo
	if bullets.is_empty():
		_stopped.clear()
	for b: Dictionary in bullets:
		var from: Vector3 = b.pos
		var to := _bullet_to(b, delta)
		var best_t := INF
		var best_i := -1
		var best_zone: int = HitZones.Zone.NONE
		for i in fighters.size():
			var f := fighters[i]
			if allied(i, b.owner) or f.down or (b.get("skip", []) as Array).has(i):
				continue
			var inv := f.sim.pose().affine_inverse()
			var hit := AimHelp.hit(f.zone_space(inv * from), f.zone_space(inv * to), fighters[b.owner].assist_shot_reach)
			if hit[0] != HitZones.Zone.NONE and float(hit[1]) < best_t:
				best_t = hit[1]
				best_i = i
				best_zone = hit[0]
		if best_i < 0:
			if fighters[0].sim.track.blocks(from, to):
				continue  # o andar de baixo (ou de cima) da fita torcida segura a bala (ADR-103)
			if b.has("drop") and _buried(to):
				continue
			if not gadgets().drones.is_empty() and gadgets().shot_at(from, to, int(b.owner), float(b.get("damage", 1.0)) * fighters[b.owner].rules_for(b.get("weapon", &""), rules).gun_damage_rider):
				continue
			b.pos = to
			b.traveled += (to - from).length()
			if b.traveled < float(b.get("reach", rules.bullet_range)):
				alive.append(b)
			continue
		var point := from.lerp(to, best_t)
		var def := fighters[best_i]
		var volley := Vector2i(int(b.get("volley", 0)), best_i)
		if volley.x > 0:
			if _stopped.has(volley):
				continue  # a lâmina ou a aura já parou este tiro: vale para todos os chumbos
			_stopped[volley] = true  # retirado abaixo se o chumbo acertar
		if def.sword != null and def.sword.is_guarding(def.rules_for(def.melee_id(), rules)) and (def.sim.pose().affine_inverse() * point).x < 0.1:
			var bat := def.melee_id() == WeaponCatalog.BAT
			if not bat:
				bullet_cut.emit(best_i, point)  # a lâmina cortou a bala no ar (ADR-63)
				continue
			if def.has_perk(&"homerun") and not fighters[b.owner].down:
				bullet_cut.emit(best_i, point)
				alive.append(_send_back(b, best_i, point))  # HOME RUN: o bastão devolve
				continue
		if def.swallows():  # HORIZONTE DE EVENTOS (ADR-89)
			def.sword.charge -= SWALLOW
			bullet_cut.emit(best_i, point)
			continue
		if def.immune(clock):
			shot_parried.emit(b.owner, best_i, false, point)  # imortal no boost: a bala resvala
			continue
		if def.has_perk(&"espelho") and _blocked(best_i, b.owner, &"bullet") > 0.0 and def.holo(clock, rules) >= 1.0 and not fighters[b.owner].down:
			def.guard.flash = 1.0
			shot_parried.emit(b.owner, best_i, true, point)
			alive.append(_send_back(b, best_i, point))
			continue
		var shield_time := def.shield_now()
		var atk := fighters[b.owner]
		var weapon: StringName = b.get("weapon", &"")  # devolvida: nenhuma arma
		var result := EncounterResolver.shot(best_zone, shield_time, atk.rules_for(weapon, rules), b.reflected)
		var outcome := result.defender.outcome
		if outcome == EncounterResolver.Outcome.PARRIED or outcome == EncounterResolver.Outcome.PERFECT_PARRY:
			var perfect := outcome == EncounterResolver.Outcome.PERFECT_PARRY
			_gain(best_i, float(rules.focus_gain_defend.get(outcome, 0.0)) * 0.5)
			if perfect:
				_perfect_parry(best_i)
			shot_parried.emit(b.owner, best_i, perfect, point)
			if perfect and not fighters[b.owner].down:
				# Aparada perfeita devolve a bala para o peito de quem atirou.
				alive.append(_send_back(b, best_i, point))
			continue
		var scale: float = fighters[b.owner].bullet_damage * float(b.get("damage", 1.0))
		if weapon == WeaponCatalog.GUN or weapon == WeaponCatalog.MACHINE_GUN:
			scale *= atk.rules_for(weapon, rules).bullet_keep(float(b.traveled) + from.distance_to(point))
		if scale != 1.0:
			result.defender.rider_damage *= scale
			result.defender.bike_damage *= scale
		if volley.x > 0:
			_stopped.erase(volley)
			var far := ShotgunState.falloff(atk.rules_for(weapon, rules), float(b.traveled) + from.distance_to(point))
			result.defender.rider_damage *= far
			result.defender.bike_damage *= far
			if not volleys.has(volley):
				volleys[volley] = {"id": volley.x, "owner": b.owner, "target": best_i, "result": result, "point": point, "hits": 1}
				continue
			var v: Dictionary = volleys[volley]
			v.hits += 1
			var sum: EncounterResolver.Result = v.result
			if result.attacker.outcome == EncounterResolver.Outcome.CRIT:
				sum.attacker.outcome = result.attacker.outcome
				sum.defender.outcome = result.attacker.outcome
				v.point = point
			sum.defender.rider_damage += result.defender.rider_damage
			sum.defender.bike_damage += result.defender.bike_damage
			sum.defender.wobble += result.defender.wobble
			continue
		_apply_effect(result.defender, best_i, b.owner, &"bullet", weapon)
		_gain(b.owner, 0.04 * minf(1.0, float(b.get("damage", 1.0))) * (2.5 if weapon == WeaponCatalog.CROSSBOW else 1.0))
		shot_hit.emit(b.owner, best_i, result, point)
		if weapon == WeaponCatalog.GUN and atk.has_perk(&"incendiaria"):
			def.burn_until = maxf(def.burn_until, clock + 3.0)
			def.burn_owner = b.owner
		if weapon == WeaponCatalog.GUN and atk.has_perk(&"ricochete") and not b.get("bounced", false):
			var next := _nearest_rival(b.owner, point, 70.0, [best_i])
			if next >= 0:
				var to_next := (chest_of(next) - point).normalized()
				alive.append({"pos": point + to_next * 0.4, "vel": to_next * rules.bullet_speed, "owner": b.owner, "traveled": 0.0,
						"reflected": false, "damage": float(b.get("damage", 1.0)) * 0.8, "weapon": weapon, "wave": false, "skip": [best_i], "bounced": true})
		if weapon == WeaponCatalog.CROSSBOW:
			if atk.has_perk(&"arpeu"):
				_drag(best_i, 0.5, clock + 1.6)
			if atk.has_perk(&"ponta_viva"):
				_pending_blasts.append({"t": 0.02, "owner": b.owner, "point": point, "power": 0.35, "radius": 6.0, "weapon": WeaponCatalog.BAZOOKA})
		if weapon == WeaponCatalog.MACHINE_GUN and atk.has_perk(&"atravessa") or weapon == WeaponCatalog.CROSSBOW and atk.has_perk(&"empala"):
			b.pos = point
			(b.skip as Array).append(best_i)
			alive.append(b)
	bullets = alive
	for v: Dictionary in volleys.values():
		_apply_volley(v)


## Um passo do voo; o virote da besta também cai.
func _bullet_to(b: Dictionary, delta: float) -> Vector3:
	if b.has("drop"):
		b.vel = (b.vel as Vector3) + (b.drop as Vector3) * delta
	return (b.pos as Vector3) + (b.vel as Vector3) * delta


## O chão segura o virote: ele cai.
func _buried(p: Vector3) -> bool:
	var track := fighters[0].sim.track
	if track.twisted:
		return false
	var t := track.project(p)
	return absf(t.y) <= track.half_width + 1.0 and p.y < track.ground_at(t.x, t.y) - 0.05


## A bala volta para o peito de quem atirou (aparada perfeita, HOME RUN).
func _send_back(b: Dictionary, by: int, point: Vector3) -> Dictionary:
	var back := (chest_of(b.owner) - point).normalized()
	return {"pos": point + back * 0.4, "vel": back * rules.bullet_speed * 1.2, "owner": by, "traveled": 0.0, "reflected": true}


## Lutador de pé mais perto de `point` (menos `owner` e os de `skip`), até `reach` m; −1 = nenhum.
func _nearest_rival(owner: int, point: Vector3, reach: float, skip: Array = []) -> int:
	var best := -1
	var best_d := reach
	for i in fighters.size():
		if allied(i, owner) or fighters[i].down or skip.has(i) or fighters[i].sim.untouchable():
			continue
		var d := chest_of(i).distance_to(point)
		if d < best_d:
			best_d = d
			best = i
	return best


## GELO NAS VEIAS (ADR-73).
func _perfect_parry(index: int) -> void:
	if fighters[index].has_perk(&"gelo"):
		_gain(index, 0.5)
		fighters[index].heal(8.0, 0.0)


## Varre a lança de `a` contra `d`; um toque entra em `pending`.
func _check_lance(a: int, d: int, pending: Array[Dictionary]) -> void:
	var atk := fighters[a]
	var def := fighters[d]
	var key := "%d>%d" % [a, d]
	# Indo no mesmo sentido (ADR-98): quem joga também espeta quem alcança, uma vez a cada CHASE_GAP s.
	var chase := atk.sim.direction == def.sim.direction
	if atk.down or def.down or (chase and not atk.aim_help) or atk.lance.holstered or def.immune(clock) \
			or atk.sim.untouchable() or def.sim.untouchable():
		_prev.erase(key)
		_struck.erase(key)
		return
	var along := RivalBrain.along_distance(atk.sim, def.sim)
	if absf(along) > 30.0:
		_prev.erase(key)
		_struck.erase(key)
		return
	var own := atk.rules_for(WeaponCatalog.LANCE, rules)
	var ratio := atk.sim.speed / atk.sim.stats.max_speed
	var def_pose := def.sim.pose()
	var local := to_defender_space(atk.lance.sample_points(own, ratio), atk.sim.pose(), def_pose)
	if def.hit_scale != Vector3.ONE:
		for i in local.size():
			local[i] = def.zone_space(local[i])
	var prev: PackedVector3Array = _prev.get(key, PackedVector3Array())
	_prev[key] = local
	if chase and _struck.get(key, false) and clock - float(_chase_at.get(key, -INF)) > CHASE_GAP:
		_struck.erase(key)
	if over or _struck.get(key, false):
		return
	if prev.size() == local.size():
		var hit := sweep(prev, local, atk.lance_reach())
		if hit[0] != HitZones.Zone.NONE:
			_struck[key] = true
			if chase:
				_chase_at[key] = clock
				ratio *= CHASE_POWER
			var index: int = hit[1]
			# Reflexo (ADR-45): a janela perfeita fica maior para quem tem `parry_bonus`.
			var shield_time := def.shield_now()
			var result := EncounterResolver.strike(hit[0], not atk.lance.is_tip_sample(index, rules), ratio,
					shield_time, own)
			_spare_lance(atk, result.attacker)
			pending.append({"a": a, "d": d, "result": result, "ratio": ratio,
					"point": def_pose * (prev[index].lerp(local[index], hit[2]) * def.hit_scale)})
			return


## O bastonete de quem joga aguenta golpes no peito antes de quebrar (ADR-106): aqui só trinca.
func _spare_lance(atk: Fighter, e: EncounterResolver.Effect) -> void:
	if not atk.aim_help or not e.lance_breaks or e.outcome != EncounterResolver.Outcome.CHEST:
		return
	if atk.lance.cracks + 1 < rules.lance_chest_hits:
		atk.lance.cracks += 1
		e.lance_breaks = false


## Leva pontos do espaço da moto atacante para o espaço da defensora.
static func to_defender_space(points: PackedVector3Array, atk_pose: Transform3D, def_pose: Transform3D) -> PackedVector3Array:
	var to_def := def_pose.affine_inverse() * atk_pose
	var out := PackedVector3Array()
	out.resize(points.size())
	for i in points.size():
		out[i] = to_def * points[i]
	return out


## Primeira zona tocada por qualquer ponto da lança entre dois ticks. [zona, índice, t].
## No empate vale o ponto mais perto da ponta.
static func sweep(prev: PackedVector3Array, now: PackedVector3Array, grow: float = 0.0) -> Array:
	var best := [HitZones.Zone.NONE, -1, INF]
	for i in mini(prev.size(), now.size()):
		var hit := AimHelp.hit(prev[i], now[i], grow)
		if hit[0] != HitZones.Zone.NONE and float(hit[1]) < float(best[2]) - 0.0001:
			best = [hit[0], i, hit[1]]
	return best


## Prevê, com os comandos mantidos e as motos seguindo como estão, se a ponta pega o capacete
## em até `slow_motion_lookahead` s (brilho dourado da lança).
func predicts_helmet(lance: LanceState, ratio: float, atk: BikeSim, def: BikeSim) -> bool:
	return predict_hit(lance, ratio, atk, def, rules.slow_motion_lookahead)[0] == HitZones.Zone.HELMET


## Primeira zona que a ponta atravessa em até `horizon` s: [zona, ponto no espaço do defensor, t].
func predict_hit(lance: LanceState, ratio: float, atk: BikeSim, def: BikeSim, horizon: float, grow: float = 0.0) -> Array:
	var ghost := lance.clone()
	var last := def.pose().affine_inverse() * atk.pose() * ghost.sample_points(rules, ratio)[0]
	var t := 0.0
	while t < horizon:
		t += PREDICT_STEP
		ghost.step(ghost.attack_held, ghost.shielding, PREDICT_STEP, rules)
		var tip := def.pose_ahead(t).affine_inverse() * atk.pose_ahead(t) * ghost.sample_points(rules, ratio)[0]
		var hit := AimHelp.hit(last, tip, grow)
		if hit[0] != HitZones.Zone.NONE:
			return [hit[0], last.lerp(tip, float(hit[1])), t]
		last = tip
	return [HitZones.Zone.NONE, Vector3.ZERO, INF]


## Losango de alvo e brilho dourado do jogador (ADR-31): só para o rival de frente mais próximo,
## na aproximação.
func _predict_player() -> void:
	player_helmet_line = false
	player_aim_target = null
	player_aim_zone = HitZones.Zone.NONE
	if over or fighters.size() < 2:
		return
	var me := fighters[0]
	var opp := next_opponent()
	if me.down or me.lance.broken or opp == null:
		return
	var d := approach(me.sim, opp.sim)
	if d == INF or not rules.in_warning(d, me.sim.speed + opp.sim.speed):
		return
	if _struck.get("0>%d" % fighters.find(opp), false):
		return
	player_aim_target = opp
	var choice: float = float(me.node.get("aim_choice")) if "aim_choice" in me.node else 0.0
	player_aim_point = opp.sim.pose() * Vector3(0.0, LanceState.target_height(choice, rules), 0.0)
	if me.lance.lowered <= 0.05:
		return
	var ratio := me.sim.speed / me.sim.stats.max_speed
	var pred := predict_hit(me.lance, ratio, me.sim, opp.sim, rules.aim_preview_time, me.lance_reach())
	if pred[0] == HitZones.Zone.NONE:
		return
	player_aim_zone = pred[0]
	player_aim_point = opp.sim.pose() * (pred[1] as Vector3)
	player_helmet_line = pred[0] == HitZones.Zone.HELMET and float(pred[2]) <= rules.slow_motion_lookahead \
			and not opp.lance.shielding


func _apply_strike(a: int, d: int, result: EncounterResolver.Result, ratio: float = 1.0) -> void:
	_apply_effect(result.attacker, a, d)
	_apply_effect(result.defender, d, a)
	# Golpe forte arranca o piloto da moto (ADR-35): o corpo voa no sentido do golpe.
	var def := fighters[d]
	var atk := fighters[a]
	var impact := EncounterResolver.unseat_impact(result.defender.knockback, ratio, maxf(0.0, def.rider) / def.max_rider, rules)
	impact *= def.assist_unseat * def.unseat_scale
	if impact >= rules.unseat_threshold and not def.down and not def.immune(clock) and not def.crusher:
		def.unseated = true  # o Blindado não tem sela para perder (ADR-68)
	var blow := atk.sim.forward_vector() * (2.0 + 7.0 * ratio) * maxf(result.defender.knockback, 0.3)
	def.fall_push = def.sim.forward_vector() * def.sim.speed * 0.6 + blow + def.sim.world_up() * (2.0 + 2.5 * result.defender.knockback)
	if result.attacker.lance_breaks and not (atk.titanium and _rng.randf() < 0.5):
		fighters[a].lance.break_lance()
	var parried := result.defender.outcome == EncounterResolver.Outcome.PARRIED \
			or result.defender.outcome == EncounterResolver.Outcome.PERFECT_PARRY
	if parried:
		_thorns(d, a)
		if atk.has_perk(&"perfurante"):
			var power := atk.rules_for(WeaponCatalog.LANCE, rules)
			_hurt(d, a, (power.hit_base + power.hit_speed_bonus * ratio) * 0.5, 0.0, &"melee")
	elif result.defender.rider_damage + result.defender.bike_damage > 0.0 and atk.has_perk(&"explosiva"):
		explode(a, def.sim.world_position() + def.sim.world_up(), -1, 0.65, 7.0)
	if result.defender.outcome == EncounterResolver.Outcome.PERFECT_PARRY and def.counter_time > 0.0:
		def.counter_until = clock + def.counter_time  # contragolpe
	if result.defender.outcome == EncounterResolver.Outcome.PERFECT_PARRY:
		_perfect_parry(d)
	if result.defender.rider_damage + result.defender.bike_damage > 0.0:
		_skill_hit(a)
	# Carga da skill: acertar (e aparar) enche (ADR-29).
	_gain(a, float(rules.focus_gain_attack.get(result.attacker.outcome, 0.0)))
	_gain(d, float(rules.focus_gain_defend.get(result.defender.outcome, 0.0)))


## Quem joga e está derrapando bate com a moto atravessada (ADR-120). Só no começo da derrapagem: ficar
## girando no lugar não vale. Os bots não têm.
func can_slide_hit(index: int) -> bool:
	var f := fighters[index]
	return f.aim_help and f.slide_for > 0.0 and f.slide_for <= rules.slide_hit_time \
			and f.sim.speed >= rules.slide_hit_speed and f.sim.stagger <= 0.0 and f.hull == Vector2.ZERO and not f.boosted(clock)


func _step_slides(delta: float) -> void:
	for f in fighters:
		if f.sim.slide >= rules.slide_hit_from and not f.down:
			f.slide_for += delta
		elif f.slide_for > 0.0:
			f.slide_for = 0.0
			f.slid_into.clear()


## Quem derrapa sai inteiro; o outro perde moto, velocidade e a linha. Quanto mais rápido o choque, pior.
func _slide_hit(a: int, b: int, point: Vector3) -> void:
	var atk := fighters[a]
	var precise := atk.slide_for >= rules.slide_precise.x and atk.slide_for <= rules.slide_precise.y
	var pace := rules.impact_part(closing_speed(atk.sim, fighters[b].sim))
	var e := EncounterResolver.Effect.new()
	e.outcome = EncounterResolver.Outcome.COLLISION
	e.bike_damage = lerpf(rules.slide_damage.x, rules.slide_damage.y, pace) * (1.5 if precise else 1.0)
	e.push = lerpf(5.0, 9.0, pace)
	e.stagger = 0.42 if precise else 0.22
	e.wobble = 0.36
	e.speed_keep = 0.54 if precise else 0.72
	e.knockback = 0.5
	atk.slid_into.append(b)
	_apply_effect(e, b, a)
	_gain(a, 0.09 if precise else 0.05)
	slid.emit(a, b, precise, point)
	_hit_stop()


func _check_collisions(delta: float) -> void:
	_step_slides(delta)
	for a in fighters.size():
		for b in range(a + 1, fighters.size()):
			var key := "%d<%d" % [a, b]
			var cool: float = maxf(0.0, float(_collision_cooldown.get(key, 0.0)) - delta)
			_collision_cooldown[key] = cool
			var fa := fighters[a]
			var fb := fighters[b]
			if over or cool > 0.0 or allied(a, b) or fa.down or fb.down or fa.sim.untouchable() or fb.sim.untouchable():
				continue
			var ram_a := fa.boosted(clock)
			var ram_b := fb.boosted(clock)
			var reach := rules.collision_distance * (rules.boost_collision_scale if ram_a or ram_b else 1.0) + fa.body_reach + fb.body_reach
			var long_reach := 1.4 * (rules.boost_collision_scale if ram_a or ram_b else 1.0) + 2.0 * (fa.body_reach + fb.body_reach)
			if fa.sim.flip_up != Vector3.ZERO or fb.sim.flip_up != Vector3.ZERO:
				continue  # está no ar, entre dois andares (ADR-115)
			var slide_a := can_slide_hit(a) and not fb.crusher and not ram_b and not fb.immune(clock) and not fa.slid_into.has(b)
			var slide_b := can_slide_hit(b) and not fa.crusher and not ram_a and not fa.immune(clock) and not fb.slid_into.has(a)
			if slide_a != slide_b:
				reach += rules.slide_reach  # atravessada, a moto fecha mais pista
			var bash_a := _can_bash(a, b)
			var bash_b := _can_bash(b, a)
			if bash_a or bash_b:  # o escudo vai na frente da moto e é mais largo que ela
				reach += maxf(fa.rules_for(WeaponCatalog.SHIELD, rules).bash_reach if bash_a else 0.0, fb.rules_for(WeaponCatalog.SHIELD, rules).bash_reach if bash_b else 0.0)
				long_reach += BASH_FRONT
			var touching := absf(RivalBrain.along_distance(fa.sim, fb.sim)) < long_reach and absf(fa.sim.x - fb.sim.x) < reach
			if fa.hull != Vector2.ZERO or fb.hull != Vector2.ZERO:
				touching = hull_touches(fa, fb) if fa.hull != Vector2.ZERO else hull_touches(fb, fa)
			if touching:
				if (fa.ghosted(clock) or fb.ghosted(clock)) and not (bash_a or bash_b):
					_haunt(a, b)
					_haunt(b, a)
					continue
				_collision_cooldown[key] = COLLISION_COOLDOWN
				var point := (fa.sim.world_position() + fb.sim.world_position()) * 0.5 + fa.sim.world_up() * 0.8
				if bash_a or bash_b:
					_bash_pair(a, b, bash_a, bash_b, point)
					if fa.crusher == fb.crusher or fa.ghosted(clock) or fb.ghosted(clock):
						continue
				if fa.crusher != fb.crusher:
					_crush(a if fa.crusher else b, b if fa.crusher else a, point)
					continue
				if slide_a != slide_b:
					_slide_hit(a if slide_a else b, b if slide_a else a, point)
					continue
				if ram_a != ram_b:
					_ram(a if ram_a else b, b if ram_a else a, point)
					continue
				var result := EncounterResolver.collision(fa.sim.speed / fa.sim.stats.max_speed,
						fb.sim.speed / fb.sim.stats.max_speed, rules)
				_apply_effect(result.attacker, a, b)
				_apply_effect(result.defender, b, a)
				collided.emit(a, b, point)
				_hit_stop()


## No Fantasma ele bate em vez de atravessar (ADR-139). `a` está de escudo aberto, tem `b` pela frente e vai para cima dele?
func _can_bash(a: int, b: int) -> bool:
	var atk := fighters[a]
	var def := fighters[b]
	if atk.holo(clock, rules) <= 0.0 or atk.boosted(clock) or def.immune(clock):
		return false
	var ahead := atk.sim.forward_vector()
	return ShieldState.faces(atk.sim.pose(), def.sim.world_position(), BASH_ARC) \
			and (ahead * atk.sim.speed - def.sim.forward_vector() * def.sim.speed).dot(ahead) > 3.0


## Escudo contra escudo: vence velocidade × força, e o do outro zera. Quase igual: os dois zeram e as motos
## só se repelem.
func _bash_pair(a: int, b: int, bash_a: bool, bash_b: bool, point: Vector3) -> void:
	if not (bash_a and bash_b):
		_bash(a if bash_a else b, b if bash_a else a, 1.0, point)
		return
	var pa := fighters[a].sim.speed * fighters[a].holo(clock, rules)
	var pb := fighters[b].sim.speed * fighters[b].holo(clock, rules)
	if absf(pa - pb) < BASH_TIE * maxf(pa, pb):
		fighters[a].guard.drain()
		fighters[b].guard.drain()
		var bounce := EncounterResolver.collision(1.0, 1.0, rules)
		for e: EncounterResolver.Effect in [bounce.attacker, bounce.defender]:
			e.bike_damage = 0.0
		_apply_effect(bounce.attacker, a, b)
		_apply_effect(bounce.defender, b, a)
		shielded.emit(a, b, 0.0, point)
		shielded.emit(b, a, 0.0, point)
		collided.emit(a, b, point)
		_hit_stop()
		return
	var winner := a if pa > pb else b
	var loser := b if pa > pb else a
	fighters[loser].guard.drain()
	shielded.emit(loser, winner, 0.0, point)
	_bash(winner, loser, 1.0 - 0.5 * minf(pa, pb) / maxf(pa, pb), point)


## A batida de escudo (ADR-136): só quem leva sofre, conforme a velocidade de quem bate e a força do escudo.
func _bash(a: int, b: int, scale: float, point: Vector3) -> void:
	var atk := fighters[a]
	var def := fighters[b]
	var own := atk.rules_for(WeaponCatalog.SHIELD, rules)
	var force := atk.holo(clock, rules)
	var power := ShieldState.pace(atk.sim.speed, own) * force * scale
	var soft := minf(power, 1.0)
	var e := EncounterResolver.Effect.new()
	e.outcome = EncounterResolver.Outcome.COLLISION
	e.rider_damage = own.bash_rider * power
	e.bike_damage = own.bash_bike * power
	e.push = lerpf(3.0, own.bash_push, soft)
	e.wobble = lerpf(0.12, 0.6, soft)
	e.stagger = lerpf(0.15, 1.1, soft)
	e.speed_keep = lerpf(0.9, 0.45, soft)
	e.knockback = 0.5 * soft
	var ratio := atk.sim.speed / atk.sim.stats.max_speed
	def.fall_push = def.sim.forward_vector() * def.sim.speed * 0.4 + atk.sim.forward_vector() * atk.sim.speed * 0.5 * soft + def.sim.world_up() * 4.0
	_apply_effect(e, b, a, &"melee", WeaponCatalog.SHIELD)
	if soft > 0.4 and not def.crusher and EncounterResolver.unseat_impact(e.knockback, ratio, maxf(0.0, def.rider) / def.max_rider, rules) * def.assist_unseat * def.unseat_scale >= rules.unseat_threshold:
		def.unseated = true
	var away := signf(atk.sim.x - def.sim.x)
	atk.sim.apply_impact((away if away != 0.0 else 1.0) * 1.5 * soft, 0.05, 0.0, lerpf(1.0, own.bash_keep, soft))
	atk.guard.reserve = minf(1.0, atk.guard.reserve + own.holo_refund)
	if soft > 0.2:
		_skill_hit(a)
	_gain(a, 0.2 * soft)
	bashed.emit(a, b, power, point)
	_hit_stop()


## Parte do dano (0 a 1) que o escudo de `index` segura. `from`: de onde veio, se não foi de `owner`.
func _blocked(index: int, owner: int, kind: StringName, by: StringName = &"", from: Vector3 = Vector3.INF) -> float:
	var me := fighters[index]
	if owner < 0 or owner == index or not BLOCKS.has(kind) or by == WeaponCatalog.NUKE or by == WeaponCatalog.SHIELD:
		return 0.0
	var force := me.holo(clock, rules)
	if force <= 0.0:
		return 0.0
	var own := me.rules_for(WeaponCatalog.SHIELD, rules)
	var atk := fighters[owner]
	if not ShieldState.faces(me.sim.pose(), from if from.is_finite() else atk.sim.world_position(), own.holo_arc):
		return 0.0
	var part := 1.0 if _in_time(me) else own.holo_block * force
	if kind == &"collision" and atk.crusher:
		return minf(part, ShieldState.CRUSH_BLOCK)
	if kind == &"melee" and atk.melee_id() == WeaponCatalog.AXE:
		part *= 1.0 - atk.rules_for(WeaponCatalog.AXE, rules).sword_pierce  # o vazio atravessa (ADR-89)
	return part


## O escudo acabou de abrir? A mesma janela da aparada perfeita, com as melhorias dela.
func _in_time(f: Fighter) -> bool:
	return f.guard.open_for <= rules.perfect_parry_window + f.parry_bonus


## O escudo segurou `amount` de dano: gasta a reserva e avisa.
func _soak(index: int, owner: int, amount: float, kind: StringName) -> void:
	var me := fighters[index]
	var own := me.rules_for(WeaponCatalog.SHIELD, rules)
	var at := me.sim.world_position() + me.sim.forward_vector() * 1.6 + me.sim.surface_up()
	if _in_time(me) and not fighters[owner].crusher:
		me.guard.flash = 1.0
		_perfect_parry(index)
		if me.counter_time > 0.0:
			me.counter_until = clock + me.counter_time
		_gain(index, float(rules.focus_gain_defend[EncounterResolver.Outcome.PERFECT_PARRY]) * (0.5 if kind == &"bullet" else 1.0))
		if kind == &"melee":
			_thorns(index, owner)
		shield_perfect.emit(index, owner, at)
		return
	var cost := amount / own.holo_soak * (ShieldState.BLAST_COST if kind == &"blast" else 1.0)
	if kind == &"collision" and fighters[owner].crusher:
		cost = 1.0
	if me.guard.spend(cost) and me.has_perk(&"estilhaco"):
		_pending_blasts.append({"t": 0.05, "owner": index, "point": at, "power": 0.9, "radius": 10.0})
	shielded.emit(index, owner, snappedf(me.guard.reserve, 0.01), at)


## O casco virado com o corpo pega o outro? Atravessado na pista ele fecha bem mais que a própria largura.
static func hull_touches(big: Fighter, other: Fighter) -> bool:
	var at := big.sim.pose().affine_inverse() * other.sim.world_position()
	return absf(at.y) < 2.5 and absf(at.x) < big.hull.x + maxf(0.55, other.hull.x) and absf(at.z) < big.hull.y + maxf(0.85, other.hull.y)


## Choque de quem está de boost (ADR-48): só quem leva sofre, e sofre muito, no piloto e na moto.
func _ram(a: int, b: int, point: Vector3) -> void:
	var atk := fighters[a]
	var e := EncounterResolver.Effect.new()
	e.outcome = EncounterResolver.Outcome.COLLISION
	var horns := 1.8 if atk.has_perk(&"chifres") else 1.0
	e.bike_damage = rules.boost_ram_bike * horns
	e.rider_damage = rules.boost_ram_rider * horns
	e.push = rules.boost_ram_push
	e.wobble = 0.6
	e.stagger = 1.2
	e.speed_keep = 0.4
	e.knockback = 1.0
	_apply_effect(e, b, a)
	var def := fighters[b]
	def.fall_push = def.sim.forward_vector() * def.sim.speed * 0.4 + atk.sim.forward_vector() * atk.sim.speed * 0.5 + def.sim.world_up() * 4.0
	var impact := EncounterResolver.unseat_impact(1.0, atk.sim.speed / atk.sim.stats.max_speed, maxf(0.0, def.rider) / def.max_rider, rules) * def.unseat_scale
	if impact >= rules.unseat_threshold and not def.crusher:
		def.unseated = true
	_gain(a, 0.1)
	collided.emit(a, b, point)
	rammed.emit(a, b, point)
	_hit_stop()


## Blindado (ADR-68): passa por cima. Quem leva sofre muito (espinhos e o peso), é jogado para
## o lado e pode cair da moto; o blindado nem freia. Boost não protege de ser atropelado, mas
## quem está de boost não cai.
func _crush(a: int, b: int, point: Vector3) -> void:
	var atk := fighters[a]
	var def := fighters[b]
	var e := EncounterResolver.Effect.new()
	e.outcome = EncounterResolver.Outcome.COLLISION
	e.bike_damage = rules.crush_bike
	e.rider_damage = rules.crush_rider
	e.push = rules.crush_push
	e.wobble = 0.7
	e.stagger = 0.9  # ADR-72: 1,4 → 0,9
	e.speed_keep = 0.5
	e.knockback = 1.0
	var held := _blocked(b, a, &"collision") > 0.0
	if def.immune(clock):
		_hurt(b, a, e.rider_damage * 0.5, e.bike_damage * 0.5, &"collision")
	else:
		_apply_effect(e, b, a)
		# Só derruba quem já está no fim: o atropelo dói, mas não acaba a luta de uma vez.
		if not held and maxf(0.0, def.rider) / def.max_rider < 0.3:
			def.unseated = true
	def.fall_push = def.sim.forward_vector() * def.sim.speed * 0.3 + atk.sim.forward_vector() * atk.sim.speed * 0.6 + def.sim.world_up() * 6.0
	if atk.node.has_method("run_over"):
		atk.node.call("run_over")
	collided.emit(a, b, point)
	crushed.emit(a, b, point)
	_hit_stop()


# --- Rastro de fogo (ADR-51) --------------------------------------------------------------------

func gadgets() -> Gadgets:
	if _gadgets == null:
		_gadgets = Gadgets.new(self)
		_gadgets.mirror = _mirror
	return _gadgets


func fires() -> FireTrails:
	if _fire_trails == null:
		_fire_trails = FireTrails.new(rules)
	return _fire_trails


## Tanque, chamas novas atrás de quem segura o comando, contato e queimadura.
## Exceções: o dono nunca se queima; no ar não sai fogo (nem queima: a chama fica embaixo);
## a aura acesa no contato e o boost não deixam pegar fogo e apagam; o gelo e a água apagam.
func _step_fire(delta: float) -> void:
	var trails := fires()
	trails.step(clock)
	if over:
		for f: Fighter in fighters:
			f.flaming = false
			f.burn_until = -1.0
		return
	for i in fighters.size():
		var f := fighters[i]
		var own := f.rules_for(WeaponCatalog.FIRE, rules)
		var on_surface := f.sim.mode == BikeSim.Mode.TRACK or f.sim.mode == BikeSim.Mode.FIELD
		var want := not f.down and f.fire_owned and bool(f.node.get("flame_wanted")) and not f.boosted(clock) and on_surface
		if want and f.fuel > 0.0 and (f.flaming or f.fuel >= rules.fire_min_fuel):
			f.fuel = maxf(0.0, f.fuel - delta / own.fire_fuel_time)
			var pos := f.sim.world_position() - f.sim.forward_vector() * 1.1 + f.sim.world_up() * 0.05
			if f.node.has_method("flame_ground"):
				pos = f.node.call("flame_ground")  # lança-chamas na mão (ADR-54)
			trails.lay(i, pos, f.sim.speed, clock, f.sim.s, f.sim.x, f.sim.mode == BikeSim.Mode.TRACK, own, f.sim.surface_up())
			if f.has_perk(&"dragao"):
				f.heal(5.0 * delta, 0.0)
			if not f.flaming:
				flame_changed.emit(i, true)
			f.flaming = true
			f.fire_idle = 0.0
		else:
			if f.flaming:
				flame_changed.emit(i, false)
				trails.release(i)
			f.flaming = false
			f.fire_idle += delta
			if want:
				f.fire_idle = 0.0  # segurando com o tanque vazio não enche: solte para recarregar (ADR-60)
			if f.fire_idle >= own.fire_regen_delay:
				f.fuel = minf(1.0, f.fuel + own.fire_regen * delta)
		if "flame_on" in f.node:
			f.node.set("flame_on", f.flaming)
		if "fire_fuel" in f.node:
			f.node.set("fire_fuel", f.fuel)
		if i == 0:
			player_spray_hit = false
		if f.flaming:
			_spray(i)
		if f.down:
			f.burn_until = -1.0
			continue
		var body := f.sim.world_position()
		var src := trails.touching(body, i, clock)
		if src >= 0 and allied(src, i):
			src = -1  # fogo de companheiro não queima
		var protected := f.immune(clock) or f.lance.shielding
		if src >= 0:
			if protected:
				if f.burning(clock):
					_extinguish(i)
				continue
			var fr := fighters[src].rules_for(WeaponCatalog.FIRE, rules)
			if clock >= f.next_touch:
				f.next_touch = clock + fr.fire_touch_cooldown
				_hurt(i, src, fr.fire_touch_rider, fr.fire_touch_machine, &"fire")
				burned.emit(src, i, body + f.sim.world_up())
			f.burn_until = clock + fr.fire_burn_time
			f.burn_owner = src
		elif f.burning(clock):
			var iced := f.sim.mode == BikeSim.Mode.TRACK and f.sim.grip < 1.0
			if protected or iced or f.sim.mode == BikeSim.Mode.FALLEN:
				_extinguish(i)
				continue
		if f.burning(clock):
			var br := fighters[f.burn_owner].rules_for(WeaponCatalog.FIRE, rules) if f.burn_owner >= 0 else rules
			_hurt(i, f.burn_owner, br.fire_burn_rider * delta, br.fire_burn_machine * delta, &"fire")


## Jato do pós-combustor (ADR-60, para trás no ADR-72): queima quem vem no cone ATRÁS de `i`.
func _spray(i: int) -> void:
	var f := fighters[i]
	var own := f.rules_for(WeaponCatalog.FIRE, rules)
	var back := -f.sim.forward_vector()
	var origin := f.sim.world_position() + back * 1.0 + f.sim.surface_up() * 1.0
	for j in fighters.size():
		var other := fighters[j]
		if allied(j, i) or other.down or other.sim.untouchable():
			continue
		var target := other.sim.world_position() + other.sim.surface_up() * 1.0
		if not in_spray(origin, back, target, own):
			continue
		if i == 0:
			player_spray_hit = true
		if other.immune(clock) or other.lance.shielding:
			continue  # a aura e o boost seguram o fogo
		if clock >= other.next_touch:
			other.next_touch = clock + own.fire_spray_cooldown
			_hurt(j, i, own.fire_spray_rider, own.fire_spray_machine, &"fire")
			burned.emit(i, j, target)
		other.burn_until = clock + own.fire_burn_time
		other.burn_owner = i


## Se `target` está no cone do jato que sai de `origin` para `forward`.
static func in_spray(origin: Vector3, forward: Vector3, target: Vector3, rules: JoustRules) -> bool:
	var to := target - origin
	var along := to.dot(forward)
	if along < 0.0 or along > rules.fire_spray_range:
		return false
	var side := (to - forward * along).length()
	return side <= rules.fire_spray_width + along * tan(deg_to_rad(rules.fire_spray_angle))


func _extinguish(index: int) -> void:
	var f := fighters[index]
	f.burn_until = -1.0
	extinguished.emit(index, f.sim.world_position() + f.sim.world_up())


## Todo dano passa por aqui (ADR-73): multiplicadores de quem bate, de quem leva e do tipo
## (&"melee", &"bullet", &"fire", &"blast", &"collision", &"fall"), e as melhorias que reagem a
## causar dano. `owner` −1 = ninguém (queda, pouso).
func _hurt(index: int, owner: int, rider_damage: float, machine_damage: float, kind: StringName, by: StringName = &"", from: Vector3 = Vector3.INF) -> void:
	var me := fighters[index]
	if me.ghosted(clock):
		return
	var mult: float = me.dmg_in * me.assist_in * float(me.in_kind.get(kind, 1.0))
	if owner >= 0:
		mult *= me.armor(kind, by)
	if kind == &"melee":
		mult *= rules.melee_scale
	if me.opened(clock) and owner >= 0:
		mult *= me.open_mult
	var rider_mult := 1.0
	var atk: Fighter = fighters[owner] if owner >= 0 and owner < fighters.size() else null
	if atk != null:
		var extra := _perk_bonus(owner, atk, me, rider_damage + machine_damage)
		if me.blind_bonus > 0.0 and me.blinded(clock) and by != WeaponCatalog.FLASH:
			extra += me.blind_bonus
		if clock < atk.edge_until:
			extra += SkillCatalog.ghost_edge(atk.perks, kind == &"fire" or by == WeaponCatalog.SHIELD)
		mult *= atk.out_mult(clock, extra)
		rider_mult = atk.rider_dmg_out
	var r := rider_damage * mult * rider_mult
	var m := machine_damage * mult
	var held := _blocked(index, owner, kind, by, from)
	if held > 0.0 and r + m > 0.0:
		_soak(index, owner, (r + m) * held, kind)
		r *= 1.0 - held
		m *= 1.0 - held
	me.rider -= r
	me.machine -= m
	if atk != null and owner != index and r + m > 0.0:
		me.last_hit_by = owner
		if atk.has_perk(&"vampiro"):
			atk.heal((r + m) * 0.1, 0.0)


## Dano a mais das melhorias que dependem de quem leva o golpe.
func _perk_bonus(owner: int, atk: Fighter, me: Fighter, amount: float) -> float:
	if atk.perks.is_empty() or amount <= 0.0:
		return 0.0
	var k := 0.0
	if atk.has_perk(&"executor") and me.rider < me.max_rider * 0.35:
		k += 0.4
	if amount >= 2.0 and not me.player_struck:
		me.player_struck = true  # as lambidas de fogo por tick não gastam o primeiro golpe
		if atk.has_perk(&"primeiro_sangue"):
			k += 0.4
	if atk.has_perk(&"cercado"):
		k += 0.15 * maxi(0, alive_enemies(owner).size() - 1)
	if atk.has_perk(&"caca_chefes") and (me.is_boss or me.crew):
		k += 0.25
	if atk.has_perk(&"senhor_tempo") and _slowed_by(owner):
		k += 0.3
	if atk.has_perk(&"assombracao") and atk.ghosted(clock):
		k += 0.25
	return k


func _thorns(def: int, atk: int) -> void:
	if fighters[def].thorns > 0.0 and not fighters[atk].immune(clock):
		fighters[atk].rider -= fighters[def].thorns
		fighters[atk].last_hit_by = def


# --- Espada de neon (ADR-63) ------------------------------------------------------------------

## Corte ativo: quem estiver na faixa à esquerda leva (uma vez por golpe). A zona sai do momento
## do corte (alto → capacete, meio → peito, fim → moto). A aura apara e trava o atacante.
func _step_swords() -> void:
	if over:
		return
	_step_echoes()
	for a in fighters.size():
		var atk := fighters[a]
		if atk.sword == null or not atk.sword.is_active() or atk.down or atk.sim.untouchable():
			continue
		var weapon := atk.melee_id()
		var own := atk.rules_for(weapon, rules)
		var inv := atk.sim.pose().affine_inverse()
		for d in fighters.size():
			var def := fighters[d]
			if allied(d, a) or def.down or def.sim.untouchable() or not atk.sword.can_cut(d):
				continue
			var local := inv * def.sim.world_position()
			if not SwordState.in_reach(local, own, atk.assist_reach + def.body_reach):
				continue
			if not atk.sword.reaches(local, own):
				continue
			atk.sword.mark_cut(d, own)
			var zone := atk.sword.zone_now(local, own)
			var height := 1.55 if zone == HitZones.Zone.HELMET else (1.2 if zone == HitZones.Zone.CHEST else 0.7)
			var point := def.sim.world_position() + def.sim.surface_up() * height
			if def.immune(clock):
				slash_parried.emit(a, d, false, point)
				continue
			if _cut(a, d, zone, atk.sword.damage_mult(own), point):
				atk.sword.parry(own)
				break  # aparado: o golpe acabou


## A lâmina de `a` chegou em `d`: aparada ou ferida, com tudo que vem junto. Devolve true se a aura segurou.
func _cut(a: int, d: int, zone: int, strength: float, point: Vector3) -> bool:
	var atk := fighters[a]
	var def := fighters[d]
	var weapon := atk.melee_id()
	var own := atk.rules_for(weapon, rules)
	var power := strength * (1.0 + impact_bonus(a, d))
	var result := slash_result(zone, def.shield_now(), power, own)
	result.defender.push *= 1.0 + impact_bonus(a, d)
	var outcome := result.defender.outcome
	if outcome == EncounterResolver.Outcome.PARRIED or outcome == EncounterResolver.Outcome.PERFECT_PARRY:
		var perfect := outcome == EncounterResolver.Outcome.PERFECT_PARRY
		_apply_effect(result.attacker, a, d)
		if own.sword_pierce > 0.0 and not perfect:  # o vazio atravessa a aura (ADR-89)
			var bite := slash_result(zone, 0.0, power * own.sword_pierce, own).defender
			_hurt(d, a, bite.rider_damage, bite.bike_damage, &"melee")
		_thorns(d, a)
		if perfect:
			_perfect_parry(d)
		if perfect and def.counter_time > 0.0:
			def.counter_until = clock + def.counter_time
		_gain(d, float(rules.focus_gain_defend.get(outcome, 0.0)))
		slash_parried.emit(a, d, perfect, point)
		return true
	_melee_perks(atk, def, weapon, result.defender, point)
	_apply_effect(result.defender, d, a)
	_skill_hit(a)
	_gain(a, float(rules.focus_gain_attack.get(result.attacker.outcome, 0.0)))
	slashed.emit(a, d, result, point)
	_hit_stop()
	return false


## Lâmina longe da mão: o machado arremessado do Antípoda (ADR-169). Mesmas regras do golpe.
func blade_hit(a: int, d: int, zone: int, point: Vector3) -> bool:
	if over or fighters[a].down or fighters[d].down:
		return false
	if fighters[d].immune(clock):
		slash_parried.emit(a, d, false, point)
		return false
	return _cut(a, d, zone, 1.0, point)


## m/s com que as duas motos se encontram: de frente as velocidades somam; correndo juntas, sobra a diferença.
static func closing_speed(a: BikeSim, b: BikeSim) -> float:
	return (a.forward_vector() * a.speed * a.pace - b.forward_vector() * b.speed * b.pace).length()


## Fração a mais no golpe de `a` em `d` pela velocidade do choque (ADR-118). O bastonete tem a conta dele.
func impact_bonus(a: int, d: int) -> float:
	var atk := fighters[a]
	var own := atk.rules_for(atk.melee_id(), rules)
	return own.sword_impact_bonus * rules.impact_part(closing_speed(atk.sim, fighters[d].sim)) * (1.0 if atk.aim_help else rules.impact_rival_share)


## Melhorias da espada e do bastão num golpe que pegou (ADR-73).
func _melee_perks(atk: Fighter, def: Fighter, weapon: StringName, e: EncounterResolver.Effect, point: Vector3) -> void:
	if atk.perks.is_empty():
		return
	atk.melee_hits += 1
	if weapon == WeaponCatalog.BAT:
		if atk.has_perk(&"tungtung") and atk.melee_hits % 3 == 0:
			e.rider_damage *= 2.5
			e.bike_damage *= 2.5
			e.stagger = 1.8
			e.wobble = 0.5
			perk_fired.emit(&"tungtung", point)
		if atk.has_perk(&"nocaute") and atk.sword.swing_charge >= 0.99 and def.rider < def.max_rider * 0.3 \
				and not def.crusher and not def.is_boss:
			def.unseated = true
			def.last_hit_by = fighters.find(atk)
			def.fall_push = atk.sim.forward_vector() * 9.0 + def.sim.world_up() * 6.0
			perk_fired.emit(&"nocaute", point)
	elif weapon == WeaponCatalog.AXE:
		var part := 0.5 if atk.sword.phase == SwordState.Phase.SPIN else 1.0  # girando, metade (ADR-124)
		if atk.has_perk(&"fome"):
			e.rider_damage += maxf(0.0, def.rider) * 0.12 * part
		if atk.has_perk(&"eco"):
			var again := EncounterResolver.Result.new()
			again.attacker.outcome = e.outcome
			again.defender.outcome = e.outcome
			again.defender.rider_damage = e.rider_damage * 0.6 * part
			again.defender.bike_damage = e.bike_damage * 0.6 * part
			again.defender.wobble = 0.12
			again.defender.knockback = 0.4
			_echoes.append({"at": clock + ECHO_DELAY, "a": fighters.find(atk), "d": fighters.find(def), "result": again})
		if atk.has_perk(&"colapso") and atk.sword.swing_charge >= 0.99:
			_collapse(fighters.find(atk), point)
	else:
		if atk.has_perk(&"ladrao_luz"):
			atk.heal(7.0, 0.0)
		if atk.has_perk(&"eletrica"):
			e.stagger = maxf(e.stagger, 1.0)
			e.speed_keep = minf(e.speed_keep, 0.6)


## ECO DO VAZIO: o golpe volta sozinho, onde o rival estiver.
func _step_echoes() -> void:
	while not _echoes.is_empty() and float(_echoes[0].at) <= clock:
		var echo: Dictionary = _echoes.pop_front()
		var def := fighters[int(echo.d)]
		if def.down or def.sim.untouchable() or def.immune(clock):
			continue
		var result: EncounterResolver.Result = echo.result
		_apply_effect(result.defender, echo.d, echo.a)
		slashed.emit(echo.a, echo.d, result, chest_of(echo.d))


## COLAPSO (ADR-89): o golpe cheio implode, fere quem está perto e puxa para o ponto.
func _collapse(owner: int, point: Vector3) -> void:
	for i in fighters.size():
		var f := fighters[i]
		if allied(i, owner) or f.down or f.sim.untouchable() or f.immune(clock):
			continue
		var to := point - (f.sim.world_position() + f.sim.surface_up() * 0.9)
		if to.length() > COLLAPSE_RADIUS:
			continue
		_hurt(i, owner, 18.0, 18.0, &"blast")
		var up := f.sim.world_up()
		to -= up * to.dot(up)
		if to.length() > 1.5 and not f.crusher:
			f.sim.blast(to.normalized() * 9.0 + up * 3.0)
	perk_fired.emit(&"colapso", point)


## Resultado de um corte de espada na `zone`, com a aura do defensor e o multiplicador da carga.
static func slash_result(zone: int, shield_time: float, mult: float, rules: JoustRules) -> EncounterResolver.Result:
	var r := EncounterResolver.Result.new()
	if shield_time > 0.0:
		var perfect := shield_time <= rules.perfect_parry_window
		r.defender.outcome = EncounterResolver.Outcome.PERFECT_PARRY if perfect else EncounterResolver.Outcome.PARRIED
		r.attacker.outcome = r.defender.outcome
		# Quem bateu na aura balança e perde o controle por um instante (mais na perfeita).
		r.attacker.wobble = 0.2 if perfect else 0.1
		r.attacker.stagger = 0.6 if perfect else 0.3
		r.attacker.push = 3.0
		r.attacker.knockback = 0.5 if perfect else 0.3
		return r
	match zone:
		HitZones.Zone.HELMET:
			r.attacker.outcome = EncounterResolver.Outcome.CRIT
			r.defender.rider_damage = rules.sword_helmet_rider * mult
			r.defender.wobble = 0.22
			r.defender.knockback = 0.8
			r.defender.stagger = 0.4
		HitZones.Zone.CHEST:
			r.attacker.outcome = EncounterResolver.Outcome.CHEST
			r.defender.rider_damage = rules.sword_chest_rider * mult
			r.defender.bike_damage = rules.sword_chest_machine * mult
			r.defender.wobble = 0.16
			r.defender.knockback = 0.6
			r.defender.stagger = 0.3
		_:
			r.attacker.outcome = EncounterResolver.Outcome.BIKE
			r.defender.bike_damage = rules.sword_bike_machine * mult
			r.defender.wobble = 0.25
			r.defender.stagger = 0.5
	r.defender.push = rules.sword_push
	r.defender.outcome = r.attacker.outcome
	return r


# --- Bazuca (ADR-55) ----------------------------------------------------------------------------

## Dispara um foguete de `owner`. Lento (dá para ver e desviar) e explode no que tocar.
## O escudo voa rente à pista, ricocheteia nos muros e nos rivais e volta para a mão (ADR-137).
func throw_shield(owner: int, origin: Vector3, direction: Vector3, force: float) -> void:
	var atk := fighters[owner]
	if over or atk.down:
		return
	for d in discs:
		if int(d.owner) == owner:
			return
	var own := atk.rules_for(WeaponCatalog.SHIELD, rules)
	var track := atk.sim.track
	var at := track.locate(origin, atk.sim.s)
	var up := track.surface_normal(at.x, clampf(at.y, -track.half_width, track.limit_at(at.x)))
	var way := direction - up * direction.dot(up)
	way = way.normalized() if way.length() > 0.05 else atk.sim.forward_vector()
	if atk.aim_help:
		var best := deg_to_rad(DISC_AIM)
		for i in fighters.size():
			var f := fighters[i]
			if allied(i, owner) or f.down or f.sim.untouchable() or f.ghosted(clock) or chest_of(i).distance_to(origin) > own.disc_range:
				continue
			var to := _meet(i, origin, own.disc_speed) - origin
			to -= up * to.dot(up)
			var half := track.project(origin + to * 0.5, at.x)
			if not track.twisted and track.closed_middle() and absf(half.y) > track.half_width:
				continue  # do outro lado do miolo: o disco bateria no muro
			if track.walled and track.blocks(origin, origin + to):
				continue
			if to.length() > 1.0 and direction.angle_to(to) < best:
				best = direction.angle_to(to)
				way = to.normalized()
	if atk.guard != null:
		atk.guard.away = true
		atk.guard.open = false
	discs.append({"pos": origin, "vel": way * own.disc_speed, "up": up, "s": at.x, "owner": owner, "force": force, "left": own.disc_range,
			"high": maxf(DISC_HEIGHT, (origin - track.to_world(at.x, at.y)).dot(up)), "bounces": own.disc_bounces, "back": false, "hit": [], "age": 0.0, "count": 0, "last": -1.0})
	disc_thrown.emit(owner, origin)


## Onde o peito de `i` vai estar quando algo a `speed` m/s sair de `from` ao encontro dele, seguindo a curva da pista.
func _meet(i: int, from: Vector3, speed: float) -> Vector3:
	var sim := fighters[i].sim
	var now := chest_of(i)
	var way := sim.forward_vector() * sim.speed * sim.pace
	var along := way.dot(sim.track.tangent(sim.s))
	var at := now
	for k in 5:
		var t := minf(from.distance_to(at) / speed, 1.6)
		if sim.mode != BikeSim.Mode.TRACK or not sim.track.closed_middle() and not sim.track.walled:
			at = now + way * t
		else:
			at = now + sim.track.to_world(sim.track.wrap_s(sim.s + along * t), sim.x) - sim.track.to_world(sim.s, sim.x)
	return at


func _step_discs(delta: float) -> void:
	if discs.is_empty():
		return
	var alive: Array[Dictionary] = []
	for d in discs:
		var atk := fighters[int(d.owner)]
		d.age = float(d.age) + delta
		if over or atk.down or float(d.age) > DISC_LIFE:
			_catch(d)
			continue
		var own := atk.rules_for(WeaponCatalog.SHIELD, rules)
		var from: Vector3 = d.pos
		var home := chest_of(int(d.owner))
		if d.back:
			var to_home := home - from
			var pace := own.disc_speed + atk.sim.speed * 0.6
			if to_home.length() < DISC_CATCH + pace * delta:
				_catch(d)
				continue
			d.vel = to_home.normalized() * pace
		var to: Vector3 = from + (d.vel as Vector3) * delta
		to = _glide(d, to, delta)
		d.left = float(d.left) - from.distance_to(to)
		d.pos = to
		for i in fighters.size():
			var f := fighters[i]
			if allied(i, d.owner) or f.down or f.sim.untouchable() or f.ghosted(clock) or (d.hit as Array).has(i):
				continue
			var center := f.sim.world_position() + f.sim.surface_up() * 0.95
			var near := Geometry3D.get_closest_point_to_segment(center, from, to)
			if near.distance_to(center) > DISC_RADIUS + f.body_reach + maxf(f.hull.x, 0.0) + atk.assist_shot_reach:
				continue
			(d.hit as Array).append(i)
			d.last = d.age
			var kept := _disc_strike(d, i, near)
			if not d.back:
				if kept:
					_turn_back(d)
				else:
					_ricochet(d, near, f.sim.surface_up())
			break
		if not d.back and float(d.left) <= 0.0:
			_turn_back(d)
		alive.append(d)
	discs = alive


## Segue o relevo da pista e bate nos muros. No platô da Serra não há muro: segue até virar.
func _glide(d: Dictionary, to: Vector3, delta: float) -> Vector3:
	var track := fighters[int(d.owner)].sim.track
	var at := track.locate(to, d.s)
	d.s = at.x
	d.high = move_toward(float(d.high), DISC_HEIGHT, 6.0 * delta)
	if track.walled and (at.y <= track.wall_from or track.lift_at(at.x) < 0.5):
		return _glide_walled(d, to, track)
	if track.field != null and at.y < -track.half_width and (not track.closed_middle() or not track.field.guarded(at.x)
			or track.project(d.pos).y < -track.half_width):
		d.up = Vector3.UP
		to.y = maxf(to.y, track.field.height(to.x, to.z) + DISC_HEIGHT) if track.field.solid(to.x, to.z) else to.y
		return to
	var edge := track.limit_at(at.x) - 0.4
	var out := track.side_at(at.x, at.y)
	var x := clampf(at.y, -edge if track.closed_middle() else -INF, edge)
	if x != at.y and not d.back:
		var side := out * signf(at.y)
		var vel: Vector3 = d.vel
		if vel.dot(side) > 0.0:
			d.vel = vel - side * 2.0 * vel.dot(side)
			_ricochet(d, track.to_world(at.x, x) + track.surface_normal(at.x, x) * float(d.high), track.surface_normal(at.x, x))
	var up := track.surface_normal(at.x, x)
	d.up = up
	if not d.back:  # deita o rumo no chão, sem perder velocidade
		var v: Vector3 = d.vel
		var flat := v - up * v.dot(up)
		if flat.length() > 0.1:
			d.vel = flat.normalized() * v.length()
	return track.to_world(at.x, x) + up * float(d.high)


## Entre as paredes da LINHA ZERO (ADR-164): bate em todas elas, no corredor e nos túneis.
func _glide_walled(d: Dictionary, to: Vector3, track: RingTrack) -> Vector3:
	to.y = track.height(0.0) + float(d.high)
	d.up = Vector3.UP
	if d.back:
		return to
	var vel: Vector3 = d.vel
	var kept := track.keep(d.pos, to, 0.4)
	if not kept.is_equal_approx(to):
		var out := (kept - to).normalized()
		if vel.dot(out) < 0.0:
			vel -= out * 2.0 * vel.dot(out)
			d.vel = vel
			_ricochet(d, kept, Vector3.UP)
			vel = d.vel
		to = kept
	var flat := Vector3(vel.x, 0.0, vel.z)
	if flat.length() > 0.1:
		d.vel = flat.normalized() * vel.length()
	return to


## Gasta um ricochete e procura o próximo rival; sem mais nenhum, volta.
func _ricochet(d: Dictionary, point: Vector3, up: Vector3) -> void:
	d.count = int(d.count) + 1
	disc_bounced.emit(int(d.owner), point)
	if int(d.bounces) <= 0:
		_turn_back(d)
		return
	d.bounces = int(d.bounces) - 1
	var next := _nearest_rival(int(d.owner), point, DISC_SEEK, d.hit)
	if next >= 0:
		var speed := (d.vel as Vector3).length()
		var to := _meet(next, point, speed) - point
		to -= up * to.dot(up)
		if to.length() > 0.5:
			d.vel = to.normalized() * speed
	elif not (d.hit as Array).is_empty():
		_turn_back(d)  # já acertou e não há mais ninguém perto


## Na volta pode pegar quem já levou, menos o que acabou de levar: seria dano dobrado de graça.
func _turn_back(d: Dictionary) -> void:
	d.back = true
	d.force = float(d.force) * 0.5
	d.hit = (d.hit as Array).slice(-1) if float(d.last) >= 0.0 and float(d.age) - float(d.last) < 0.5 else []


## O disco pegou `i`. Verdadeiro se ele se defendeu: aí o disco volta na hora.
func _disc_strike(d: Dictionary, i: int, point: Vector3) -> bool:
	var owner := int(d.owner)
	var def := fighters[i]
	if def.immune(clock):
		slash_parried.emit(owner, i, false, point)
		return true
	var own := fighters[owner].rules_for(WeaponCatalog.SHIELD, rules)
	var aura := def.shield_now()
	if aura > 0.0:
		var perfect := aura <= rules.perfect_parry_window
		if perfect:
			_perfect_parry(i)
			if def.counter_time > 0.0:
				def.counter_until = clock + def.counter_time
		_gain(i, float(rules.focus_gain_defend[EncounterResolver.Outcome.PERFECT_PARRY if perfect else EncounterResolver.Outcome.PARRIED]))
		slash_parried.emit(owner, i, perfect, point)
		return true
	var kept := _blocked(i, owner, &"bullet") > 0.0
	var force := float(d.force) * (1.0 + own.disc_gain * int(d.count))
	var e := EncounterResolver.Effect.new()
	e.outcome = EncounterResolver.Outcome.CHEST
	e.rider_damage = own.disc_rider * force
	e.bike_damage = own.disc_bike * force
	e.push = 4.0 * force
	e.wobble = 0.35 * minf(force, 1.2)
	e.stagger = 0.45 * minf(force, 1.2)
	e.speed_keep = lerpf(1.0, 0.8, minf(force, 1.0))
	e.knockback = 0.25 * minf(force, 1.0)
	_apply_effect(e, i, owner, &"bullet")
	_skill_hit(owner)
	_gain(owner, 0.1 * minf(force, 1.0))
	disc_hit.emit(owner, i, force, point)
	return kept


func _catch(d: Dictionary) -> void:
	var atk := fighters[int(d.owner)]
	if atk.guard != null:
		atk.guard.away = false
	disc_caught.emit(int(d.owner), chest_of(int(d.owner)))


func fire_rocket(owner: int, origin: Vector3, direction: Vector3) -> void:
	if over or fighters[owner].down:
		return
	direction = magnet(owner, origin, direction.normalized(), WeaponCatalog.BAZOOKA)
	rockets.append({"pos": origin, "vel": direction.normalized() * fighters[owner].rules_for(WeaponCatalog.BAZOOKA, rules).rocket_speed, "owner": owner, "traveled": 0.0})
	rocket_fired.emit(owner, origin, direction.normalized())


func _step_rockets(delta: float) -> void:
	_step_pending_blasts(delta)
	if over:
		rockets.clear()
	if rockets.is_empty():
		return
	var alive: Array[Dictionary] = []
	for r: Dictionary in rockets:
		var from: Vector3 = r.pos
		if fighters[int(r.owner)].has_perk(&"teleguiado"):
			_home(r, delta)
		var to: Vector3 = from + (r.vel as Vector3) * delta
		var hit := _rocket_hit(from, to, int(r.owner))
		if hit.size() > 0:
			_rocket_blast(int(r.owner), hit[0], int(hit[1]))
			continue
		r.pos = to
		r.traveled = float(r.traveled) + (to - from).length()
		if float(r.traveled) >= rules.rocket_range:
			_rocket_blast(int(r.owner), to, -1)
			continue
		alive.append(r)
	rockets = alive


## FOGUETE TELEGUIADO (ADR-73): vira até HOMING_TURN° por s. Trava no rival mais perto do
## rumo dele e só troca se esse cair.
func _home(r: Dictionary, delta: float) -> void:
	var vel: Vector3 = r.vel
	var dir := vel.normalized()
	var best := int(r.get("target", -1))
	var best_angle := deg_to_rad(60.0)
	if best >= 0 and not fighters[best].down and not fighters[best].sim.untouchable():
		best_angle = dir.angle_to(chest_of(best) - (r.pos as Vector3))
		if best_angle > deg_to_rad(100.0):
			return  # passou do alvo: segue reto
	else:
		best = -1
		r.erase("target")
	for i in fighters.size():
		if best >= 0 and r.has("target"):
			break
		if allied(i, int(r.owner)) or fighters[i].down or fighters[i].sim.untouchable():
			continue
		var to := chest_of(i) - (r.pos as Vector3)
		if to.length() < 180.0 and dir.angle_to(to) < best_angle:
			best_angle = dir.angle_to(to)
			best = i
	if best < 0:
		return
	r["target"] = best
	if best_angle < 0.001:
		return
	var want := (chest_of(best) - (r.pos as Vector3)).normalized()
	r.vel = dir.slerp(want, minf(1.0, deg_to_rad(HOMING_TURN) * delta / best_angle)) * vel.length()


## O foguete bateu: a explosão dele e o que as melhorias soltam junto (ADR-73).
func _rocket_blast(owner: int, point: Vector3, direct: int) -> void:
	explode(owner, point, direct)
	var atk := fighters[owner]
	var radius := atk.rules_for(WeaponCatalog.BAZOOKA, rules).blast_radius
	if atk.has_perk(&"terra_arrasada"):
		fires().scatter(owner, point, radius, clock, atk.sim.track, atk.rules_for(WeaponCatalog.FIRE, rules))
	if atk.has_perk(&"cacho"):
		for k in 4:
			var a := TAU * k / 4.0 + _rng.randf_range(-0.3, 0.3)
			_pending_blasts.append({"t": 0.18 + 0.09 * k, "owner": owner, "point": point + Vector3(cos(a), 0.0, sin(a)) * radius * 0.7,
					"power": 0.4, "radius": radius * 0.6})


# --- Nuke (ADR-92) --------------------------------------------------------------------------------

const NUKE_CHASE := 24.0  ## m/s: BOMBA VIVA

## Apertaram o botão: a bomba já vem.
func call_nuke(owner: int, point: Vector3, age: float = 0.0) -> void:
	if over or fighters[owner].down:
		return
	var delay := fighters[owner].rules_for(WeaponCatalog.NUKE, rules).nuke_delay
	var at := NukeState.ground(fighters[0].sim.track, point)
	nukes.append({"owner": owner, "point": at, "left": maxf(0.05, delay - age), "delay": delay})
	nuke_called.emit(owner, at)
	for i in fighters.size():
		if not allied(i, owner):
			_let_go(i)


## Cai um pouco mais; devolve as que chegaram ao chão.
func _drop_nukes(delta: float) -> Array[Dictionary]:
	var landed: Array[Dictionary] = []
	for n in nukes:
		n.left = float(n.left) - delta
		if fighters[int(n.owner)].has_perk(&"bomba_viva"):
			var prey := _nearest_rival(int(n.owner), n.point, 60.0)
			if prey >= 0:
				var goal := fighters[prey].sim.world_position()
				n.point = NukeState.ground(fighters[0].sim.track, (n.point as Vector3).move_toward(goal, NUKE_CHASE * delta))
		if float(n.left) <= 0.0:
			landed.append(n)
	return landed


func _step_nukes(delta: float) -> void:
	if over:
		nukes.clear()
	for n in _drop_nukes(delta):
		nukes.erase(n)
		var owner := int(n.owner)
		var atk := fighters[owner]
		var own := atk.rules_for(WeaponCatalog.NUKE, rules)
		var track := atk.sim.track
		var point: Vector3 = (n.point as Vector3) + NukeState.up(track, n.point) * 0.3
		explode(owner, point, -1, 1.0, -1.0, WeaponCatalog.NUKE)
		nuked.emit(owner, point)
		if atk.has_perk(&"inverno"):
			fires().scatter(owner, point, own.blast_radius, clock, atk.sim.track, atk.rules_for(WeaponCatalog.FIRE, rules))
		if atk.has_perk(&"mirv"):
			for k in 5:
				var a := TAU * k / 5.0 + _rng.randf_range(-0.2, 0.2)
				_pending_blasts.append({"t": 0.35 + 0.14 * k, "owner": owner, "point": NukeState.around(track, point, a, own.blast_radius * 0.9) + NukeState.up(track, point) * 0.3 if track.twisted or track.walled
						else point + Vector3(cos(a), 0.0, sin(a)) * own.blast_radius * 0.9,
						"power": 0.45, "radius": own.blast_radius * 0.6, "weapon": WeaponCatalog.NUKE})


func _step_pending_blasts(delta: float) -> void:
	if over:
		_pending_blasts.clear()
	var due: Array[Dictionary] = []
	for b in _pending_blasts:
		b.t -= delta
		if b.t <= 0.0:
			due.append(b)
	for b in due:
		_pending_blasts.erase(b)
		explode(b.owner, b.point, -1, b.power, b.radius, b.get("weapon", WeaponCatalog.BAZOOKA))


## [ponto, quem levou em cheio (-1 = chão/muro)] ou [] se passou livre.
func _rocket_hit(from: Vector3, to: Vector3, owner: int) -> Array:
	for i in fighters.size():
		var f := fighters[i]
		if allied(i, owner) or f.down or f.sim.untouchable():
			continue
		var inv := f.sim.pose().affine_inverse()
		var reach := fighters[owner].assist_shot_reach if owner >= 0 and owner < fighters.size() else 0.0
		var zone_hit := HitZones.first_hit(f.zone_space(inv * from), f.zone_space(inv * to), reach)
		if zone_hit[0] != HitZones.Zone.NONE:
			return [from.lerp(to, float(zone_hit[1])), i]
		var center := f.sim.world_position() + f.sim.surface_up() * 0.9
		if Geometry3D.get_closest_point_to_segment(center, from, to).distance_to(center) < 1.1 + f.body_reach + reach:
			return [Geometry3D.get_closest_point_to_segment(center, from, to), i]
	var track := fighters[0].sim.track
	if track.twisted:
		return [to, -1] if track.blocks(from, to) else []
	if track.walled and track.blocks(from, to):
		return [track.clip(from, to), -1]
	var t := track.project(to)
	if absf(t.y) <= track.half_width + 1.0 and to.y <= track.ground_at(t.x, t.y) + 0.05 or track.wall_point(to).z < -0.02:
		return [to, -1]  # chão
	if t.y > track.half_width + 1.0 and to.y <= track.bank_height + 1.2:
		return [to, -1]  # parapeito de fora
	var field := track.field
	if field != null and t.y < -track.half_width and field.solid(to.x, to.z) and to.y <= field.height(to.x, to.z) + 0.05:
		return [to, -1]  # neve do platô (ADR-62)
	return []


## Explosão: quem estiver a até `blast_radius` leva dano (mais perto, mais) e voa. Quem atirou
## não se machuca; quem está no boost é imortal (ADR-48).
## `power` e `radius` (m) servem às explosões menores das melhorias; −1 = o raio de `weapon`.
func explode(owner: int, point: Vector3, direct: int = -1, power: float = 1.0, radius: float = -1.0,
		weapon: StringName = WeaponCatalog.BAZOOKA) -> void:
	var own := fighters[owner].rules_for(weapon, rules)
	if radius <= 0.0:
		radius = own.blast_radius
	last_blast_radius = radius
	exploded.emit(owner, point)
	gadgets().blast(owner, point, radius)
	for i in fighters.size():
		var f := fighters[i]
		if allied(i, owner) or f.down or f.sim.untouchable() or f.immune(clock):
			continue
		var center := f.sim.world_position() + f.sim.surface_up() * 0.9
		var d := center.distance_to(point)
		if d > radius and i != direct:
			continue
		if i != direct and f.sim.track.walled and f.sim.track.blocks(point, center):
			continue  # a parede segura a explosão (ADR-164)
		var k := 1.0 - clampf(d / radius, 0.0, 1.0)
		if i == direct:
			k = own.blast_direct
		k = maxf(k, 0.15)
		var from := point if i != direct else fighters[owner].sim.world_position()
		_let_go(i)
		var held := _blocked(i, owner, &"blast", weapon, from)
		_hurt(i, owner, own.blast_rider * k * power, own.blast_machine * k * power, &"blast", weapon, from)
		# Para longe do ponto e para cima. O lado conta menos (a moto não sai da pista voando).
		var away := center - point
		var up := f.sim.world_up()
		away -= up * away.dot(up)
		if away.length() < 0.2:
			away = f.sim.forward_vector()
		away = away.normalized()
		var push := away * own.blast_push * minf(k, 1.0) * sqrt(power)
		if f.sim.mode == BikeSim.Mode.TRACK:
			var side := f.sim.track.outward(f.sim.s)
			push -= side * push.dot(side) * 0.65
		push += up * own.blast_lift * clampf(k, 0.5, 1.0) * sqrt(power)
		push *= 1.0 - held
		f.sim.blast(push)
		f.fall_push = push * 1.4 + f.sim.forward_vector() * f.sim.speed * 0.5 + up * 5.0
		blasted.emit(owner, i, k, point)


# --- Onda no chão (ADR-115) ---------------------------------------------------------------------

## O chão estoura em (`s`, `x`) e uma onda corre pelo asfalto até `reach` m. Pega cada um uma vez. A aura
## segura; quem está no ar, ou noutro andar da fita, não sente.
func quake(owner: int, s: float, x: float, reach: float) -> void:
	if over:
		return
	quakes.append({"owner": owner, "s": s, "x": x, "r": 0.0, "reach": reach, "done": []})
	quake_started.emit(owner, fighters[owner].sim.track.to_world(s, x))


func _step_quakes(delta: float) -> void:
	for q: Dictionary in quakes:
		q.r = minf(float(q.reach), float(q.r) + QUAKE_SPEED * delta)
		for i in fighters.size():
			var f := fighters[i]
			if (q.done as Array).has(i) or allied(i, q.owner) or f.down or f.sim.mode != BikeSim.Mode.TRACK or f.sim.untouchable():
				continue
			var length := f.sim.track.length()
			var away := Vector2(wrapf(f.sim.s - float(q.s), -length * 0.5, length * 0.5), f.sim.x - float(q.x)).length()
			if away > float(q.r):
				continue
			(q.done as Array).append(i)
			if f.immune(clock):
				continue
			var point := f.sim.world_position() + f.sim.surface_up() * 0.6
			var shield := f.shield_now()
			if shield > 0.0:
				var perfect := shield <= rules.perfect_parry_window
				_gain(i, float(rules.focus_gain_defend.get(EncounterResolver.Outcome.PERFECT_PARRY if perfect else EncounterResolver.Outcome.PARRIED, 0.0)))
				if perfect:
					_perfect_parry(i)
				quake_parried.emit(i, perfect, point)
				continue
			var k := lerpf(1.0, 0.5, away / float(q.reach))
			_hurt(i, q.owner, rules.quake_rider * k, rules.quake_machine * k, &"blast")
			f.sim.apply_impact(0.0, 0.6 * k, 0.8 * k, 1.0 - 0.3 * k)
			quake_hit.emit(q.owner, i, point)
	quakes = quakes.filter(func(q: Dictionary) -> bool: return float(q.r) < float(q.reach))


# --- Salto da fenda e queda do mapa (ADR-52, ADR-62) ---------------------------------------------

## Lê o que aconteceu com cada moto neste passo (saltos, pousos, quedas do mapa) e cobra o dano.
func _step_jump_events() -> void:
	for i in fighters.size():
		var f := fighters[i]
		if f.sim.events.is_empty():
			continue
		var at := f.sim.world_position() + f.sim.world_up() * 0.5
		var safe := f.immune(clock) or f.down
		for ev: StringName in f.sim.events:
			match ev:
				&"launch":
					launched.emit(i, at)
				&"fall":
					if not safe:
						_hurt(i, -1, rules.fall_rider, rules.fall_machine, &"fall")
					if f.burning(clock):
						f.burn_until = -1.0
					fell.emit(i, f.sim.fall_point)
				&"respawn":
					respawned.emit(i, f.sim.world_position())
				&"hard_land", &"crooked_land", &"smash", &"land":
					if not safe:
						match ev:
							&"hard_land":
								_hurt(i, -1, 0.0, rules.hard_land_machine, &"fall")
							&"crooked_land":
								_hurt(i, -1, rules.crooked_land_rider, rules.crooked_land_machine, &"fall")
							&"smash":
								_hurt(i, -1, 0.0, rules.smash_machine, &"fall")
					landed.emit(i, ev, at)


## Dano, empurrão para longe do outro e aviso ao visual de quem sofreu.
func _apply_effect(e: EncounterResolver.Effect, me_index: int, other_index: int, kind: StringName = &"melee", by: StringName = &"") -> void:
	var me := fighters[me_index]
	var other := fighters[other_index]
	if me.immune(clock):
		return  # imortal no boost (ADR-48)
	if e.outcome == EncounterResolver.Outcome.COLLISION and by != WeaponCatalog.SHIELD:
		kind = &"collision"
	var held := _blocked(me_index, other_index, kind, by)
	_hurt(me_index, other_index, e.rider_damage, e.bike_damage, kind, by)
	if held > 0.0:  # o tranco também fica no escudo (ADR-136)
		for field: StringName in [&"rider_damage", &"bike_damage", &"push", &"wobble", &"stagger", &"knockback"]:
			e.set(field, float(e.get(field)) * (1.0 - held))
		e.speed_keep = lerpf(e.speed_keep, 1.0, held)
	var away := signf(me.sim.x - other.sim.x)
	if away == 0.0:
		away = 1.0 if me_index < other_index else -1.0
	me.sim.apply_impact(away * e.push, e.wobble, e.stagger, e.speed_keep)
	if me.node.has_method("on_impact"):
		me.node.call("on_impact", e, other.node.global_position + Vector3.UP if other.node.is_inside_tree() else Vector3.ZERO)


## Quanto falta para o bastonete quebrado se refazer: 0 = acabou de quebrar, 1 = pronto (ADR-102).
func lance_regen_part(index: int) -> float:
	var f := fighters[index]
	return clampf(f.broken_for / _lance_regen(f), 0.0, 1.0) if f.lance.broken else 1.0


func lance_regen_left(index: int) -> float:
	var f := fighters[index]
	return maxf(0.0, _lance_regen(f) - f.broken_for) if f.lance.broken else 0.0


func _lance_regen(f: Fighter) -> float:
	if f.has_perk(&"descartavel"):
		return rules.lance_regen_spare
	return rules.lance_regen if f.aim_help else rules.lance_regen_rival


## Lança quebrada: se refaz sozinha com o tempo; passar rente ao escudeiro (muro externo) dá uma na hora.
func _check_racks(index: int) -> void:
	var f := fighters[index]
	if not f.lance.broken or f.down or over:
		f.broken_for = 0.0
		return
	f.broken_for += _dt
	if f.broken_for >= _lance_regen(f):
		f.lance.rearm()
		rearmed.emit(index, f.sim.world_position() + f.sim.world_up() * 1.2)
		return
	var sim := f.sim
	if sim.x < rack_x(sim.track) - rules.rack_lane:
		return
	for s: float in rack_positions(sim.track):
		var d := absf(wrapf(s - sim.s, -sim.track.length() * 0.5, sim.track.length() * 0.5))
		if d < rules.rack_reach:
			f.lance.rearm()
			rearmed.emit(index, sim.track.to_world(s, rack_x(sim.track)) + sim.track.up_at(s) * 1.2)
			return


func _push_health() -> void:
	for f: Fighter in fighters:
		if f.node.has_method("set_health"):
			f.node.call("set_health", maxf(0.0, f.rider) / f.max_rider, maxf(0.0, f.machine) / f.max_machine)


func _check_end() -> void:
	if over:
		return
	for i in fighters.size():
		var f := fighters[i]
		if not f.down and (f.unseated or f.rider <= 0.0 or f.machine <= 0.0):
			if f.has_perk(&"fenix") and not f.phoenix_used:
				_rise(i)
				continue
			f.down = true
			if f.fall_push == Vector3.ZERO:
				f.fall_push = f.sim.forward_vector() * f.sim.speed * 0.6 + f.sim.world_up() * 2.0
			# O fim de cada um é físico: o piloto voa da moto e a moto desliza ou rodopia (ADR-35).
			if i == 0:
				f.node.call("fall", f.fall_push)
			else:
				f.node.set("eliminated", true)
				if f.node.has_method("throw_rider"):
					f.node.call("throw_rider", f.fall_push)
			eliminated.emit(i)
			if f.last_hit_by >= 0 and f.last_hit_by != i and not fighters[f.last_hit_by].down:
				_kill_perks(f.last_hit_by, f)
	if endless or not _is_over():
		return
	var player_down := fighters[0].down
	over = true
	slow_active = false
	player_won = not player_down
	_end_slow_until = Time.get_ticks_msec() + END_SLOW_MS
	finished.emit(player_won)


## A luta acaba quando o jogador cai ou não sobra rival.
func _is_over() -> bool:
	return fighters[0].down or alive_rivals().is_empty()


const PHOENIX_LIFE := 0.25


## FÊNIX (ADR-73): cairia, mas levanta com 25% da vida (ADR-176), empurrando quem está perto.
func _rise(index: int) -> void:
	var f := fighters[index]
	f.phoenix_used = true
	f.unseated = false
	f.fall_push = Vector3.ZERO
	f.burn_until = -1.0
	f.rider = f.max_rider * PHOENIX_LIFE
	f.machine = maxf(f.machine, f.max_machine * PHOENIX_LIFE)
	_free(f)
	explode(index, f.sim.world_position() + f.sim.world_up() * 0.5, -1, 0.35, 10.0)
	perk_fired.emit(&"fenix", f.sim.world_position() + f.sim.world_up())


## `owner` derrubou `victim` (ADR-73).
func _kill_perks(owner: int, victim: Fighter) -> void:
	var me := fighters[owner]
	if me.has_perk(&"ferro_velho"):
		me.heal(0.0, 25.0)
	if me.has_perk(&"folego"):
		me.heal(15.0, 0.0)
	if me.has_perk(&"frenesi"):
		me.frenzy_until = clock + 6.0
	if me.has_perk(&"reacao"):
		_pending_blasts.append({"t": 0.25, "owner": owner, "point": victim.sim.world_position() + victim.sim.world_up() * 0.8, "power": 0.7, "radius": 12.0})


## O jogador trocou de arma (TROCA RÁPIDA, ADR-73).
func weapon_swapped() -> void:
	if fighters[0].has_perk(&"troca_rapida"):
		fighters[0].swap_until = clock + 3.0


func _hit_stop() -> void:
	_hit_stop_until = Time.get_ticks_msec() + HIT_STOP_MS


## Escala de tempo em tempo real: hit-stop > fim > câmera lenta do jogador > normal.
func _process(_delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real_dt := clampf((now_usec - _last_usec) / 1e6, 0.0, 0.1)
	_last_usec = now_usec
	if slow_active:
		var me := fighters[0]
		var part := minf(_slow_left, rules.focus_drain_per_second * real_dt / SkillCatalog.slow_stretch(me.perks))
		_slow_left -= part
		energy = maxf(0.0, energy - part * me.skill_cost)
		if _slow_left <= 0.0:
			slow_active = false
	var now := Time.get_ticks_msec()
	if now < _hit_stop_until:
		Engine.time_scale = HIT_STOP_SCALE
		return
	var target := 1.0
	if now < _end_slow_until or slow_active:
		target = rules.focus_time_scale
	var rate := 10.0 if target < _time_scale else 4.0
	_time_scale = lerpf(_time_scale, target, 1.0 - exp(-rate * real_dt))
	Engine.time_scale = _time_scale
