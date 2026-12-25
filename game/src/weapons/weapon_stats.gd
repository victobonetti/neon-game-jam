class_name WeaponStats
extends RefCounted
## Métricas das armas num lugar só (ADR-73): dano, cadência, pente, recarga, alcance.
## - `TABLE` é a única fonte dos números. `JoustRules` lê daqui; as chaves têm o nome do campo lá.
## - `rules_for` devolve as regras de UMA arma já com as melhorias do jogador (os rivais seguem
##   nas regras base).
## - `lines` transforma isso nas linhas que as cartas mostram, e `compare` no antes e depois.

const TABLE := {
	## BASTONETE MEDIEVAL: dano = hit_base + hit_speed_bonus × velocidade (0 a 1)
	&"lanca": {
		"lance_length": 4.55,  ## m da mão à ponta
		"hit_base": 26.0,  ## no piloto (peito)
		"hit_speed_bonus": 28.0,  ## a mais com o atacante na velocidade máxima
		"crit_multiplier": 1.8,  ## capacete
		"arm_multiplier": 0.5,  ## raspão no braço
		"bike_hit_multiplier": 0.6,  ## golpe na moto (lança cansada: segurar direto não compensa)
		"wheel_multiplier": 0.35,  ## golpe na roda (pouco dano, muita derrapagem)
		"lance_fatigue_start": 3.2,  ## s nivelada até a ponta começar a pesar
		"lance_wobble": 0.5,  ## graus de tremor base (cresce com fadiga e velocidade)
		"thrust_reach": 1.4,  ## m que a haste telescópica se estica na estocada (ADR-119)
	},
	## ESPADA DE LUZ
	&"espada": {
		"sword_length": 3.2,  ## m da mão à ponta: enorme
		"sword_charge_time": 1.7,  ## s raspando no chão para carregar de 0 a 100%
		"sword_charge_min_speed": 8.0,  ## m/s: abaixo disso a ponta não raspa de verdade
		"sword_windup": 0.13,  ## s: a lâmina sobe e passa por cima do ombro
		"sword_active": 0.2,  ## s: desce pela frente, cortando
		"sword_recover": 0.3,  ## s: volta a raspar
		"sword_cooldown": 0.12,  ## s depois de voltar, antes do próximo golpe
		"sword_parried_recover": 0.9,  ## s a mais travado quando a aura apara
		"sword_spin_time": 0.4,  ## s de cada volta do giro, com o ataque seguro (ADR-106)
		"sword_spin_mult": 0.7,  ## dano de cada volta: o de um golpe sem carga
		"sword_spin_turns": 4,  ## voltas seguidas até o braço cansar (ADR-124)
		"sword_spin_rest": 0.3,  ## s a mais para voltar quando cansa
		"sword_reach_in": 0.7,  ## m: o corte pega à esquerda a partir daqui (centro da moto adversária)
		"sword_reach_out": 3.3,  ## m: até aqui à esquerda
		"sword_reach_front": 3.4,  ## m à frente do centro
		"sword_reach_back": 2.4,  ## m atrás do centro
		"sword_helmet_rider": 54.0,
		"sword_chest_rider": 42.0,
		"sword_chest_machine": 10.0,
		"sword_bike_machine": 38.0,
		"sword_charge_min_mult": 0.7,  ## dano sem carga
		"sword_charge_max_mult": 1.3,  ## dano com a lâmina cheia
		"sword_impact_bonus": 0.3,  ## fração a mais de dano e empurrão no choque mais rápido (ADR-118)
		"sword_push": 5.0,  ## m/s: o golpe empurra a moto para fora
		"sword_pierce": 0.0,  ## fração do dano que passa pela aura (a aparada perfeita segura tudo)
		"sword_rest_angle": 288.0,  ## graus da arma em repouso (`SwordState.ANGLE_REST`)
		"sword_sweep": false,  ## golpe deitado de 180° à frente em vez do vertical pela esquerda (ADR-94)
	},
	## BASTÃO TUNG TUNG: mesma mecânica da espada; só o que muda. Mais lento, bate mais forte e
	## joga longe; não corta balas; carrega sozinho.
	&"bastao": {
		"sword_charge_time": 2.5,
		"sword_windup": 0.17,
		"sword_recover": 0.35,
		"sword_cooldown": 0.17,
		"sword_spin_time": 0.5,
		"sword_spin_turns": 3,
		"sword_spin_rest": 0.4,
		"sword_reach_out": 3.1,
		"sword_helmet_rider": 62.0,
		"sword_chest_rider": 48.0,
		"sword_chest_machine": 12.0,
		"sword_bike_machine": 48.0,
		"sword_impact_bonus": 0.4,  ## o peso conta mais
		"sword_push": 9.0,
	},
	## MACHADO DO VAZIO (ADR-89): a mesma mecânica. Preparo longo e volta lenta, forte no alto; o vazio
	## atravessa a aura. Corta balas como a espada e carrega sozinho. Fica erguido, não raspa.
	## O golpe é deitado: varre os 180° da frente, da esquerda para a direita (ADR-94).
	&"machado": {
		"sword_length": 2.5,
		"sword_charge_time": 2.2,
		"sword_windup": 0.28,
		"sword_active": 0.22,
		"sword_sweep": true,
		"sword_reach_out": 3.4,  ## m: raio da varrida, do centro da moto
		"sword_recover": 0.52,
		"sword_cooldown": 0.34,
		"sword_spin_time": 0.85,
		"sword_spin_mult": 0.6,
		"sword_spin_turns": 3,
		"sword_spin_rest": 0.7,
		"sword_parried_recover": 1.1,
		"sword_helmet_rider": 48.0,
		"sword_chest_rider": 33.0,
		"sword_chest_machine": 10.0,
		"sword_bike_machine": 29.0,
		"sword_impact_bonus": 0.3,
		"sword_push": 3.0,
		"sword_pierce": 0.2,
		"sword_rest_angle": 231.0,
	},
	## PISTOLA
	&"pistola": {
		"gun_ammo": 6,  ## balas no pente
		"gun_cooldown": 0.28,  ## s entre tiros
		"gun_reload": 1.3,  ## s para recarregar sozinho quando esvazia
		"gun_damage_rider": 14.0,  ## peito
		"gun_damage_bike": 10.5,
		"gun_helmet_multiplier": 1.8,
		"gun_arm_multiplier": 0.6,
		"player_gun_spread": 0.45,  ## graus de erro do jogador
		"bullet_range": 200.0,  ## m até sumir
		"bullet_near": 25.0,  ## m com o dano cheio; vale para a metralhadora também (ADR-109)
		"bullet_far": 85.0,  ## m: daqui em diante sobra só `bullet_far_keep`
		"bullet_far_keep": 0.4,
	},
	## ESCOPETA REMENDADA (ADR-91): o dano por chumbo é sg_damage × gun_damage_*
	&"escopeta": {
		"sg_ammo": 2,  ## cartuchos
		"sg_cooldown": 0.12,  ## s entre os dois tiros: quase nada
		"sg_reload": 1.7,  ## s do malabarismo
		"sg_pellets": 9,  ## chumbos por tiro
		"sg_spread": 4.0,  ## graus: meia abertura do cone
		"sg_damage": 0.3,  ## × o da pistola (14 no peito → 4,2 por chumbo, 38 o tiro)
		"sg_near": 14.0,  ## m com o dano cheio
		"sg_range": 48.0,  ## m até o chumbo sumir
		"sg_far_keep": 0.3,  ## fração do dano no fim do alcance
	},
	## CHAMAS do escapamento
	&"rastro": {
		"fire_fuel_time": 8.0,  ## s de fogo com o tanque cheio (ADR-60: 3,5 → 8)
		"fire_regen_delay": 0.8,  ## s depois de soltar até o tanque voltar a encher
		"fire_regen": 0.25,  ## fração do tanque por s (4 s do vazio ao cheio)
		"fire_life": 5.0,  ## s de cada chama no chão
		"fire_radius": 1.3,  ## m de alcance de cada chama
		"fire_touch_rider": 8.0,  ## dano no contato (piloto)
		"fire_touch_machine": 6.0,
		"fire_touch_cooldown": 0.6,  ## s entre dois danos de contato no mesmo piloto
		"fire_burn_time": 3.0,  ## s queimando depois do último contato
		"fire_burn_rider": 4.5,  ## dano por s queimando
		"fire_burn_machine": 3.0,
		"fire_spray_range": 11.0,  ## m de alcance do jato
		"fire_spray_angle": 18.0,  ## graus de abertura (meia) do cone
		"fire_spray_width": 1.2,  ## m de largura do jato logo na boca
		"fire_spray_rider": 9.0,  ## dano por lambida (piloto)
		"fire_spray_machine": 6.0,
		"fire_spray_cooldown": 0.3,  ## s entre duas lambidas no mesmo piloto
	},
	## METRALHADORA: o dano por bala é mg_damage × gun_damage_*
	&"metralhadora": {
		"mg_ammo": 45,  ## balas no pente
		"mg_rate": 13.0,  ## balas por segundo segurando o gatilho
		"mg_reload": 2.4,  ## s para recarregar (demora)
		"mg_damage": 0.35,  ## dano de cada bala × o da pistola (14 no peito → 4,9)
		"mg_spread": 1.1,  ## graus de erro (mirando: × ads_spread_scale)
		"mg_heat_spread": 1.3,  ## graus a mais com o cano quente
		"mg_reserve_start": 2,  ## pentes de reserva no começo da luta (ADR-73)
		"mg_reserve_max": 4,  ## pentes de reserva que cabem
		"mg_crate_mags": 1,  ## pentes por caixa de munição
	},
	## BAZUCA
	&"bazuca": {
		"bazooka_reload": 4.0,  ## s com a bazuca na mão para pôr um foguete novo
		"bazooka_reserve_start": 0,  ## foguetes de reserva no começo da luta (ADR-73)
		"bazooka_crate_rockets": 1,  ## foguetes por caixa de munição
		"bazooka_reserve_max": 2,  ## foguetes de reserva (achados na pista)
		"rocket_speed": 140.0,  ## m/s (ADR-59: 75 → 140, mais rápido; ainda se vê o rastro)
		"rocket_range": 260.0,
		"rocket_spread": 0.4,  ## graus
		"blast_radius": 7.0,  ## m: todo mundo aqui dentro leva e voa
		"blast_rider": 34.0,  ## no centro; cai com a distância. São precisos três em cheio (ADR-124)
		"blast_machine": 38.0,
		"blast_direct": 1.25,  ## acerto em cheio: × isso
		"blast_push": 16.0,  ## m/s para longe da explosão
		"blast_lift": 11.0,  ## m/s para cima
	},
	## ESCUDO DE CHOQUE (ADR-136): força = quanto resta da reserva. Ela segura o dano da frente e multiplica
	## a batida, que cresce com a velocidade de quem bate.
	&"escudo": {
		"holo_time": 2.5,  ## s aberto até acabar
		"holo_peak": 0.24,  ## parte da reserva em que a força ainda é cheia (0,6 s)
		"holo_regen": 3.0,  ## s fechado, do zero ao cheio
		"holo_soak": 120.0,  ## dano segurado que gasta a reserva inteira
		"holo_block": 0.95,  ## do dano da frente, com a força cheia
		"holo_arc": 120.0,  ## graus de proteção à frente
		"holo_refund": 0.0,  ## parte da reserva que uma batida devolve
		"bash_rider": 42.0,  ## no piloto, à velocidade máxima
		"bash_bike": 36.0,
		"bash_speed": 58.0,  ## m/s em que a batida é inteira
		"bash_curve": 2.6,  ## 80 km/h fazem 3; 130, 12; 170, 25; 209, 42
		"bash_reach": 0.8,  ## m a mais para os lados
		"bash_keep": 0.7,  ## velocidade que sobra a quem bate
		"bash_push": 13.0,  ## m/s: o rival é jogado para o lado
		"disc_rider": 24.0,  ## arremessado (ADR-137), na ida; na volta, metade
		"disc_bike": 14.0,
		"disc_speed": 88.0,  ## m/s
		"disc_range": 130.0,  ## m até virar
		"disc_bounces": 3,  ## muros e rivais em que ricocheteia antes de voltar
		"disc_gain": 0.0,  ## dano a mais por ricochete
	},
	## NUKE (ADR-92): a mesma explosão da bazuca, com números próprios, que cai do céu.
	&"nuke": {
		"nuke_delay": 1.7,  ## s do botão até o chão
		"nuke_cooldown": 1.0,
		"nuke_start": 1,  ## bombas no começo da luta
		"nuke_max": 2,
		"nuke_crate": 1,  ## bombas por caixa
		"crate_every": 20.0,  ## s entre caixas: bomba é rara
		"blast_radius": 18.0,
		"blast_rider": 125.0,  ## a mais forte do jogo: rara, avisada e fura a couraça (ADR-109)
		"blast_machine": 140.0,
		"blast_push": 24.0,
		"blast_lift": 16.0,
	},
	## GRANADA DE LUZ (ADR-142)
	&"granada": {
		"flash_ammo": 2,
		"flash_kind": 0,  ## o tipo dela (FlashKind, ADR-158)
		"flash_rest": 0,  ## o tipo das que não são a da antimatéria
		"hole_power": 0,  ## força do buraco negro, de 1 a 3; 0 = não tem
		"flash_regen": 9.0,  ## s até cada uma voltar
		"flash_fuse": 0.15,  ## s entre a primeira batida e o estouro
		"flash_throw": 34.0,  ## m/s, somados aos da moto
		"flash_time": 2.5,  ## s cego olhando direto para ela
		"flash_radius": 60.0,  ## m
		"flash_bonus": 0.3,  ## dano a mais de todo golpe em quem está cego
		"flash_damage": 12.0,  ## só em quem está perto do estouro
		"flash_touch": 6.0,  ## m: esse perto; aí ela cega até de costas
	},
	## BESTA DE NEON (ADR-142): uma bala com peso. O dano é gun_damage_* × xb_min a 1, pela carga.
	&"besta": {
		"xb_charge": 0.8,  ## s até a carga cheia
		"xb_reload": 1.2,  ## s para rearmar
		"xb_min": 0.34,  ## parte do dano sem carga
		"xb_speed": 210.0,  ## m/s com a carga cheia
		"xb_drop": 13.0,  ## m/s² de queda
		"gun_damage_rider": 45.0,
		"gun_damage_bike": 34.0,
		"gun_helmet_multiplier": 1.8,
		"player_gun_spread": 0.0,
	},
	## DRONE CAÇADOR (ADR-142)
	&"drone": {
		"drone_parts": 0,  ## as cartas que ele já tem: só o visual (DroneForm, ADR-149)
		"drone_start": 1,
		"drone_max": 2,
		"drone_cooldown": 0.8,
		"drone_count": 1,  ## quantos saem por vez
		"drone_speed": 95.0,  ## m/s: mais que qualquer moto
		"drone_find": 25.0,  ## m em que gruda
		"drone_search": 5.0,  ## s voando sem achar ninguém
		"drone_time": 6.0,  ## s atirando
		"drone_rate": 0.4,  ## s entre tiros
		"drone_rider": 2.1,
		"drone_machine": 0.9,
		"drone_health": 20.0,  ## duas balas de pistola
		"crate_every": 16.0,
	},
}


