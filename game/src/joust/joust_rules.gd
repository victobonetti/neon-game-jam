class_name JoustRules
extends Resource
## Números do combate (ADR-17, ADR-27). Calibrados no protótipo sem mudar as regras.
## Os números das ARMAS vêm de `WeaponStats.TABLE` (ADR-73): mude lá, não aqui.

@export_group("Linha de passagem")
@export var ideal_distance: float = 2.3  ## m entre os centros das motos: a ponta foi feita para essa linha
## DERRAPAGEM QUE ATACA (ADR-120)
@export var slide_hit_from := 0.35  ## de 0 a 1: a partir daqui está derrapando
@export var slide_hit_time := 1.0  ## s em que ela fere
@export var slide_precise := Vector2(0.2, 0.6)  ## s: a janela do golpe na hora certa
@export var slide_hit_speed := 9.0  ## m/s
@export var slide_damage := Vector2(12.0, 24.0)  ## na moto: choque lento e rápido
@export var slide_reach := 0.55  ## m a mais para os lados
@export var collision_distance: float = 1.0  ## m: mais perto que isso as motos se chocam

@export_group("Lança (ADR-27)")
@export var lance_length: float = WeaponStats.TABLE.lanca.lance_length
@export var lance_lower_time: float = 0.6  ## s para baixar de erguida a nivelada
@export var lance_raise_time: float = 0.35  ## s para erguer ao soltar
@export var lance_raised_angle: float = 20.0  ## graus acima da linha nivelada (passa por cima do rival, mesmo inclinando)
@export var lance_fatigue_start: float = WeaponStats.TABLE.lanca.lance_fatigue_start
@export var lance_fatigue_span: float = 2.5  ## s até a queda máxima
@export var lance_max_droop: float = 9.0  ## graus abaixo da linha com fadiga total (acerta a moto/roda)
@export var lance_wobble: float = WeaponStats.TABLE.lanca.lance_wobble
@export var lance_assist: float = 10.0  ## graus que o ímã corrige para os lados na reta final (jogador, ADR-31)
@export var ai_lance_assist: float = 4.0  ## graus que o braço do bot corrige para os lados, mirando o peito
@export var scoring_length: float = 0.8  ## m finais da lança que contam como ponta; o resto é haste

@export_group("Mira e ímã (ADR-31)")
@export var aim_helmet_height: float = 1.55  ## m: altura-alvo com o polegar para cima (centro do capacete)
@export var aim_bike_height: float = 0.8  ## m: altura-alvo com o polegar para baixo (moto)
## Quanto além do centro do corpo a ponta mira, para a haste não bater no braço (m).
## Mira livre com o mouse (ADR-34).
@export var free_lower_time := 0.06  ## s para baixar (no mouse a lança responde rápido)
@export var free_raise_time := 0.12  ## s para erguer no modo mouse (ADR-37)
@export var free_aim_rate := 45.0  ## 1/s: quão rápido o braço segue o olhar
@export var free_yaw_left := 110.0  ## graus que a lança vai para a esquerda (lado da mão)
@export var free_yaw_right := 30.0  ## graus para a direita, cruzando o corpo
@export var free_pitch_up := 35.0
@export var free_pitch_down := 12.0  ## mais que isso a ponta raspa no chão
@export var thrust_reach: float = WeaponStats.TABLE.lanca.thrust_reach
@export var thrust_out := 0.035  ## s
@export var thrust_hold := 0.11  ## s esticada
@export var thrust_back := 0.1  ## s
@export var thrust_fatigue := 0.6  ## s de fadiga por estocada
## Quanto Q/E viram a ponta para os lados, além do ímã (graus, ADR-33).
@export var aim_side_range := 8.0
@export var aim_depth := 0.14
@export var aim_pitch_limit: float = 14.0  ## graus que a mira sobe ou desce a ponta
@export var magnet_droop_compensation: float = 0.7  ## parte do peso da fadiga que o ímã segura (força 1)
@export var magnet_wobble_damping: float = 0.6  ## parte do tremor que o ímã tira (força 1)
@export var magnet_warning: float = 0.5  ## força do ímã na aproximação
@export var magnet_decision: float = 1.0  ## força do ímã na reta final
@export var magnet_focus: float = 1.5  ## força do ímã com a câmera lenta ligada
@export var aim_preview_time: float = 1.4  ## s de previsão do losango de alvo