## Armas que trocam números de outra pelos seus.
const VARIANTS: Array[StringName] = [&"bastao", &"machado", &"nuke", &"besta", &"drone"]


const OPS: Array[String] = ["=", "+", "*"]


## Regras da arma `id` com as próprias diferenças (`VARIANTS`) e os `mods` [[campo, op, valor], …].
## Sem nada a mudar, devolve a própria `base` (sem cópia).
static func rules_for(base: Resource, id: StringName, mods: Array = []) -> Resource:
	var own: Dictionary = TABLE[id] if VARIANTS.has(id) else {}
	if own.is_empty() and mods.is_empty():
		return base
	var r := base.duplicate()
	for field: String in own:
		r.set(field, own[field])
	for m: Array in in_order(mods):
		r.set(m[0], apply_op(r.get(m[0]), m[1], m[2]))
	return r


## As mesmas cartas dão sempre os mesmos números, em qualquer ordem (ADR-149): trocas primeiro, depois somas,
## depois multiplicações, da menor para a maior.
static func in_order(mods: Array) -> Array:
	if mods.size() < 2:
		return mods
	var out := mods.duplicate()
	out.sort_custom(func(a: Array, b: Array) -> bool:
		if a[1] != b[1]:
			return OPS.find(a[1]) < OPS.find(b[1])
		if a[0] != b[0]:
			return str(a[0]) < str(b[0])
		return float(a[2]) < float(b[2]))
	return out