@export_group("Decisão e leitura")
@export var decision_time: float = 1.2  ## s até o contato: o rival escolhe a postura
@export var decision_distance: float = 15.0  ## m: mínimo, para encontros lentos
@export var warning_time: float = 3.0  ## s até o contato: aproximação (chevron colorido)
@export var attack_throttle: float = 0.5  ## acelerador mínimo para baixar a lança
@export var shield_brake: float = 0.5  ## freio mínimo para acender a aura
@export var perfect_parry_window: float = 0.15  ## s: aura acesa há menos que isso = aparada perfeita
@export var shield_duration: float = 0.45  ## s (tempo do jogo) que a aura fica acesa a cada aperto (ADR-42)
@export var shield_cooldown: float = 0.6  ## s até poder acender de novo
@export var slow_motion_lookahead: float = 0.6  ## s: brilho dourado se a ponta vai acertar o capacete

@export_group("Parada de tempo e carga da skill (ADR-29, ADR-97)")
@export var focus_time_scale: float = 0.07  ## velocidade do tempo com a câmera lenta ligada
@export var focus_drain_per_second: float = 0.3  ## parte da parada de tempo gasta por segundo real (inteira ≈ 3,3 s)
@export var skill_charge_scale: float = 1.0  ## recarga passiva da skill × isso (ajuda do celular)
## Energia ganha por golpe dado (resultado do atacante) e por defesa (resultado do defensor).
@export var focus_gain_attack := {
	EncounterResolver.Outcome.CRIT: 0.25, EncounterResolver.Outcome.CHEST: 0.18, EncounterResolver.Outcome.ARM: 0.08,
	EncounterResolver.Outcome.BIKE: 0.1, EncounterResolver.Outcome.WHEEL: 0.1, EncounterResolver.Outcome.SHAFT: 0.02,
}
@export var focus_gain_defend := {
	EncounterResolver.Outcome.PARRIED: 0.12, EncounterResolver.Outcome.PERFECT_PARRY: 0.25,
}

@export_group("Dano")
@export var hit_base: float = WeaponStats.TABLE.lanca.hit_base
@export var hit_speed_bonus: float = WeaponStats.TABLE.lanca.hit_speed_bonus
@export var crit_multiplier: float = WeaponStats.TABLE.lanca.crit_multiplier
@export var arm_multiplier: float = WeaponStats.TABLE.lanca.arm_multiplier
@export var bike_hit_multiplier: float = WeaponStats.TABLE.lanca.bike_hit_multiplier
@export var wheel_multiplier: float = WeaponStats.TABLE.lanca.wheel_multiplier
@export var ricochet_bike_damage: float = 20.0  ## na moto de quem atacou um escudo
@export var perfect_parry_damage: float = 35.0  ## aparada perfeita
@export var collision_base: float = 10.0  ## na moto, para os dois
@export var collision_speed_bonus: float = 18.0
## Choque entre motos (ADR-35): as duas se repelem com força, de lado e para trás.
@export var collision_push := 9.0  ## m/s de empurrão lateral mínimo
@export var collision_push_speed := 12.0  ## m/s a mais com a velocidade de aproximação
@export var collision_speed_keep := 0.35  ## fração da velocidade que sobra num choque de frente
## Desmontar (ADR-35): impacto = derrubada × (peso base + peso da velocidade) + peso do dano já sofrido.
@export var unseat_threshold := 0.75
@export var unseat_speed_base := 0.55
@export var unseat_speed_weight := 0.45
@export var unseat_damage_weight := 0.35
@export var melee_scale := 1.0  ## × todo dano de arma corpo a corpo; menor entre jogadores no online (ADR-124)

@export_group("Escudeiros (rearmar)")
@export var rack_count: int = 4
@export var rack_reach: float = 4.0  ## m ao longo do anel
@export var rack_lane: float = 3.5  ## m a partir do muro externo
@export var lance_chest_hits: int = 2  ## golpes no peito até o bastonete de quem joga quebrar; no capacete, quebra na hora (ADR-106)
@export var lance_regen: float = 4.0  ## s até o bastonete quebrado se refazer na mão (ADR-102; 10 → 4 no ADR-106)
@export var lance_regen_rival: float = 10.0  ## o mesmo para os rivais da campanha
@export var lance_regen_spare: float = 1.5  ## o mesmo com HASTE RESERVA