static func apply_op(value: Variant, op: String, amount: Variant) -> Variant:
	match op:
		"+":
			return value + amount
		"*":
			return roundi(value * amount) if value is int else value * amount
	return amount  # "="


## Linhas da ficha: [{label, text, value, better}]. `value` serve para comparar; `better` = +1 se
## mais é melhor, −1 se menos é melhor, 0 se é só diferente.
static func lines(id: StringName, r: Resource) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match id:
		&"lanca":
			var top: float = (r.hit_base + r.hit_speed_bonus) * r.melee_scale
			out.append(_line("DANO", "%s a %s" % [num(r.hit_base * r.melee_scale), num(top)], top))
			out.append(_line("CAPACETE", num(top * r.crit_multiplier), top * r.crit_multiplier))
			out.append(_line("MOTO", num(top * r.bike_hit_multiplier), top * r.bike_hit_multiplier))
			out.append(_line("CADÊNCIA", LANCE_RATE, 1.0))
			out.append(_line("ALCANCE", "%s m" % num(r.lance_length + r.thrust_reach), r.lance_length + r.thrust_reach))
			out.append(_line("FÔLEGO", "%s s" % num(r.lance_fatigue_start), r.lance_fatigue_start))
			out.append(_line("REFAZ EM", "%s s" % num(r.lance_regen), r.lance_regen, -1))
		&"espada", &"bastao", &"machado":
			var cycle: float = r.sword_windup + r.sword_active + r.sword_recover + r.sword_cooldown
			var k: float = r.sword_charge_max_mult * r.melee_scale
			out.append(_line("DANO", "%s a %s" % [num(r.sword_chest_rider * r.sword_charge_min_mult * r.melee_scale), num(r.sword_chest_rider * k)], r.sword_chest_rider * k))
			out.append(_line("CAPACETE", num(r.sword_helmet_rider * k), r.sword_helmet_rider * k))
			out.append(_line("MOTO", num(r.sword_bike_machine * k), r.sword_bike_machine * k))
			out.append(_line("CADÊNCIA", "%s golpes/s" % num(1.0 / cycle), 1.0 / cycle))
			var spin: float = r.sword_chest_rider * r.sword_spin_mult * r.melee_scale
			out.append(_line("GIRO", "%s × %d voltas" % [num(spin), r.sword_spin_turns], spin * r.sword_spin_turns))
			out.append(_line("CARGA", "%s s" % num(r.sword_charge_time), r.sword_charge_time, -1))
			out.append(_line("ALCANCE", "%s m" % num(r.sword_reach_out), r.sword_reach_out))
			out.append(_line("VELOCIDADE", "+%d%%" % roundi(r.sword_impact_bonus * 100.0), r.sword_impact_bonus))
			if r.sword_pierce > 0.0:
				out.append(_line("FURA AURA", "%d%%" % roundi(r.sword_pierce * 100.0), r.sword_pierce))
			else:  # um ou outro: a carta tem seis linhas
				out.append(_line("EMPURRÃO", "%s m/s" % num(r.sword_push), r.sword_push))
		&"escudo":
			var ram: float = r.bash_rider * r.melee_scale
			out.append(_line("DANO", "até %s" % num(ram), ram))
			out.append(_line("ARREMESSO", num(r.disc_rider), r.disc_rider))
			out.append(_line("NA MOTO", "até %s" % num(r.bash_bike * r.melee_scale), r.bash_bike * r.melee_scale))
			out.append(_line("SEGURA", "%d%%" % roundi(r.holo_block * 100.0), r.holo_block))
			out.append(_line("DURA", "%s s" % num(r.holo_time), r.holo_time))
			out.append(_line("RECARGA", "%s s" % num(r.holo_regen), r.holo_regen, -1))
			out.append(_line("AGUENTA", num(r.holo_soak), r.holo_soak))
			out.append(_line("LEQUE", "%s°" % num(r.holo_arc), r.holo_arc))
			out.append(_line("ALCANCE", "+%s m" % num(r.bash_reach), r.bash_reach))
			out.append(_line("RICOCHETES", "%d" % r.disc_bounces, r.disc_bounces))
			if r.disc_gain > 0.0:
				out.append(_line("POR RICOCHETE", "+%d%%" % roundi(r.disc_gain * 100.0), r.disc_gain))
			if r.holo_refund > 0.0:
				out.append(_line("DEVOLVE", "%d%%" % roundi(r.holo_refund * 100.0), r.holo_refund))
		&"pistola":
			out.append(_line("DANO", num(r.gun_damage_rider), r.gun_damage_rider))
			out.append(_line("CAPACETE", num(r.gun_damage_rider * r.gun_helmet_multiplier), r.gun_damage_rider * r.gun_helmet_multiplier))
			out.append(_line("CADÊNCIA", "%s tiros/s" % num(1.0 / r.gun_cooldown), 1.0 / r.gun_cooldown))
			out.append(_line("DANO/S", num(r.gun_damage_rider / r.gun_cooldown), r.gun_damage_rider / r.gun_cooldown))
			out.append(_line("PENTE", "%d balas" % r.gun_ammo, r.gun_ammo))
			out.append(_line("RECARGA", "%s s" % num(r.gun_reload), r.gun_reload, -1))
			out.append(_line("ALCANCE", "%s m" % num(r.bullet_range), r.bullet_range))
			out.append(_line("CHEIO ATÉ", "%s m" % num(r.bullet_near), r.bullet_near))
		&"escopeta":
			var pellet: float = r.gun_damage_rider * r.sg_damage
			out.append(_line("DANO/TIRO", num(pellet * r.sg_pellets), pellet * r.sg_pellets))
			out.append(_line("CHUMBOS", "%d" % r.sg_pellets, r.sg_pellets))
			out.append(_line("NA MOTO", num(r.gun_damage_bike * r.sg_damage * r.sg_pellets), r.gun_damage_bike * r.sg_damage * r.sg_pellets))
			out.append(_line("CARTUCHOS", "%d" % r.sg_ammo, r.sg_ammo))
			out.append(_line("CADÊNCIA", "1 a cada %s s" % num(r.sg_cooldown), r.sg_cooldown, -1))
			out.append(_line("RECARGA", "%s s" % num(r.sg_reload), r.sg_reload, -1))
			out.append(_line("ALCANCE", "%s m" % num(r.sg_range), r.sg_range))
			out.append(_line("CHEIO ATÉ", "%s m" % num(r.sg_near), r.sg_near))
			out.append(_line("ABERTURA", "%s°" % num(r.sg_spread), r.sg_spread, -1))
		&"rastro":
			var per_second: float = r.fire_spray_rider / r.fire_spray_cooldown
			out.append(_line("DANO/S", "%s/s" % num(per_second), per_second))
			out.append(_line("PISAR NO FOGO", num(r.fire_touch_rider), r.fire_touch_rider))
			out.append(_line("QUEIMADURA", "%s/s por %s s" % [num(r.fire_burn_rider), num(r.fire_burn_time)], r.fire_burn_rider * r.fire_burn_time))
			out.append(_line("TANQUE", "%s s" % num(r.fire_fuel_time), r.fire_fuel_time))
			out.append(_line("RECARGA", "%s s" % num(1.0 / r.fire_regen), 1.0 / r.fire_regen, -1))
			out.append(_line("RASTRO DURA", "%s s" % num(r.fire_life), r.fire_life))
			out.append(_line("ALCANCE", "%s m atrás" % num(r.fire_spray_range), r.fire_spray_range))
		&"metralhadora":
			var hit: float = r.gun_damage_rider * r.mg_damage
			out.append(_line("DANO", num(hit), hit))
			out.append(_line("CAPACETE", num(hit * r.gun_helmet_multiplier), hit * r.gun_helmet_multiplier))
			out.append(_line("CADÊNCIA", "%s tiros/s" % num(r.mg_rate), r.mg_rate))
			out.append(_line("DANO/S", num(hit * r.mg_rate), hit * r.mg_rate))
			out.append(_line("PENTE", "%d balas" % r.mg_ammo, r.mg_ammo))
			out.append(_line("RECARGA", "%s s" % num(r.mg_reload), r.mg_reload, -1))
			out.append(_line("CHEIO ATÉ", "%s m" % num(r.bullet_near), r.bullet_near))
			out.append(_line("RESERVA", "%d de %d pentes" % [r.mg_reserve_start, r.mg_reserve_max], r.mg_reserve_start * 10 + r.mg_reserve_max))
			out.append(_line("PRECISÃO", "%s° a %s°" % [num(r.mg_spread), num(r.mg_spread + r.mg_heat_spread)], r.mg_spread + r.mg_heat_spread, -1))
		&"bazuca":
			out.append(_line("DANO", num(r.blast_rider * r.blast_direct), r.blast_rider * r.blast_direct))
			out.append(_line("NA MOTO", num(r.blast_machine * r.blast_direct), r.blast_machine * r.blast_direct))
			out.append(_line("EXPLOSÃO", "%s m" % num(r.blast_radius), r.blast_radius))
			out.append(_line("CADÊNCIA", "1 a cada %s s" % num(r.bazooka_reload), r.bazooka_reload, -1))
			out.append(_line("RESERVA", "%d de %d foguetes" % [r.bazooka_reserve_start, r.bazooka_reserve_max], r.bazooka_reserve_start * 10 + r.bazooka_reserve_max))
			out.append(_line("VELOCIDADE", "%s m/s" % num(r.rocket_speed), r.rocket_speed))
		&"nuke":
			out.append(_line("DANO", num(r.blast_rider), r.blast_rider))
			out.append(_line("NA MOTO", num(r.blast_machine), r.blast_machine))
			out.append(_line("RAIO", "%s m" % num(r.blast_radius), r.blast_radius))
			out.append(_line("QUEDA", "%s s" % num(r.nuke_delay), r.nuke_delay, -1))
			out.append(_line("BOMBAS", "%d de %d" % [r.nuke_start, r.nuke_max], r.nuke_start * 10 + r.nuke_max))
			out.append(_line("CAIXAS", "1 a cada %s s" % num(r.crate_every), r.crate_every, -1))
		&"granada":
			out.append(_line("TIPO", FlashKind.LIST[r.flash_kind].name, 1.0, 0))
			out.append(_line("BURACO NEGRO", ["–", "fere %d" % roundi(Gadgets.HOLE_HURT[0]), "fere %d" % roundi(Gadgets.HOLE_HURT[1]), "destrói"][r.hole_power], r.hole_power))
			out.append(_line("CEGA POR", "até %s s" % num(r.flash_time), r.flash_time))
			out.append(_line("DANO EM CEGO", "+%d%%" % roundi(r.flash_bonus * 100.0), r.flash_bonus))
			out.append(_line("DANO", "%s a %s m" % [num(r.flash_damage), num(r.flash_touch)], r.flash_damage))
			out.append(_line("GRANADAS", "%d" % r.flash_ammo, r.flash_ammo))
			out.append(_line("CADÊNCIA", "1 a cada %s s" % num(r.flash_regen), r.flash_regen, -1))
			out.append(_line("ALCANCE", "%s m" % num(r.flash_radius), r.flash_radius))
		&"besta":
			out.append(_line("DANO", "%s a %s" % [num(r.gun_damage_rider * r.xb_min), num(r.gun_damage_rider)], r.gun_damage_rider))
			out.append(_line("CAPACETE", num(r.gun_damage_rider * r.gun_helmet_multiplier), r.gun_damage_rider * r.gun_helmet_multiplier))
			out.append(_line("NA MOTO", num(r.gun_damage_bike), r.gun_damage_bike))
			out.append(_line("CADÊNCIA", "1 a cada %s s" % num(r.xb_charge + r.xb_reload), r.xb_charge + r.xb_reload, -1))
			out.append(_line("CARGA", "%s s" % num(r.xb_charge), r.xb_charge, -1))
			out.append(_line("ALCANCE", "%s m" % num(r.bullet_range), r.bullet_range))
			out.append(_line("VELOCIDADE", "%s m/s" % num(r.xb_speed), r.xb_speed))
		&"drone":
			var burst: float = r.drone_rider + r.drone_machine
			var total: float = burst * floorf(r.drone_time / r.drone_rate + 0.01) * r.drone_count
			out.append(_line("DANO", "%s no total" % num(total), total))
			out.append(_line("ATIRA POR", "%s s" % num(r.drone_time), r.drone_time))
			out.append(_line("CADÊNCIA", "%s tiros/s" % num(1.0 / r.drone_rate), 1.0 / r.drone_rate))
			out.append(_line("GRUDA A", "%s m" % num(r.drone_find), r.drone_find))
			out.append(_line("DRONES", "%d de %d" % [r.drone_start, r.drone_max], r.drone_start * 10 + r.drone_max))
			out.append(_line("CAIXAS", "1 a cada %s s" % num(r.crate_every), r.crate_every, -1))
			out.append(_line("AGUENTA", num(r.drone_health), r.drone_health))
			if r.drone_count > 1:
				out.append(_line("POR VEZ", "%d" % r.drone_count, r.drone_count))
	return out