@export_group("Armas de fogo (ADR-46)")
@export var gun_ammo: int = WeaponStats.TABLE.pistola.gun_ammo
@export var gun_cooldown: float = WeaponStats.TABLE.pistola.gun_cooldown
@export var gun_reload: float = WeaponStats.TABLE.pistola.gun_reload
@export var bullet_speed: float = 600.0  ## m/s (ADR-49: ainda mais rápida)
@export var bullet_range: float = WeaponStats.TABLE.pistola.bullet_range
@export var bullet_near: float = WeaponStats.TABLE.pistola.bullet_near
@export var bullet_far: float = WeaponStats.TABLE.pistola.bullet_far
@export var bullet_far_keep: float = WeaponStats.TABLE.pistola.bullet_far_keep
@export var gun_damage_rider: float = WeaponStats.TABLE.pistola.gun_damage_rider
@export var gun_damage_bike: float = WeaponStats.TABLE.pistola.gun_damage_bike
@export var gun_helmet_multiplier: float = WeaponStats.TABLE.pistola.gun_helmet_multiplier
@export var gun_arm_multiplier: float = WeaponStats.TABLE.pistola.gun_arm_multiplier
@export var reflect_multiplier: float = 1.5  ## bala devolvida pela aparada perfeita
@export var player_gun_spread: float = WeaponStats.TABLE.pistola.player_gun_spread
@export var gun_telegraph: float = 0.8  ## s de laser antes do tiro do rival (ADR-53: 0,55 → 0,8)
## ADR-53: a mira do rival segue a posição lateral do alvo com atraso (s). Quem corta de lado
## escapa; quem anda reto leva.
@export var gun_track_lag: float = 0.22
## ADR-53: nos últimos s antes do tiro a mira trava na lateral: é o momento de desviar.
@export var gun_lock_time: float = 0.45  ## ADR-84: 0,35 → 0,45, com a direção mais gradual
@export var gun_min_distance: float = 14.0  ## m: mais perto que isso o rival usa a lança
@export var gun_max_distance: float = 120.0  ## ADR-53: 95 → 120 (mira mais longa)
@export var ads_spread_scale: float = 0.25  ## mirando (botão de aparar com a pistola, ADR-48): erro × isso
@export var ads_fov: float = 42.0  ## graus de campo de visão mirando

@export_group("Escopeta (ADR-91) e nuke (ADR-92)")
@export var sg_ammo: int = WeaponStats.TABLE.escopeta.sg_ammo
@export var sg_cooldown: float = WeaponStats.TABLE.escopeta.sg_cooldown
@export var sg_reload: float = WeaponStats.TABLE.escopeta.sg_reload
@export var sg_pellets: int = WeaponStats.TABLE.escopeta.sg_pellets
@export var sg_spread: float = WeaponStats.TABLE.escopeta.sg_spread
@export var sg_damage: float = WeaponStats.TABLE.escopeta.sg_damage
@export var sg_near: float = WeaponStats.TABLE.escopeta.sg_near
@export var sg_range: float = WeaponStats.TABLE.escopeta.sg_range
@export var sg_far_keep: float = WeaponStats.TABLE.escopeta.sg_far_keep
@export var nuke_delay: float = WeaponStats.TABLE.nuke.nuke_delay
@export var nuke_cooldown: float = WeaponStats.TABLE.nuke.nuke_cooldown
@export var nuke_start: int = WeaponStats.TABLE.nuke.nuke_start
@export var nuke_max: int = WeaponStats.TABLE.nuke.nuke_max
@export var nuke_crate: int = WeaponStats.TABLE.nuke.nuke_crate
@export_group("Granada de luz, besta e drone (ADR-142)")
@export var flash_ammo: int = WeaponStats.TABLE.granada.flash_ammo
@export var flash_kind: int = WeaponStats.TABLE.granada.flash_kind
@export var flash_rest: int = WeaponStats.TABLE.granada.flash_rest
@export var hole_power: int = WeaponStats.TABLE.granada.hole_power
@export var flash_touch: float = WeaponStats.TABLE.granada.flash_touch
@export var flash_regen: float = WeaponStats.TABLE.granada.flash_regen
@export var flash_fuse: float = WeaponStats.TABLE.granada.flash_fuse
@export var flash_throw: float = WeaponStats.TABLE.granada.flash_throw
@export var flash_time: float = WeaponStats.TABLE.granada.flash_time
@export var flash_radius: float = WeaponStats.TABLE.granada.flash_radius
@export var flash_bonus: float = WeaponStats.TABLE.granada.flash_bonus
@export var flash_damage: float = WeaponStats.TABLE.granada.flash_damage
@export var xb_charge: float = WeaponStats.TABLE.besta.xb_charge
@export var xb_reload: float = WeaponStats.TABLE.besta.xb_reload
@export var xb_min: float = WeaponStats.TABLE.besta.xb_min
@export var xb_speed: float = WeaponStats.TABLE.besta.xb_speed
@export var xb_drop: float = WeaponStats.TABLE.besta.xb_drop
@export var drone_parts: int = WeaponStats.TABLE.drone.drone_parts
@export var drone_start: int = WeaponStats.TABLE.drone.drone_start
@export var drone_max: int = WeaponStats.TABLE.drone.drone_max
@export var drone_cooldown: float = WeaponStats.TABLE.drone.drone_cooldown
@export var drone_count: int = WeaponStats.TABLE.drone.drone_count
@export var drone_speed: float = WeaponStats.TABLE.drone.drone_speed
@export var drone_find: float = WeaponStats.TABLE.drone.drone_find
@export var drone_search: float = WeaponStats.TABLE.drone.drone_search
@export var drone_time: float = WeaponStats.TABLE.drone.drone_time
@export var drone_rate: float = WeaponStats.TABLE.drone.drone_rate
@export var drone_rider: float = WeaponStats.TABLE.drone.drone_rider
@export var drone_machine: float = WeaponStats.TABLE.drone.drone_machine
@export var drone_health: float = WeaponStats.TABLE.drone.drone_health

@export_group("Metralhadora (ADR-72)")
@export var mg_ammo: int = WeaponStats.TABLE.metralhadora.mg_ammo
@export var mg_rate: float = WeaponStats.TABLE.metralhadora.mg_rate
@export var mg_reload: float = WeaponStats.TABLE.metralhadora.mg_reload
@export var mg_damage: float = WeaponStats.TABLE.metralhadora.mg_damage
@export var mg_spread: float = WeaponStats.TABLE.metralhadora.mg_spread
@export var mg_heat_spread: float = WeaponStats.TABLE.metralhadora.mg_heat_spread
@export var mg_reserve_start: int = WeaponStats.TABLE.metralhadora.mg_reserve_start
@export var mg_reserve_max: int = WeaponStats.TABLE.metralhadora.mg_reserve_max
@export var mg_crate_mags: int = WeaponStats.TABLE.metralhadora.mg_crate_mags

@export_group("Boost (ADR-48)")
@export var boost_time: float = 4.0  ## s de boost por esfera
@export var boost_speed_factor: float = 1.45  ## velocidade-alvo = máxima × isso
@export var boost_accel: float = 40.0  ## m/s² até a velocidade do boost
@export var boost_ram_bike: float = 30.0  ## dano na moto de quem leva o choque do boost
@export var boost_ram_rider: float = 22.0  ## dano no piloto de quem leva o choque
@export var boost_ram_push: float = 9.0  ## m/s de empurrão lateral
@export var boost_collision_scale: float = 1.6  ## alcance do choque × isso durante o boost
@export var orb_first_delay: float = 22.0  ## s até a primeira esfera
@export var orb_respawn: float = 38.0  ## s até a próxima depois de pegar
@export var orb_pickup_radius: float = 2.6  ## m


@export_group("Rastro de fogo (ADR-51)")
@export var fire_fuel_time: float = WeaponStats.TABLE.rastro.fire_fuel_time
@export var fire_min_fuel: float = 0.15  ## fração mínima para acender
@export var fire_regen_delay: float = WeaponStats.TABLE.rastro.fire_regen_delay
@export var fire_regen: float = WeaponStats.TABLE.rastro.fire_regen
@export var fire_spacing: float = 1.2  ## m mínimos entre chamas
@export var fire_spacing_time: float = 0.04  ## s: em alta, uma chama a cada v × isso
@export var fire_life: float = WeaponStats.TABLE.rastro.fire_life
@export var fire_arm: float = 0.25  ## s até a chama recém-posta queimar
@export var fire_radius: float = WeaponStats.TABLE.rastro.fire_radius
@export var fire_touch_rider: float = WeaponStats.TABLE.rastro.fire_touch_rider
@export var fire_touch_machine: float = WeaponStats.TABLE.rastro.fire_touch_machine
@export var fire_touch_cooldown: float = WeaponStats.TABLE.rastro.fire_touch_cooldown
@export var fire_burn_time: float = WeaponStats.TABLE.rastro.fire_burn_time
@export var fire_burn_rider: float = WeaponStats.TABLE.rastro.fire_burn_rider
@export var fire_burn_machine: float = WeaponStats.TABLE.rastro.fire_burn_machine
## Jato para a frente (ADR-60): quem estiver no cone à frente do bico pega fogo na hora.
@export var fire_spray_range: float = WeaponStats.TABLE.rastro.fire_spray_range
@export var fire_spray_angle: float = WeaponStats.TABLE.rastro.fire_spray_angle
@export var fire_spray_width: float = WeaponStats.TABLE.rastro.fire_spray_width
@export var fire_spray_rider: float = WeaponStats.TABLE.rastro.fire_spray_rider
@export var fire_spray_machine: float = WeaponStats.TABLE.rastro.fire_spray_machine
@export var fire_spray_cooldown: float = WeaponStats.TABLE.rastro.fire_spray_cooldown