## O que muda na ficha entre duas regras da mesma arma: [{label, before, after, better}, …].
static func compare(id: StringName, before: Resource, after: Resource) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var a := lines(id, before)
	var b := lines(id, after)
	for i in mini(a.size(), b.size()):
		if a[i].text != b[i].text:
			var gain: float = (float(b[i].value) - float(a[i].value)) * int(a[i].better)
			out.append({"label": a[i].label, "before": a[i].text, "after": b[i].text, "better": gain > 0.0 or int(a[i].better) == 0})
	return out


## Escala das barras da ficha (ADR-101): eixo → [mínimo, máximo] em escala logarítmica, porque as armas vão
## de 7 a 120 de dano e de 2 a 260 m de alcance.
const LANCE_RATE := "1 por encontro"
const GAUGES := {&"dano": [4.0, 130.0], &"ritmo": [0.05, 14.0], &"alcance": [2.0, 220.0]}
const GAUGE_LABELS := {"DANO": &"dano", "DANO/TIRO": &"dano", "DANO/S": &"dano",
	"CADÊNCIA": &"ritmo", "CAIXAS": &"ritmo", "ALCANCE": &"alcance"}


## A linha da ficha como barra: {axis, part 0 a 1}; vazio quando ela é só número.
static func gauge(line: Dictionary) -> Dictionary:
	if not GAUGE_LABELS.has(line.label):
		return {}
	var axis: StringName = GAUGE_LABELS[line.label]
	var v := float(line.value)
	if line.better < 0:  # "1 a cada N s"
		v = 1.0 / maxf(v, 0.01)
	elif str(line.text) == LANCE_RATE:
		v = 0.2
	var span: Array = GAUGES[axis]
	return {"axis": axis, "part": clampf(log(v / span[0]) / log(span[1] / span[0]), 0.0, 1.0)}


## Número curto, com vírgula: 28,6 · 13 · 0,8.
static func num(v: float) -> String:
	var text := "%.1f" % v
	if text.ends_with(".0"):
		text = text.left(-2)
	return text.replace(".", ",")


static func _line(label: String, text: String, value: float, better: int = 1) -> Dictionary:
	return {"label": label, "text": text, "value": value, "better": better}