@export_group("Salto da fenda e queda (ADR-52, ADR-62)")
@export var fall_rider: float = 0.0  ## cair do mapa: o piloto volta inteiro...
@export var fall_machine: float = 25.0  ## ...a moto é que sofre
@export var hard_land_machine: float = 6.0
@export var crooked_land_rider: float = 4.0
@export var crooked_land_machine: float = 10.0
@export var smash_machine: float = 10.0  ## bater na parede da fenda do outro lado

@export_group("Bazuca (ADR-55)")
@export var bazooka_reload: float = WeaponStats.TABLE.bazuca.bazooka_reload
@export var bazooka_reserve_start: int = WeaponStats.TABLE.bazuca.bazooka_reserve_start
@export var bazooka_reserve_max: int = WeaponStats.TABLE.bazuca.bazooka_reserve_max
@export var bazooka_crate_rockets: int = WeaponStats.TABLE.bazuca.bazooka_crate_rockets
@export var rocket_speed: float = WeaponStats.TABLE.bazuca.rocket_speed
@export var rocket_range: float = WeaponStats.TABLE.bazuca.rocket_range
@export var rocket_spread: float = WeaponStats.TABLE.bazuca.rocket_spread
@export var blast_radius: float = WeaponStats.TABLE.bazuca.blast_radius
@export var blast_rider: float = WeaponStats.TABLE.bazuca.blast_rider
@export var blast_machine: float = WeaponStats.TABLE.bazuca.blast_machine
@export var blast_direct: float = WeaponStats.TABLE.bazuca.blast_direct
@export var blast_push: float = WeaponStats.TABLE.bazuca.blast_push
@export var blast_lift: float = WeaponStats.TABLE.bazuca.blast_lift
@export var crate_every: float = 11.0  ## s entre caixas de foguete na pista (com a bazuca no coldre)
@export var crate_max: int = 2  ## caixas na pista ao mesmo tempo
@export var crate_radius: float = 2.6  ## m para pegar

@export_group("Blindado (ADR-68)")
@export var crush_rider: float = 15.0  ## atropelado: no piloto (ADR-72: 18 → 12; ADR-131: 15)
@export var crush_bike: float = 20.0  ## e na moto, espinhos (ADR-72: 24 → 16; ADR-131: 20)
@export var crush_push: float = 9.0  ## m/s para o lado

@export_group("Antípoda (ADR-115)")
@export var quake_rider: float = 20.0  ## a onda do pouso, perto do centro (metade na borda)
@export var quake_machine: float = 22.0

@export_group("Espada de neon (ADR-63)")
@export var sword_length: float = WeaponStats.TABLE.espada.sword_length
@export var sword_charge_time: float = WeaponStats.TABLE.espada.sword_charge_time
@export var sword_charge_min_speed: float = WeaponStats.TABLE.espada.sword_charge_min_speed
@export var sword_windup: float = WeaponStats.TABLE.espada.sword_windup
@export var sword_active: float = WeaponStats.TABLE.espada.sword_active
@export var sword_recover: float = WeaponStats.TABLE.espada.sword_recover
@export var sword_cooldown: float = WeaponStats.TABLE.espada.sword_cooldown
@export var sword_spin_time: float = WeaponStats.TABLE.espada.sword_spin_time
@export var sword_spin_mult: float = WeaponStats.TABLE.espada.sword_spin_mult
@export var sword_spin_turns: int = WeaponStats.TABLE.espada.sword_spin_turns
@export var sword_spin_rest: float = WeaponStats.TABLE.espada.sword_spin_rest
@export var sword_parried_recover: float = WeaponStats.TABLE.espada.sword_parried_recover
@export var sword_reach_in: float = WeaponStats.TABLE.espada.sword_reach_in
@export var sword_reach_out: float = WeaponStats.TABLE.espada.sword_reach_out
@export var sword_reach_front: float = WeaponStats.TABLE.espada.sword_reach_front
@export var sword_reach_back: float = WeaponStats.TABLE.espada.sword_reach_back
@export var sword_helmet_rider: float = WeaponStats.TABLE.espada.sword_helmet_rider
@export var sword_chest_rider: float = WeaponStats.TABLE.espada.sword_chest_rider
@export var sword_chest_machine: float = WeaponStats.TABLE.espada.sword_chest_machine
@export var sword_bike_machine: float = WeaponStats.TABLE.espada.sword_bike_machine
@export var sword_charge_min_mult: float = WeaponStats.TABLE.espada.sword_charge_min_mult
@export var sword_charge_max_mult: float = WeaponStats.TABLE.espada.sword_charge_max_mult
@export var sword_impact_bonus: float = WeaponStats.TABLE.espada.sword_impact_bonus
## m/s de aproximação entre as duas motos (ADR-118): do primeiro em diante o golpe ganha dano, no segundo ganha tudo.
@export var impact_speed := Vector2(40.0, 100.0)
@export var impact_rival_share := 0.5  ## os bots recebem só esta parte do bônus
@export var sword_push: float = WeaponStats.TABLE.espada.sword_push
@export var sword_pierce: float = WeaponStats.TABLE.espada.sword_pierce
@export var sword_rest_angle: float = WeaponStats.TABLE.espada.sword_rest_angle
@export var sword_sweep: bool = WeaponStats.TABLE.espada.sword_sweep

@export_group("Escudo de choque (ADR-136)")
@export var holo_time: float = WeaponStats.TABLE.escudo.holo_time
@export var holo_peak: float = WeaponStats.TABLE.escudo.holo_peak
@export var holo_regen: float = WeaponStats.TABLE.escudo.holo_regen
@export var holo_soak: float = WeaponStats.TABLE.escudo.holo_soak
@export var holo_block: float = WeaponStats.TABLE.escudo.holo_block
@export var holo_arc: float = WeaponStats.TABLE.escudo.holo_arc
@export var holo_refund: float = WeaponStats.TABLE.escudo.holo_refund
@export var bash_rider: float = WeaponStats.TABLE.escudo.bash_rider
@export var bash_bike: float = WeaponStats.TABLE.escudo.bash_bike
@export var bash_speed: float = WeaponStats.TABLE.escudo.bash_speed
@export var bash_curve: float = WeaponStats.TABLE.escudo.bash_curve
@export var bash_reach: float = WeaponStats.TABLE.escudo.bash_reach
@export var bash_keep: float = WeaponStats.TABLE.escudo.bash_keep
@export var bash_push: float = WeaponStats.TABLE.escudo.bash_push
@export var disc_rider: float = WeaponStats.TABLE.escudo.disc_rider
@export var disc_bike: float = WeaponStats.TABLE.escudo.disc_bike
@export var disc_speed: float = WeaponStats.TABLE.escudo.disc_speed
@export var disc_range: float = WeaponStats.TABLE.escudo.disc_range
@export var disc_gain: float = WeaponStats.TABLE.escudo.disc_gain
@export var disc_bounces: int = WeaponStats.TABLE.escudo.disc_bounces


## Quanto da força a bala da pistola e da metralhadora ainda tem a `distance` m (ADR-109).
func bullet_keep(distance: float) -> float:
	return lerpf(1.0, bullet_far_keep, clampf((distance - bullet_near) / maxf(1.0, bullet_far - bullet_near), 0.0, 1.0))


## 0 a 1: quanto do bônus de velocidade vale um choque a `closing` m/s (ADR-118).
func impact_part(closing: float) -> float:
	return clampf(inverse_lerp(impact_speed.x, impact_speed.y, closing), 0.0, 1.0)


## Tempo até o contato a partir da distância e da velocidade de aproximação.
static func time_to_contact(distance: float, closing_speed: float) -> float:
	return distance / maxf(closing_speed, 0.1)


func in_decision(distance: float, closing_speed: float) -> bool:
	return distance <= decision_distance or time_to_contact(distance, closing_speed) <= decision_time


func in_warning(distance: float, closing_speed: float) -> bool:
	return in_decision(distance, closing_speed) or time_to_contact(distance, closing_speed) <= warning_time
