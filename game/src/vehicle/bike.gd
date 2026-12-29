extends Node3D
## Moto do jogador em primeira pessoa (ADR-21, ADR-24, ADR-20).
## Avança a simulação pura (BikeSim) no tick de física e posiciona câmera e view model.
## View model: guidão, mão direita no guidão, lança física na mão esquerda (ADR-27).
## Na justa (`combat`): acelerar baixa a lança, frear acende a aura; impactos sacodem a câmera
## e jogam o piloto para trás; a vida aparece no painel (âmbar = piloto, ciano = moto).

const RivalModel := preload("res://src/characters/rival_model.gd")
const CockpitModel := preload("res://src/vehicle/bike_cockpit_model.gd")
const RiderArmsModel := preload("res://src/characters/rider_arms_model.gd")
const LanceModel := preload("res://src/joust/lance_model.gd")
const ShieldAura := preload("res://src/fx/shield_aura.gd")
const GunModel := preload("res://src/weapons/gun_model.gd")
const TorchModel := preload("res://src/weapons/torch_model.gd")
const BazookaModel := preload("res://src/weapons/bazooka_model.gd")
const SwordModel := preload("res://src/weapons/sword_model.gd")
const BatModel := preload("res://src/weapons/bat_model.gd")
const VoidAxeModel := preload("res://src/weapons/void_axe_model.gd")
const MachineGunModel := preload("res://src/weapons/machine_gun_model.gd")
const CasingFx := preload("res://src/weapons/casing_fx.gd")

## Tiro da pistola (ADR-46): a sessão repassa ao árbitro. Mundo.
signal fired(origin: Vector3, direction: Vector3, damage: float)
## Foguete da bazuca (ADR-55): a sessão repassa ao árbitro. Mundo.
signal shield_thrown(origin: Vector3, direction: Vector3, force: float)  ## ADR-137
signal rocket_fired(origin: Vector3, direction: Vector3)
## Uma bala da metralhadora (ADR-72): dano menor por bala, muitas balas.
## `damage`: vezes o dano da bala (MOEDOR).
signal mg_fired(origin: Vector3, direction: Vector3, damage: float)
## Leque de luz da espada (ONDA CORTANTE, ADR-73): a sessão repassa ao árbitro. Mundo.
signal wave_fired(origin: Vector3, direction: Vector3)
## Um cartucho da escopeta (ADR-91). `air`: saiu sozinho no alto (DISPARO NO AR); a sessão escolhe o alvo.
signal volley_fired(origin: Vector3, direction: Vector3, air: bool)
## Apertou o botão da NUKE (ADR-92): o ponto do chão onde ela cai.
signal nuke_pressed(point: Vector3)
## ADR-142: granada de luz, virote da besta (`damage`: parte do dano cheio) e drone.
signal flash_thrown(origin: Vector3, direction: Vector3)
signal bolt_fired(origin: Vector3, direction: Vector3, damage: float)
signal drone_sent(origin: Vector3, direction: Vector3)
signal swapped  ## trocou de arma (TROCA RÁPIDA)

@export var stats: BikeStats

var sim: BikeSim
var intent_source: Node
var camera: Camera3D
var _visual_lean := 0.0
var _lance_pivot: Node3D
var _lance_rest := Basis.IDENTITY
var _sway := Vector2.ZERO  ## (arfagem, guinada) em rad
var _sway_velocity := Vector2.ZERO
var _sway_time := 0.0
var _last_speed := 0.0
var _lance: Node3D
var _aura: Node3D
var _boost_aura: Node3D
var _cockpit: Node3D
var _inside: Node3D  ## tudo que só a primeira pessoa mostra: painel, braços e armas
## Terceira pessoa (ADR-95): a mesma câmera recua para trás da moto e o piloto aparece inteiro.
var outside_palette := RiderOutside.PALETTE:  ## chassi e cores da moto (no PvP, os do lugar na sala)
	set(value):
		outside_palette = value
		if _cockpit != null:
			_cockpit.call("dress", value)
			_arms.call("dress", value)
			_sg.cloth = (value.blue as Color).lightened(0.12)
			_lance.free()
			_lance = LanceModel.new()
			_lance.set("primary", value.blue)
			_lance.set("secondary", value.white)
			_lance_pivot.add_child(_lance)
var _outside: RiderOutside
var _chase := 0.0  ## 0 = no olho, 1 = atrás da moto
var _watch: Node3D  ## o corpo voando, para onde a câmera olha depois da queda
var rules := JoustRules.new()
## Regras de cada arma com as diferenças e melhorias dela (ADR-73); sem entrada, valem `rules`.
var weapon_rules := {}
var _mods_of := Callable()  ## arma → mods das melhorias (dado pela sessão)
## Melhorias ativas de comportamento (roguelike, ADR-73). A sessão preenche.
var perks: Array[StringName] = []
var lance_state := LanceState.new()
var gun := GunState.new()
## Arsenal (ADR-54): lança sempre, armas nos coldres, e qual está na mão. `gun.owned` e
## `gun.drawn` seguem daqui (o resto do jogo ainda lê a pistola por eles).
var loadout := Loadout.new()
var _torch_pivot: Node3D
var _torch: Node3D
## O árbitro diz se o fogo está saindo de verdade (tanque com combustível, ADR-51).
var flame_on := false
var fire_fuel := 1.0  ## tanque do lança-chamas (o árbitro atualiza), para a faixa no tanque (ADR-60)
## Bazuca (ADR-55): um foguete no tubo, reserva achada na pista.
var bazooka := BazookaState.new()
var _bazooka_pivot: Node3D
var _bazooka: Node3D
var _trigger_was := false
var shotgun := ShotgunState.new()  ## ADR-91
var _sg_pivot: Node3D
var _sg: ShotgunModel
var _sg_shells: Node3D  ## os dois cartuchos na mão direita
var _sg_events := 0
var nuke := NukeState.new()  ## ADR-92
var nuke_target: Variant = null  ## sem o mouse preso: onde o rival vai estar (mundo), dado pela sessão
var _nuke_pivot: Node3D
var _nuke_box: NukeBoxModel
var flash := FlashState.new()  ## ADR-142
var crossbow := CrossbowState.new()
var drone := DroneState.new()
var blind := false  ## o árbitro diz: cego pelo clarão
var _flash_pivot: Node3D
var _flash_model: FlashModel
var _xb_pivot: Node3D
var _xb: CrossbowModel
var _drone_pivot: Node3D
var _drone_model: DroneHandModel
var _ball_low := 0.0
var dark_flash := false  ## a próxima granada é a da antimatéria (posto por `Gadgets`)
var _ball_grip := 0.5
var _toss := 0.0  ## 1 ao jogar a granada ou soltar o drone, volta a 0
var _xb_held := false
var _xb_anim := CrossbowAnim.new()  ## a segunda mão na corda (ADR-143)
var _knuckle_pivot: Node3D
var _knuckle: KnuckleModel
var _holo: HoloShield
var _punch := 0.0  ## 0 a 1: o punho do escudo esticado
var _press := -1.0  ## s desde o tapa no botão; < 0 = parada
const PRESS_AT := 0.12  ## s até a mão bater no botão
const KNUCKLE_HAND := Vector3(-0.27, 1.16, -0.5)
const KNUCKLE_OUT := Vector3(-0.25, 1.27, -0.7)
const NUKE_HAND := Vector3(-0.12, 1.13, -0.46)
## Espada de neon (ADR-63): raspa à esquerda carregando, clique corta.
var machine_gun := MachineGunState.new()
var _mg_pivot: Node3D
var _mg: Node3D
var _mg_firing := false
var _mg_reload_sound := 0
var _casings: Node3D
var _bat: Node3D
var _axe: Node3D
var _loose_rocket: Node3D  ## foguete na mão direita durante a recarga da bazuca (ADR-72)
var _rocket_rack: Node3D  ## suporte de foguetes no tanque, com a reserva
var _burner_light: OmniLight3D  ## clarão do pós-combustor, atrás (ADR-72)
var sword := SwordState.new()
var guard := ShieldState.new()  ## escudo de choque (ADR-136)
var _throwing := 0.0  ## 1 ao soltar o disco, volta a 0
var guard_held := false  ## botão de aparar seguro com o escudo na mão
var swing_held := false  ## ataque seguro com arma de golpe: gira (ADR-106)
var can_spin := true  ## falso com um servidor que ainda não conhece o giro
var _turns := 0
var _sword_pivot: Node3D
var _sword: Node3D
var _sword_full := false
var _hum_left := 0.0
## Sem o mouse preso: para onde a pistola mira sozinha (peito do rival à frente, mundo) ou null.
var gun_target: Variant = null
var _gun_pivot: Node3D
var _gun: Node3D
var _attack_was := false
## Mirando com a pistola (ADR-48): com ela na mão, o botão de aparar vira mira (zoom, menos erro).
var aiming := false
var _gun_aim_basis := Basis.IDENTITY
var _ads := 0.0  ## 0 a 1: quanto a pistola já veio para o centro
## Boost da esfera (ADR-48): o árbitro liga e desliga; sem armas enquanto dura.
var boosting := false
var _boost_fx := 0.0
var _throttle := 0.0
var pedal := 0.0  ## 0 a 1: quanto se pede para andar, para as peças da moto (ADR-186)
var _was_vel := Vector3.ZERO
var _clunk := 0.0  ## s até a moto poder estalar de novo
var ride := BikeMotion.new()  ## suspensão e guidão, só visual (ADR-112)
var _rev := 0.0
var _reload_events := 0  ## quantos eventos da recarga já tocaram (pente sai, entra, ferrolho)
const TORCH_HAND := Vector3(-0.2, 1.12, -0.55)
## Guarda da espada e do bastão ao aparar (ADR-73): mão à frente do peito, arma cruzada para cima.
const GUARD_HAND := Vector3(-0.42, 1.12, -0.62)
const GUARD_DIR := Vector3(0.62, 0.7, -0.35)
const SWING_VIEW := Vector3(-0.42, 1.24, -0.62)  ## para onde a mão do golpe puxa na primeira pessoa
const BAZOOKA_HAND := Vector3(-0.36, 1.04, -0.46)  ## tubo no ombro, à esquerda do olho (ADR-55)  ## mão com o lança-chamas (ADR-54)
const BAZOOKA_SCALE := 0.72
## Recarga da bazuca (ADR-72): tubo em pé na frente do peito, boca para cima; a mão direita pega
## um foguete no suporte do tanque e o desce pela boca.
const BAZOOKA_LOAD := Vector3(-0.1, 0.8, -0.5)
const RACK_TAIL := Vector3(0.2, 1.0, -0.42)  ## cauda do foguete de cima no suporte
const RACK_DIR := Vector3(0.0, -0.18, -1.0)  ## para onde os foguetes do suporte apontam
const ROCKET_BODY := 0.45  ## m (antes da escala) da cauda até a base do nariz
const ADS_DISTANCE := 0.56  ## m do olho até a pistola mirando (miras no centro da tela, ADR-49)
var _recoil := 0.0  ## coice do tiro: 1 no disparo, some rápido; levado pelo braço
var _brake := 0.0
var motion := WeaponMotion.new()  ## peso da arma e trancos da cabeça (ADR-86)
var _spare_mag: Node3D  ## pente novo na mão direita, na recarga da pistola
var _held := &""  ## arma que está à vista (na troca, a velha ainda desce)
var _swapping := false
var _steady := 0.0  ## 1 no golpe da lâmina: ali ela segue a pose à risca
var _held_mode := 0
var _held_want := Transform3D.IDENTITY
var _last_height := 0.0
var _was_swinging := false
var combat := false  ## justa: comandos movem lança e aura
var flame_wanted := false  ## rastro de fogo na mão e clique seguro (o árbitro decide se sai, ADR-51/54)
var aim_lateral: Variant = null  ## m à esquerda em que o rival de frente vai passar (correção do braço)
var aim_strength := 0.0  ## força do ímã na ponta (ADR-31), dada pela sessão
var aim_target_lean := 0.0  ## inclinação do rival de frente (rad)
var aim_choice := 0.0  ## altura pedida pelo piloto (−1 moto, 0 peito, +1 capacete)
var look := Vector2.ZERO  ## olhar do piloto em relação à moto (ADR-34): x = guinada (+ esquerda), y = arfagem (+ cima)
var free_aim := false  ## modo mouse ativo neste tick
var _soft_id := -1
var _soft_chest := Vector3.ZERO
var _soft_seen := Vector2.INF  ## onde o alvo estava no passo anterior (guinada e arfagem)
## Na câmera lenta do jogador o braço anda em tempo real (ADR-37): a sessão põe 1 / escala de tempo.
const MELEE_BOOST := 3.0  ## na parada de tempo, golpe e escudo só vão até 3× o mundo: dá um golpe, não dez (ADR-139)
var lance_time_boost := 1.0
var spectral := false  ## o Fantasma é seu
var helmet_line := false  ## a ponta vai pegar o capacete: brilho dourado
var _camera_roll := 0.0
var _fov_punch := 0.0  ## graus a mais de FOV logo depois de levar um golpe (ADR-39)
var _arms: Node3D
var _body_turn := 0.0  ## rad: quanto o tronco girou com a mira
var _head: RiderTumble  ## câmera voando depois de cair (ADR-35)
var _spin := 0.0
var _spin_rate := 0.0
var _tilt := 0.0
var _shake := 0.0
var _tube_kick := 0.0  ## coice da bazuca: 1 no disparo, volta devagar (ADR-59)
var _quake := 0.0  ## tremor grave e longo das explosões (ADR-59), 0 a ~1,2
var _knock := 0.0
var _fall := 0.0
var rival_leds := [false, false, Color.RED]  ## [esquerda, direita, cor]: a HUD mostra na terceira pessoa
var _health := 1.0  ## vida do piloto, 0 a 1
var _fallen := false
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _rng := RandomNumberGenerator.new()

const EYE_HEIGHT := 1.38  ## dentro do capacete, um pouco abaixo do centro (ADR-49)
## O piloto olha um pouco para baixo (ADR-49): as mãos no guidão e na lança entram embaixo da tela.
const CAMERA_PITCH := -0.1
const EYE_FORWARD := 0.05  ## m: cabeça um pouco à frente do assento, sobre o tanque
const LANCE_SWAY_STIFFNESS := 90.0
const LANCE_SWAY_DAMPING := 11.0
const VISUAL_LEAN_RATE := 18.0  ## 1/s: suavização só no visual; lenta, o corpo atrasava do comando (ADR-125: era 6)
const LEAN_FOLLOW := Vector2(0.12, 0.06)  ## fração da inclinação da moto que a câmera acompanha, por dentro e por fora (ADR-120)
const HEAD_SWAY := 0.3  ## e quanto do balanço da cabeça chega a ela
const CAMERA_WALL_FACTOR := 0.85
const VIEW_BANK_RATE := 9.0  ## 1/s: a câmera chega à inclinação do piso um pouco depois da moto
var _view_bank := 0.0
const CAMERA_BANK_FACTOR := 0.5  ## a câmera acompanha só metade da inclinação da parede
const LOOK_PITCH_UP := deg_to_rad(50.0)
const LOOK_PITCH_DOWN := deg_to_rad(55.0)
const MOBILE_FAR := 420.0  ## m de alcance da câmera no celular (a névoa esconde o corte)
const LOOK_RECENTER_RATE := 3.0  ## 1/s: sem o mouse preso, o olhar volta para a frente
const CHASE_PIVOT := Vector3(0.0, 1.35, 0.0)  ## a câmera de fora gira em volta daqui
## Por cima do ombro (ADR-122, da Véspera): mais perto e baixa, com a moto à esquerda da tela.
const SHOULDER_OFFSET := Vector3(0.82, 0.59, 2.42)
const SHOULDER_SWING := 0.32  ## m: na curva a câmera abre para fora e deixa a moto entrar (ADR-125)
const SHOULDER_FOV := Vector2(69.0, 82.0)
const SHOULDER_ROOM := 0.55  ## m até o muro: menos que isso, a câmera passa para o outro ombro
const CHASE_RATE := 5.0  ## 1/s da troca de visão
const FOV_MIN := 72.0
const FOV_MAX := 95.0


func setup(track: RingTrack, source: Node, start_s: float, start_x: float) -> void:
	if stats == null:
		stats = BikeStats.new()
	sim = BikeSim.new(stats, track)
	sim.s = start_s
	sim.x = start_x
	sim.float_on()
	intent_source = source
	_apply_transform()


func _ready() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0.0, EYE_HEIGHT, EYE_FORWARD)
	camera.near = 0.05
	camera.far = RenderQuality.far()  # celular e qualidade baixa veem menos longe (ADR-56, ADR-107)
	camera.add_to_group(RenderQuality.EYES)
	camera.fov = FOV_MIN
	add_child(camera)
	camera.make_current()
	_build_view_model()
	_chase = 1.0 if ViewMode.third else 0.0


func _physics_process(delta: float) -> void:
	if sim == null or intent_source == null:
		return
	var intent: BikeIntent = intent_source.call("get_intent")
	stick_x = intent.steer
	if _fallen:
		intent = BikeIntent.new(0.0, 0.0, 0.0)
	_update_look(intent, delta)
	flame_wanted = false
	if combat:
		var lance_dt := delta * lance_time_boost
		var attack := intent.attack  # só no clique (ADR-35), nunca pelo acelerador
		var shield := intent.shield  # só no comando de aparar (ADR-43), nunca no freio
		_throttle = intent.throttle
		_brake = intent.brake
		pedal = minf(1.0, intent.stick().length()) if intent.stick().y > -0.1 or sim.free_hull else 0.0
		if boosting:
			attack = false  # sem armas no boost (ADR-48)
			shield = false
		attack = weapon_input(intent, attack)
		# Mirar (F): pistola, metralhadora e bazuca (ADR-72).
		var aims := gun.drawn or loadout.holding(WeaponCatalog.MACHINE_GUN) or loadout.holding(WeaponCatalog.BAZOOKA) \
				or (loadout.holding(WeaponCatalog.SHOTGUN) and shotgun.reload_left <= 0.0) or loadout.holding(WeaponCatalog.CROSSBOW)
		aiming = aims and intent.shield and not boosting and not _fallen
		if not loadout.holding_primary() or sword.is_swinging() or loadout.holding(WeaponCatalog.SHIELD):
			shield = false  # só a primária apara (ADR-73), e não no meio do golpe; com tiro, aparar vira mirar (ADR-48)
		bazooka.step(lance_dt, rules_of(WeaponCatalog.BAZOOKA), loadout.holding(WeaponCatalog.BAZOOKA) and not boosting and not _fallen)
		_step_shotgun(lance_dt)
		_step_nuke(lance_dt)
		_step_gadgets(lance_dt)
		_step_sword(delta * minf(lance_time_boost, MELEE_BOOST))
		_step_guard(delta * minf(lance_time_boost, MELEE_BOOST))
		_step_machine_gun(lance_dt, intent.attack and not boosting and not _fallen)
		gun.step(lance_dt, rules_of(WeaponCatalog.GUN))
		if gun.drawn:
			if attack and not _attack_was and not _fallen:
				_fire_gun()
			_attack_was = attack
			attack = false
		else:
			_attack_was = false
		if intent.thrust and loadout.holding(WeaponCatalog.LANCE) and not _fallen and lance_state.thrust_time < 0.0 and not lance_state.broken:
			lance_state.start_thrust(rules_of(WeaponCatalog.LANCE))
			Sfx.play_at(self, &"whoosh", global_position + Vector3.UP * 1.2, -8.0)
		var was_shielding := lance_state.shielding
		lance_state.step(attack and not _fallen, shield and not _fallen, lance_dt, rules_of(WeaponCatalog.LANCE))
		if lance_state.shielding and not was_shielding:
			# O tapa da aparada (ADR-43): sopro curto e agudo da lança subindo.
			Sfx.play_at(self, &"whoosh", global_position + Vector3(-0.5, 1.6, -0.6), -10.0, 1.4)
		if free_aim:
			aim_choice = 0.0
			lance_state.free_aim_at(camera.position if camera != null else Vector3(0, EYE_HEIGHT, EYE_FORWARD),
					look_direction(), rules, lance_dt, aim_lateral, aim_strength)
		else:
			lance_state.free_aim = false
			aim_choice = intent.aim
			lance_state.aim(aim_lateral, intent.aim, aim_strength, rules.lance_assist, rules, delta, true,
					sim.lean + sim.wobble_angle(), aim_target_lean, intent.aim_side)
	_update_nitro()
	if combat and (intent.attack or intent.thrust or intent.shield or aiming or sword.is_swinging() or lance_state.is_lowered() or guard.open):
		sim.square_up()  # atacou: a moto volta para a mira (ADR-184)
	sim.agility = ViewMode.agility()
	sim.follow = ViewMode.follow()
	sim.step(intent, delta)
	if sim.events.has(&"dash"):
		Sfx.play_at(self, &"whoosh", global_position + Vector3.UP, -5.0, 1.25)
		_fov_punch = maxf(_fov_punch, 13.0)
	if sim.events.has(&"burst"):
		Sfx.play_at(self, &"whoosh", global_position + Vector3.UP, -7.0, 0.8)
	if sim.bursting:
		_fov_punch = move_toward(_fov_punch, 9.0, delta * 80.0) if _fov_punch < 9.0 else _fov_punch
	sync_visuals(delta)
	_update_lance_sway(delta)
	_update_camera_fx(delta)


## Dispara: com o mouse preso, para onde se olha (o ponto 40 m à frente da câmera); sem ele,
## para `gun_target`, ou reto. Um pouco de erro, tranco na mão, clarão e som.
## Troca de arma e rastro de fogo (ADR-46, ADR-54). R ou roda passam para a próxima, 1/2/3
## escolhem o coldre; a que sai vai para o coldre. Com o fogo na mão, segurar o clique solta o
## rastro. Devolve o clique que sobra para a lança.
func weapon_input(intent: BikeIntent, attack: bool) -> bool:
	flame_wanted = false
	swing_held = false
	guard_held = false
	_xb_held = false
	if not _fallen and not boosting:
		var changed := false
		if intent.select_pos >= 0 and intent.select_pos < loadout.order().size():
			var id: StringName = loadout.order()[intent.select_pos]
			changed = id != loadout.active
			loadout.active = id
		elif intent.select >= 0:
			changed = loadout.select(intent.select)
		elif intent.swap:
			changed = loadout.cycle(intent.swap_dir)
		if changed:
			swapped.emit()
		if changed and is_inside_tree():
			Sfx.play_at(self, &"clang", global_position + Vector3.UP * 1.2, -14.0, 1.6)
	_sync_weapons()
	if loadout.holding(WeaponCatalog.FIRE):
		flame_wanted = attack and not _fallen
		return false
	if loadout.holding(WeaponCatalog.BAZOOKA):
		# Bazuca (ADR-55): um clique, um foguete. Sem foguete, clique em seco.
		if attack and not _trigger_was and not _fallen and not boosting:
			if bazooka.fire():
				_fire_bazooka()
			elif is_inside_tree():
				Sfx.play_at(self, &"crack", global_position + Vector3.UP * 1.2, -18.0, 1.5)
		_trigger_was = attack
		return false
	if loadout.holding(WeaponCatalog.SHOTGUN):
		if attack and not _trigger_was and not _fallen and not boosting and shotgun.fire(rules_of(WeaponCatalog.SHOTGUN)):
			_fire_shotgun()
		_trigger_was = attack
		return false
	if loadout.holding(WeaponCatalog.NUKE):
		if attack and not _trigger_was and not _fallen and not boosting and _press < 0.0:
			_press = 0.0
		_trigger_was = attack
		return false
	if loadout.holding(WeaponCatalog.CROSSBOW):
		_xb_held = attack and not _fallen and not boosting  # carrega e solta no passo da física
		return false
	if loadout.holding(WeaponCatalog.FLASH) or loadout.holding(WeaponCatalog.DRONE):
		if attack and not _trigger_was and not _fallen and not boosting:
			if loadout.holding(WeaponCatalog.FLASH):
				_throw_flash()
			else:
				_send_drone()
		_trigger_was = attack
		return false
	if loadout.holding(WeaponCatalog.MACHINE_GUN):
		if attack and not _trigger_was and machine_gun.is_dry() and is_inside_tree():
			Sfx.play_at(self, &"crack", global_position + Vector3.UP * 1.2, -18.0, 1.7)  # clique em seco
		_trigger_was = attack  # a metralhadora atira no passo da física enquanto o clique está seguro
		return false
	if loadout.holding(WeaponCatalog.SHIELD):
		# O botão de aparar abre o escudo (ADR-136); atacar o arremessa, uma vez por aperto (ADR-137).
		guard_held = intent.shield and not _fallen and not boosting
		if attack and not _trigger_was and not _fallen and not boosting:
			_throw_shield()
		_trigger_was = attack
		return false
	if WeaponCatalog.is_swung(loadout.active):
		# Espada (ADR-63), bastão (ADR-72) e machado (ADR-89): um toque, um golpe; seguro, gira até cansar (ADR-106, ADR-124).
		# Pedir para aparar solta o giro.
		swing_held = attack and not intent.shield and not _fallen and not boosting
		if swing_held and sword.swing() and is_inside_tree():
			Sfx.play_at(self, &"slash", global_position + Vector3(-1.0, 1.4, -0.5), -6.0 + 4.0 * sword.swing_charge,
					(0.75 if loadout.holding(WeaponCatalog.AXE) else 1.1) - 0.2 * sword.swing_charge)
			if melee_rules().sword_sweep:  # torce o corpo para trás, tomando impulso
				_arms.call("impulse", Vector3(1.5, 5.5, -3.0))
				motion.view_kick(Vector3(0.3, 0.9, 0.8))
			else:
				_arms.call("impulse", Vector3(-1.5, 2.0, 0.0))
			if perks.has(&"onda") and loadout.holding(WeaponCatalog.SWORD) and sword.swing_charge >= 0.99:
				var origin := sim.world_position() + sim.surface_up() * 1.1 + sim.aim * 1.5
				wave_fired.emit(origin, (_aim_point(origin) - origin).normalized())
		_trigger_was = attack
		return false
	_trigger_was = false
	return attack


func _throw_shield() -> void:
	var force := guard.launch(rules_of(WeaponCatalog.SHIELD))
	var origin := global_transform * (KNUCKLE_OUT + Vector3(0.0, 0.1, -0.8)) if is_inside_tree() else sim.world_position() + sim.surface_up()
	if force <= 0.0:
		if is_inside_tree():
			Sfx.play_at(self, &"crack", origin, -18.0, 1.6)
		return
	_throwing = 1.0
	if is_inside_tree():
		_arms.call("impulse", Vector3(-4.0, -5.0, 2.0))
		motion.view_kick(Vector3(0.1, -0.7, -0.5))
	# Sem mouse, sai para a frente: o alvo da pistola pode estar do outro lado da arena. O árbitro corrige para o rival.
	var dir := (_aim_point(origin) - origin).normalized() if free_aim and camera != null and is_inside_tree() else sim.aim
	shield_thrown.emit(origin, dir, force)


func _step_guard(dt: float) -> void:
	var was := guard.open
	guard.step(dt, rules_of(WeaponCatalog.SHIELD), guard_held)
	if not is_inside_tree():
		return
	var at := global_position + Vector3.UP * 1.2
	if guard.opened_now:
		Sfx.play_at(self, &"void_on", at, -9.0, 1.9)
		Sfx.play_at(self, &"hum", at, -14.0, 1.5)
		_arms.call("impulse", Vector3(-3.0, 1.0, -1.0))
		motion.view_kick(Vector3(0.2, 0.0, 0.0))
	elif guard.dry:
		Sfx.play_at(self, &"crack", at, -18.0, 1.6)
	elif was and not guard.open and guard.reserve <= 0.0:
		Sfx.play_at(self, &"zap", at, -8.0, 0.55)  # acabou


func _step_sword(dt: float) -> void:
	var grounded := sim.mode == BikeSim.Mode.TRACK or sim.mode == BikeSim.Mode.FIELD
	var alone := WeaponCatalog.self_charging(loadout.active)
	var holding := WeaponCatalog.is_swung(loadout.active) and not boosting and not _fallen
	# Bastão e machado não raspam: carregam sozinhos na mão, mais devagar que a lâmina raspando (ADR-72).
	var own := melee_rules()
	sword.step(dt, own, holding, grounded and not alone, sim.speed, swing_held and can_spin)
	if alone and holding and sword.phase == SwordState.Phase.IDLE:
		sword.charge = minf(1.0, sword.charge + dt / own.sword_charge_time)
	if not is_inside_tree():
		return
	if sword.turns != _turns:
		_turns = sword.turns
		Sfx.play_at(self, &"whoosh", global_position + Vector3(-1.0, 1.4, -0.5), -9.0, 0.75 if loadout.holding(WeaponCatalog.AXE) else 1.05)
	if sword.charge >= 1.0 and not _sword_full:
		Sfx.play_at(self, &"zap", global_position + Vector3(-1.2, 0.3, 1.0), -10.0, 1.6)  # lâmina cheia
	_sword_full = sword.charge >= 1.0
	_hum_left -= dt
	if sword.scraping and _hum_left <= 0.0:
		_hum_left = 0.55
		Sfx.play_at(self, &"hum", global_position + Vector3(-1.5, 0.1, 1.5), -22.0 + 8.0 * sword.charge, 0.8 + 0.4 * sword.charge)


## Troca o arsenal (ADR-54): a lança volta para a mão.
func set_weapons(weapons: Array) -> void:
	# Na arena livre vem o arsenal inteiro: o coldre aceita quantas da categoria vierem (ADR-72).
	var most := 1
	for c in WeaponCatalog.CATEGORIES:
		most = maxi(most, weapons.filter(func(w: StringName) -> bool: return WeaponCatalog.slot_of(w) == c).size())
	loadout = Loadout.new(weapons, most)
	build_weapon_rules()
	_sync_weapons()


## Começo de luta: pentes e reservas cheios pelas regras de cada arma.
func refill_ammo() -> void:
	gun.tops_up = true
	shotgun.tops_up = true
	guard.refill()
	gun.ammo = rules_of(WeaponCatalog.GUN).gun_ammo
	machine_gun.refill(rules_of(WeaponCatalog.MACHINE_GUN))
	bazooka.refill(rules_of(WeaponCatalog.BAZOOKA))
	shotgun.refill(rules_of(WeaponCatalog.SHOTGUN))
	nuke.refill(rules_of(WeaponCatalog.NUKE))
	flash.refill(rules_of(WeaponCatalog.FLASH))
	crossbow.refill()
	drone.refill(rules_of(WeaponCatalog.DRONE))


## Monta as regras de cada arma: diferenças próprias (bastão) e melhorias (`mods_of(id)` devolve
## os mods, ADR-73). Chamar de novo se `rules` mudar.
func build_weapon_rules(mods_of: Callable = Callable()) -> void:
	if mods_of.is_valid():
		_mods_of = mods_of
	weapon_rules = {}
	for id in loadout.order():
		var own := WeaponStats.rules_for(rules, id, _mods_of.call(id) if _mods_of.is_valid() else [])
		if own != rules:
			weapon_rules[id] = own
	if _flash_model != null:
		_flash_model.kind = rules_of(WeaponCatalog.FLASH).flash_rest
	if _drone_model != null:
		_drone_model.parts = rules_of(WeaponCatalog.DRONE).drone_parts
	if _axe != null:  # ABISMO FUNDO: a energia do tamanho do alcance
		_axe.set("grow", rules_of(WeaponCatalog.AXE).sword_reach_out / float(WeaponStats.TABLE[WeaponCatalog.AXE].sword_reach_out))
	if _sword != null:
		_sword.scale = Vector3.ONE * (rules_of(WeaponCatalog.SWORD).sword_length / rules.sword_length)


func rules_of(id: StringName) -> JoustRules:
	return weapon_rules.get(id, rules)


## A arma na mão: decide a couraça (ADR-109).
func held_weapon() -> StringName:
	return loadout.active


## Arma de golpe na mão (ou a última): bastão ou espada. O árbitro usa para saber as regras.
func melee_id() -> StringName:
	return loadout.active if WeaponCatalog.is_swung(loadout.active) else WeaponCatalog.SWORD


func melee_rules() -> JoustRules:
	return rules_of(melee_id())


## NITRO (ADR-73): soltando fogo, a moto anda mais.
var _stats_plain: BikeStats
var _stats_nitro: BikeStats


func _update_nitro() -> void:
	if not perks.has(&"nitro"):
		return
	if _stats_nitro == null:
		_stats_plain = sim.stats
		_stats_nitro = sim.stats.duplicate()
		_stats_nitro.max_speed *= 1.18
		_stats_nitro.acceleration *= 2.0
	sim.stats = _stats_nitro if flame_on and not _fallen else _stats_plain


## Troca os números da moto no meio da luta (sandbox, ADR-150).
func set_stats(s: BikeStats) -> void:
	stats = s
	sim.stats = s
	_stats_plain = null
	_stats_nitro = null


## A pistola e a lança seguem a arma na mão.
func _sync_weapons() -> void:
	gun.owned = loadout.has(WeaponCatalog.GUN)
	gun.drawn = loadout.holding(WeaponCatalog.GUN)
	lance_state.holstered = not loadout.holding(WeaponCatalog.LANCE)


## Onde as chamas ficam na pista (mundo): atrás da roda de trás, no rumo do escapamento. O
## árbitro põe as chamas aqui (ADR-54; pós-combustor no ADR-72).
func flame_ground() -> Vector3:
	var forward := sim.hull_vector()
	return sim.world_position() - forward * 1.9 + sim.surface_up() * 0.05


## Boca do escapamento (pós-combustor, ADR-72): o jato sai daqui PARA TRÁS.
func flame_origin() -> Vector3:
	return sim.world_position() - sim.hull_vector() * 1.15 + sim.surface_up() * 0.55


## Para onde o jato do pós-combustor vai: para trás da moto.
func flame_direction() -> Vector3:
	return -sim.hull_vector()


## Mira da arma na mão: o olhar (mouse preso), o rival à frente ou reto.
func _aim_point(muzzle: Vector3) -> Vector3:
	if free_aim and camera != null:
		return camera.global_position - camera.global_transform.basis.z * _aim_range()
	if gun_target is Vector3:
		return gun_target
	return muzzle - global_transform.basis.z * 40.0


## A que distância o tiro cruza o centro da tela. No olho, longe; de fora a arma está abaixo da câmera, então
## o ponto é a distância do rival à frente (sem ninguém, longe também).
func _aim_range() -> float:
	if _chase <= 0.0 or not (gun_target is Vector3):
		return 60.0
	return clampf(camera.global_position.distance_to(gun_target), 10.0, 60.0)


## Mira da bazuca (ADR-59). Com o mouse, o centro da tela fica no chão a uns 14 m (a câmera é
## um pouco inclinada para baixo), e o foguete estouraria ali. Então: rival perto do centro da
## tela = trava nele; senão, segue o olhar sem a inclinação de base (voa reto, na altura do horizonte).
const ROCKET_LOCK_ANGLE := deg_to_rad(10.0)


func _rocket_aim(muzzle: Vector3) -> Vector3:
	if aiming and camera != null:
		return camera.global_position - camera.global_transform.basis.z * 80.0  # mirando: o centro da luneta (ADR-72)
	if not (free_aim and camera != null):
		return _aim_point(muzzle)
	var eye := camera.global_position
	var look := -camera.global_transform.basis.z
	if gun_target is Vector3 and look.angle_to((gun_target as Vector3) - eye) < ROCKET_LOCK_ANGLE:
		return gun_target
	var flat := camera.global_transform.basis * (Basis(Vector3.RIGHT, -CAMERA_PITCH) * Vector3.FORWARD)
	return eye + flat * 80.0


## Disparo da bazuca (ADR-55): tranco forte no braço e na câmera, clarão, fumaça atrás.
func _fire_bazooka() -> void:
	var muzzle: Vector3 = _muzzle_of(WeaponCatalog.BAZOOKA, _bazooka.to_global(BazookaModel.MUZZLE) if _bazooka != null and _bazooka.is_inside_tree() else global_transform * (BAZOOKA_HAND + Vector3(0, 0.1, -0.74)))
	var dir := (_rocket_aim(muzzle) - muzzle).normalized()
	var spread := deg_to_rad(rules_of(WeaponCatalog.BAZOOKA).rocket_spread) * (rules.ads_spread_scale if aiming else 1.0)
	dir = dir.rotated(Vector3.UP, _rng.randf_range(-spread, spread)).normalized()
	if _bazooka != null:
		_bazooka.call("kick")
	_kick_outside(WeaponCatalog.BAZOOKA)
	if is_inside_tree():
		_recoil = 1.0
		if _arms != null:
			_arms.call("impulse", Vector3(2.5, 1.2, 0.0))
		motion.recoil(Vector3(3.0, 0.8, -1.2), 1.4, Vector3(1.1, 0.25, 0.3))
		_shake = maxf(_shake, 0.2)
		quake(0.4)
		_tube_kick = 1.0
		Sfx.play_at(self, &"rocket", muzzle, -2.0)
		ImpactFx.light_flash(get_parent(), muzzle, Color(1.0, 0.75, 0.35), 5.0, 8.0, 0.1)
	rocket_fired.emit(muzzle, dir)


## Metralhadora (ADR-72): segurando o clique, balas na cadência; o cano esquenta e abre o erro.
func _step_machine_gun(dt: float, trigger: bool) -> void:
	var own := rules_of(WeaponCatalog.MACHINE_GUN)
	var holding := loadout.holding(WeaponCatalog.MACHINE_GUN)
	var was_reloading := machine_gun.reload_left > 0.0
	var shots := machine_gun.pull(dt, own, holding and trigger) if holding else 0
	_mg_firing = shots > 0 or (holding and trigger and machine_gun.cooldown > 0.0 and machine_gun.reload_left <= 0.0)
	machine_gun.step(dt, own, _mg_firing)
	for k in shots:
		_fire_mg()
	if not is_inside_tree():
		return
	if machine_gun.reload_left > 0.0 and not was_reloading:
		Sfx.play_at(self, &"mag_out", global_position + Vector3.UP * 1.1, -6.0, 0.7)
		_mg_reload_sound = 0
	if machine_gun.reload_left > 0.0:
		var p := machine_gun.reload_progress(own)
		if _mg_reload_sound == 0 and p > 0.6:
			_mg_reload_sound = 1
			Sfx.play_at(self, &"mag_in", global_position + Vector3.UP * 1.1, -5.0, 0.75)
		elif _mg_reload_sound == 1 and p > 0.88:
			_mg_reload_sound = 2
			Sfx.play_at(self, &"mag_in", global_position + Vector3.UP * 1.1, -5.0, 1.3)  # puxa o ferrolho


## Erro máximo do próximo tiro da metralhadora, em radianos. O retículo da HUD mostra este valor.
func mg_spread_now() -> float:
	var own := rules_of(WeaponCatalog.MACHINE_GUN)
	return deg_to_rad(own.mg_spread + own.mg_heat_spread * machine_gun.heat) * (rules.ads_spread_scale if aiming else 1.0)


## Para onde a metralhadora aponta agora, no mundo.
func mg_aim_point() -> Vector3:
	return _aim_point(_mg.to_global(MachineGunModel.MUZZLE) if _mg != null and _mg.is_inside_tree() else global_position + Vector3.UP)


func _fire_mg() -> void:
	var own := rules_of(WeaponCatalog.MACHINE_GUN)
	var muzzle: Vector3 = _muzzle_of(WeaponCatalog.MACHINE_GUN, _mg.to_global(MachineGunModel.MUZZLE) if _mg != null and _mg.is_inside_tree() else global_transform * (RiderArmsModel.GUN_HAND + Vector3(0, 0.05, -0.8)))
	var dir := (_aim_point(muzzle) - muzzle).normalized()
	var spread := mg_spread_now()
	dir = dir.rotated(Vector3.UP, _rng.randf_range(-spread, spread)).rotated(global_transform.basis.x, _rng.randf_range(-spread, spread)).normalized()
	if is_inside_tree():
		if _mg != null:
			_mg.call("kick")
		_kick_outside(WeaponCatalog.MACHINE_GUN)
		_recoil = minf(1.0, _recoil + 0.45)
		_arms.call("impulse", Vector3(0.5, _rng.randf_range(-0.3, 0.3), 0.0))
		motion.recoil(Vector3(_rng.randf_range(1.4, 2.4), _rng.randf_range(-1.3, 1.3), _rng.randf_range(-1.0, 1.0)), _rng.randf_range(1.2, 1.8),
				Vector3(_rng.randf_range(0.05, 0.11), _rng.randf_range(-0.06, 0.06), 0.0))
		_shake = maxf(_shake, 0.03)
		Sfx.play_at(self, &"mg", muzzle, -7.0, _rng.randf_range(0.92, 1.08))
		if _rng.randf() < 0.35:
			ImpactFx.light_flash(get_parent(), muzzle, Color(1.0, 0.8, 0.4), 2.5, 5.0, 0.04)
		_eject_casing()
	mg_fired.emit(muzzle, dir, own.mg_damage * (1.0 + machine_gun.heat if perks.has(&"moedor") else 1.0))


## Cápsula voando pela janela da direita (ADR-72): leva a velocidade da moto e cai na pista.
func _eject_casing() -> void:
	if _casings == null:
		_casings = CasingFx.new()
		get_parent().add_child(_casings)
	var at: Vector3 = _mg.to_global(MachineGunModel.EJECT) if _mg != null else global_position + Vector3.UP * 1.1
	var right := global_transform.basis.x
	var up := sim.surface_up()
	var vel := sim.forward_vector() * sim.speed + right * _rng.randf_range(2.5, 4.0) + up * _rng.randf_range(1.8, 3.2) \
			+ global_transform.basis.z * _rng.randf_range(0.5, 1.5)
	_casings.call("eject", at, vel, sim.world_position(), up)


## Escopeta (ADR-91): os dois tiros saem de `weapon_input`; aqui andam a recarga e os sons dela.
func _step_shotgun(dt: float) -> void:
	var own := rules_of(WeaponCatalog.SHOTGUN)
	var in_hand := loadout.holding(WeaponCatalog.SHOTGUN) and not boosting and not _fallen
	shotgun.step(dt, own, in_hand)
	if not in_hand:
		_sg_events = 0
		return
	if perks.has(&"disparo_ar") and shotgun.air_shot(own):
		_fire_shotgun(true)
	if shotgun.reload_left <= 0.0:
		_sg_events = 0
		return
	var p := shotgun.reload_progress(own)
	var events := [ShotgunAnim.TOSS, ShotgunAnim.CATCH, ShotgunAnim.OPEN, ShotgunAnim.SEATED, ShotgunAnim.SHUT, ShotgunAnim.BACK]
	if _sg_events > 0 and p < float(events[_sg_events - 1]):
		_sg_events = 0  # o tiro cancelou uma recarga e já começou outra (ADR-135)
		_sg.set_shells(true)
	while _sg_events < events.size() and p >= float(events[_sg_events]):
		if is_inside_tree():
			var at := global_position + Vector3.UP * 1.2
			match _sg_events:
				0:
					Sfx.play_at(self, &"whoosh", at, -10.0, 1.3)
				1:
					Sfx.play_at(self, &"mag_in", at, -9.0, 0.7)
					_arms.call("impulse", Vector3(-1.0, 0.6, 0.0))
					motion.view_kick(Vector3(-0.1, 0.0, 0.04))
				2:
					Sfx.play_at(self, &"mag_out", at, -6.0, 0.8)
					_sg.eject(self)
				3:
					Sfx.play_at(self, &"mag_in", at, -6.0, 1.15)
					_sg.set_shells(true)
				4:
					Sfx.play_at(self, &"mag_in", at, -3.0, 0.55)
					motion.view_kick(Vector3(0.14, 0.0, -0.05))
				5:
					Sfx.play_at(self, &"thud", at, -16.0, 1.8)
					motion.view_kick(Vector3(-0.06, 0.05, 0.0))
		_sg_events += 1


func _fire_shotgun(air: bool = false) -> void:
	var muzzle: Vector3 = _muzzle_of(WeaponCatalog.SHOTGUN, _sg.to_global(ShotgunModel.MUZZLE) if _sg != null and _sg.is_inside_tree() else global_transform * (RiderArmsModel.GUN_HAND + Vector3(0, 0.05, -0.5)))
	var dir := (_aim_point(muzzle) - muzzle).normalized()
	if is_inside_tree():
		_sg.kick()
		_kick_outside(WeaponCatalog.SHOTGUN)
		Sfx.play_at(self, &"shotgun", muzzle, -1.0, _rng.randf_range(0.94, 1.06))
		ImpactFx.light_flash(get_parent(), muzzle, Color(1.0, 0.75, 0.35), 6.0, 10.0, 0.08)
		ImpactFx.streaks(get_parent(), muzzle, Color(1.0, 0.7, 0.3), 12, 14.0, 0.18)
		if not air:
			_recoil = 1.0
			_arms.call("impulse", Vector3(3.2, _rng.randf_range(-0.8, 0.8), 0.0))
			motion.recoil(Vector3(_rng.randf_range(15.0, 18.0), _rng.randf_range(-3.0, 3.0), _rng.randf_range(-3.0, 3.0)), 4.6,
					Vector3(0.85, _rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.2, 0.2)))
			_shake = maxf(_shake, 0.12)
			quake(0.18)
	volley_fired.emit(muzzle, dir, air)


## Granada, besta e drone (ADR-142): o tempo de cada uma e o gatilho da besta.
func _step_gadgets(dt: float) -> void:
	flash.step(dt, rules_of(WeaponCatalog.FLASH))
	drone.step(dt)
	_toss = maxf(0.0, _toss - dt * (1.0 / FlashAnim.TIME if loadout.holding(WeaponCatalog.FLASH) else 2.4))
	if flash.leaves(dt):
		_release_flash()
	if not loadout.holding(WeaponCatalog.CROSSBOW) or boosting or _fallen:
		crossbow.charge = 0.0
	var own := rules_of(WeaponCatalog.CROSSBOW)
	var was := crossbow.charge
	var waiting := crossbow.cooldown
	var charge := crossbow.step(dt, own, _xb_held)
	if charge >= 0.0:
		_fire_crossbow(CrossbowState.power(own, charge), charge)
	if not is_inside_tree() or not loadout.holding(WeaponCatalog.CROSSBOW):
		return
	var at := global_position + Vector3.UP * 1.2
	if was <= 0.0 and crossbow.charge > 0.0:
		Sfx.play_at(self, &"xb_charge", at, -9.0, 0.8 / own.xb_charge)
	elif was < 1.0 and crossbow.charge >= 1.0:
		Sfx.play_at(self, &"locked", at, -18.0, 0.8)
	if waiting > 0.0 and crossbow.cooldown <= 0.0:
		Sfx.play_at(self, &"mag_in", at, -8.0, 1.25)


func _fire_crossbow(damage: float, charge: float) -> void:
	var muzzle := _muzzle_of(WeaponCatalog.CROSSBOW, _xb.to_global(CrossbowModel.MUZZLE) if _xb != null and _xb.is_inside_tree() else global_transform * (RiderArmsModel.GUN_HAND + Vector3(0, 0.05, -0.5)))
	var dir := (_aim_point(muzzle) - muzzle).normalized()
	if is_inside_tree():
		_xb.kick()
		_kick_outside(WeaponCatalog.CROSSBOW)
		Sfx.play_at(self, &"xb_shot", muzzle, -5.0 + 5.0 * charge, lerpf(1.25, 0.95, charge))
		ImpactFx.light_flash(get_parent(), muzzle, CrossbowModel.PINK, 2.0 + 4.0 * charge, 7.0, 0.08)
		_recoil = 1.0
		_arms.call("impulse", Vector3(0.6 + 1.6 * charge, _rng.randf_range(-0.4, 0.4), 0.0))
		motion.recoil(Vector3(3.0 + 7.0 * charge, _rng.randf_range(-1.5, 1.5), 0.0), 1.0 + 2.4 * charge, Vector3(0.15 + 0.35 * charge, 0.0, 0.0))
	bolt_fired.emit(muzzle, dir, damage)


func _throw_flash() -> void:
	var origin := _muzzle_of(WeaponCatalog.FLASH, global_transform * (RiderArmsModel.GUN_HAND + Vector3(0.05, 0.2, -0.35)))
	if not flash.throw(rules_of(WeaponCatalog.FLASH)):
		if is_inside_tree():
			Sfx.play_at(self, &"crack", origin, -18.0, 1.6)
		return
	_toss = 1.0
	if is_inside_tree():
		Sfx.play_at(self, &"mag_out", origin, -4.0, 1.2)
		motion.view_kick(Vector3(0.18, -0.12, -0.12))


## O fim do golpe: ela sai para onde a mira está agora.
func _release_flash() -> void:
	if _fallen:
		return
	var origin := _muzzle_of(WeaponCatalog.FLASH, global_transform * (RiderArmsModel.GUN_HAND + Vector3(0.05, 0.2, -0.35)))
	if is_inside_tree():
		_flash_model.kick()
		_kick_outside(WeaponCatalog.FLASH)
		Sfx.play_at(self, &"whoosh", origin, -4.0, 1.15)
		ImpactFx.light_flash(_inside, _flash_model.global_position, FlashKind.color_of(_flash_model.shown()), 2.0, 1.4, 0.16)
		_arms.call("impulse", Vector3(-4.0, -2.5, 1.5))
		motion.view_kick(Vector3(-0.42, 0.2, 0.22))
	flash_thrown.emit(origin, (_aim_point(origin) - origin).normalized())


## A mão apertou e a granada acendeu: som, clarão na cor dela e faíscas nas frestas.
func _on_flash_lit() -> void:
	var tint := FlashKind.color_of(_flash_model.shown())
	var at := _flash_model.global_position
	Sfx.play_at(self, &"flash_on", at, -4.0, 0.94 + 0.05 * int(FlashKind.LIST[_flash_model.shown()].lines))
	ImpactFx.light_flash(_inside, at, tint, 2.6, 1.6, 0.28)
	motion.view_kick(Vector3(0.12, 0.0, 0.05))


func _send_drone() -> void:
	var origin := _muzzle_of(WeaponCatalog.DRONE, global_transform * (NUKE_HAND + Vector3(0.0, 0.3, -0.6)))
	if not drone.launch(rules_of(WeaponCatalog.DRONE)):
		if is_inside_tree():
			Sfx.play_at(self, &"crack", origin, -18.0, 1.5)
		return
	_toss = 1.0
	if is_inside_tree():
		_drone_model.kick()
		_kick_outside(WeaponCatalog.DRONE)
		Sfx.play_at(self, &"drone_up", origin, -3.0)
		_arms.call("impulse", Vector3(-1.5, 2.5, 0.0))
	drone_sent.emit(origin, (_aim_point(origin) - origin).normalized())


## Para onde os olhos apontam (mundo): decide quanto o clarão cega.
func gaze() -> Vector3:
	return sim.pose().basis * (look_direction() if free_aim else Vector3.FORWARD)


## NUKE (ADR-92): o clique levanta a mão direita; a bomba é chamada quando ela bate no botão.
func _step_nuke(dt: float) -> void:
	nuke.step(dt)
	_nuke_box.armed = nuke.charges > 0
	if _press < 0.0:
		return
	var before := _press
	_press += dt
	if before < PRESS_AT and _press >= PRESS_AT:
		if not loadout.holding(WeaponCatalog.NUKE) or _fallen:
			_press = -1.0
			return
		_nuke_box.press()
		_kick_outside(WeaponCatalog.NUKE)
		if is_inside_tree():
			Sfx.play_at(self, &"button", global_position + Vector3.UP * 1.2, -4.0)
			motion.view_kick(Vector3(-0.08, 0.0, 0.0))
		if nuke.fire(rules_of(WeaponCatalog.NUKE)):
			nuke_pressed.emit(nuke_point())
	if _press > 0.5:
		_press = -1.0


## O centro do círculo no chão. Com o mouse: o rumo do olhar, e a altura do olhar diz a distância.
func nuke_point() -> Vector3:
	var here := sim.world_position()
	var ahead := sim.aim * NukeState.REACH
	if sim.track.twisted:
		# Na fita torcida (ADR-103) a distância corre ao longo da rua: em linha reta cairia fora dela.
		if nuke_target is Vector3 and not free_aim:
			return NukeState.ground(sim.track, nuke_target)
		var reach := NukeState.reach_for(look.y) if free_aim else NukeState.REACH
		return NukeState.ground(sim.track, sim.track.to_world(sim.s + reach * sim.aim.dot(sim.track.tangent(sim.s)),
				clampf(sim.x + reach * sim.aim.dot(sim.track.side_at(sim.s, sim.x)), -sim.track.half_width, sim.track.half_width)))
	if free_aim:
		var flat := global_transform.basis * (Basis(Vector3.UP, look.x) * Vector3.FORWARD)
		flat.y = 0.0
		ahead = flat.normalized() * NukeState.reach_for(look.y)
	elif nuke_target is Vector3:
		ahead = (nuke_target as Vector3) - here
		ahead.y = 0.0
		ahead = ahead.limit_length(NukeState.REACH_MAX)
	return NukeState.ground(sim.track, here + ahead)


func _fire_gun() -> void:
	var own := rules_of(WeaponCatalog.GUN)
	if not gun.fire(own):
		if gun.ammo <= 0:
			Sfx.play_at(self, &"crack", global_position + Vector3.UP * 1.2, -18.0, 2.0)  # clique em seco
		return
	var muzzle: Vector3 = _muzzle_of(WeaponCatalog.GUN, _gun.to_global(GunModel.MUZZLE) if _gun != null and _gun.is_inside_tree() else global_transform * (RiderArmsModel.GUN_HAND + Vector3(0, 0.05, -0.3)))
	var dir := (_aim_point(muzzle) - muzzle).normalized()
	var spread := deg_to_rad(own.player_gun_spread) * (rules.ads_spread_scale if aiming else 1.0)
	dir = dir.rotated(Vector3.UP, _rng.randf_range(-spread, spread)).rotated(global_transform.basis.x, _rng.randf_range(-spread, spread)).normalized()
	if _gun != null:
		_gun.call("kick")
	_kick_outside(WeaponCatalog.GUN)
	_recoil = 1.0
	_arms.call("impulse", Vector3(1.2, 0.4, 0.0))
	motion.recoil(Vector3(_rng.randf_range(13.0, 16.0), _rng.randf_range(-2.4, 1.2), _rng.randf_range(-3.0, 0.8)), 2.6,
			Vector3(0.34, _rng.randf_range(-0.12, 0.12), _rng.randf_range(-0.1, 0.1)))
	_shake = maxf(_shake, 0.03)
	Sfx.play_at(self, &"shot", muzzle, -4.0)
	ImpactFx.light_flash(get_parent(), muzzle, Color(1.0, 0.8, 0.4), 3.0, 5.0, 0.06)
	var damage := 3.0 if perks.has(&"ultima_bala") and gun.ammo <= 0 else 1.0
	fired.emit(muzzle, dir, damage)
	if perks.has(&"tiro_duplo"):
		fired.emit(muzzle + global_transform.basis.x * 0.12, dir.rotated(Vector3.UP, deg_to_rad(0.35)), damage * GunState.TWIN)


## Ponto (espaço da moto) para onde a arma na mão aponta: o olhar, o rival à frente ou reto.
func _aim_target_local(hand: Vector3) -> Vector3:
	if free_aim and camera != null:
		return camera.position + look_direction() * _aim_range()
	if gun_target is Vector3 and is_inside_tree():
		return to_local(gun_target)
	return hand + Vector3(0, 0, -60.0)


## Recarga da bazuca com a mão direita (ADR-72). Devolve o alvo da mão: {xf, blend, grip,
## rocket (Transform3D do foguete solto, ou nada), grabbed}. Tempo (fração da recarga):
## 0,05–0,25 a mão vai ao suporte; 0,25 pega; 0,25–0,55 leva o foguete para cima da boca;
## 0,55–0,8 desce pela boca; 0,8 encaixa e a mão volta ao guidão.
func _rocket_reload(p: float) -> Dictionary:
	if p <= 0.0 or _bazooka_pivot == null:
		return {}
	var scale := BAZOOKA_SCALE
	var rack := Transform3D(Basis.looking_at(RACK_DIR.normalized(), Vector3.UP), RACK_TAIL)
	var tube: Transform3D = _bazooka_pivot.transform
	var axis := tube.basis * Vector3.FORWARD  # para onde a boca aponta (para cima, na recarga)
	var muzzle: Vector3 = tube * (BazookaModel.MUZZLE * scale)
	var up := (tube.basis * Vector3.BACK).cross(axis).normalized()
	if up.length() < 0.1:
		up = Vector3.BACK
	var over := Transform3D(Basis.looking_at(axis, up), muzzle + axis * 0.08)
	var seated := Transform3D(over.basis, muzzle - axis * ROCKET_BODY * scale)
	var rocket: Transform3D
	if p < 0.25:
		rocket = rack
	elif p < 0.55:
		rocket = rack.interpolate_with(over, smoothstep(0.25, 0.55, p))
	else:
		rocket = over.interpolate_with(seated, smoothstep(0.55, 0.8, p))
	var grip := rocket * BazookaModel.rocket_grip(scale)
	var blend := smoothstep(0.05, 0.22, p) * (1.0 - smoothstep(0.82, 0.98, p))
	var out := {"xf": grip, "blend": blend, "grip": 1.0 if p >= 0.23 and p < 0.8 else 0.0, "grabbed": p >= 0.25}
	if p >= 0.25 and p < BazookaModel.LOAD_END:
		out.rocket = rocket
	return out


## Suporte de foguetes no lado direito do tanque: mostra a reserva (até 3).
func _build_rocket_rack() -> void:
	var steel := LowPoly.material(Color(0.28, 0.29, 0.33), 0.8)
	var olive := LowPoly.material(Color(0.24, 0.27, 0.17), 0.1)
	LowPoly.part(_rocket_rack, LowPoly.box(RACK_TAIL + Vector3(0.0, -0.05, -0.15), Vector3(0.13, 0.02, 0.36)), olive)
	for z: float in [-0.05, -0.28]:
		LowPoly.part(_rocket_rack, LowPoly.box(RACK_TAIL + Vector3(0.0, -0.02, z), Vector3(0.14, 0.05, 0.015)), steel)
	for k in 3:
		var r := Node3D.new()
		r.name = "Rocket%d" % k
		r.transform = Transform3D(Basis.looking_at(RACK_DIR.normalized(), Vector3.UP), RACK_TAIL + Vector3(-0.045 + k * 0.045, -0.006 * k, 0.0))
		_rocket_rack.add_child(r)
		BazookaModel.build_rocket(r, BAZOOKA_SCALE)


func _update_rocket_props(show: bool, reload: Dictionary) -> void:
	_rocket_rack.visible = show
	var in_rack := bazooka.reserve - (1 if reload.get("grabbed", false) else 0)
	for k in 3:
		(_rocket_rack.get_node("Rocket%d" % k) as Node3D).visible = k < in_rack
	var rocket: Variant = reload.get("rocket")
	_loose_rocket.visible = show and rocket is Transform3D
	if _loose_rocket.visible:
		# O foguete vai com a mão (onde o braço conseguiu chegar), mas sem entortar com o punho.
		var at: Transform3D = rocket
		var palm: Vector3 = (_arms.get("right_xf") as Transform3D) * RiderArmsModel.GRIP_POINT
		at.origin += palm - at * BazookaModel.rocket_grip(BAZOOKA_SCALE) * RiderArmsModel.GRIP_POINT
		_loose_rocket.transform = at


## Pós-combustor aceso (ADR-72): clarão laranja que pisca atrás, respiros em brasa e um
## tremor no guidão. O fogo em si sai do escapamento, para trás (FireFx).
func _update_burner(dt: float) -> void:
	var on := flame_on and not _fallen
	_burner_light.visible = on
	if on:
		_burner_light.light_energy = 1.6 + 0.9 * sin(_sway_time * 37.0) * sin(_sway_time * 23.0)
		_shake = maxf(_shake, 0.03)
	_cockpit.call("set_afterburner", 1.0 if on else 0.0, dt)


## Progresso da recarga da pistola (< 0 = não está recarregando), com os sons de cada etapa.
func _reload_step() -> float:
	if gun.reload_left <= 0.0:
		_reload_events = 0
		_gun.call("set_mag", true)
		return -1.0
	var p := gun.reload_progress(rules_of(WeaponCatalog.GUN))
	var events := [0.12, 0.52, 0.78]
	if _reload_events > 0 and p < events[_reload_events - 1]:
		_reload_events = 0  # o tiro cancelou uma recarga e já começou outra (ADR-135)
		_gun.call("set_mag", true)
	while _reload_events < events.size() and p >= events[_reload_events]:
		var where := _gun.global_position
		match _reload_events:
			0:
				Sfx.play_at(self, &"mag_out", where, -10.0)
				_gun.call("set_mag", false)
				_gun.call("drop_mag", self)
			1:
				Sfx.play_at(self, &"mag_in", where, -8.0)
				_gun.call("set_mag", true)
				motion.view_kick(Vector3(0.08, 0.0, 0.0))
			2:
				Sfx.play_at(self, &"mag_in", where, -8.0, 1.5)
				motion.view_kick(Vector3(0.12, 0.0, -0.05))
		_reload_events += 1
	return p


func _update_look(intent: BikeIntent, delta: float) -> void:
	free_aim = intent.free_aim and not _fallen
	if _fallen:
		return
	if not lock_at is Vector3:
		_lock_seen = Vector2.INF
	if lock_at is Vector3:
		_flick(intent.look.x, delta)
		_hold_lock(intent.look, delta)
	elif free_aim:
		look += intent.look
		_stick(delta)
	else:
		# Sem mouse, controle nem toque, a mira vira para o lado em que se anda.
		look.y = lerpf(look.y, 0.0, 1.0 - exp(-LOOK_RECENTER_RATE * delta))
		look.x = -intent.steer * KEYS_TURN * delta
	look.y = clampf(look.y, -LOOK_PITCH_DOWN, LOOK_PITCH_UP)
	# O olhar é a mira, e a mira é o corpo: quem fica para trás é o casco (ADR-182).
	sim.turn_aim(look.x)
	if _soft_seen != Vector2.INF:
		_soft_seen.x -= look.x  # o próprio giro não é movimento do alvo
	_lock_seen.x -= look.x
	look.x = 0.0


## Mira travada (ADR-182), dada pela sessão a cada passo: o peito de quem está travado, no mundo; nulo = solta.
var lock_at: Variant = null
var stick_x := 0.0  ## o que se pede para os lados (−1 a 1)
var lock_flick := 0  ## o mouse pediu outro alvo: −1 à esquerda, +1 à direita (a sessão lê e zera)
var _flicked := 0.0
var _flick_rest := 0.0
const KEYS_TURN := 1.5  ## rad/s
const LOCK_RATE := 11.0  ## 1/s: quanto a mira volta quando o alvo passa da folga
const LOCK_SETTLE := 0.35  ## s em que ela vai até o peito, logo ao travar
const LOCK_FOLLOW := 0.72  ## do movimento do alvo que ela segue com arma de tiro; o resto é da sua mão
const LOCK_LOOSE := Vector2(2.4, 1.5)  ## m de folga em volta do peito com arma de tiro, para os lados e na altura
const LOCK_CLOSE := Vector2(0.45, 1.0)  ## m com arma de perto: presa de lado, livre da moto ao capacete
var _lock_seen := Vector2.INF  ## onde o alvo estava no passo anterior
var _lock_new := 0.0
const FLICK := 0.22  ## rad num puxão só do mouse


## A trava segura o alvo por perto, não a mira nele (ADR-184): dentro da folga quem aponta é você. Com arma de tiro a
## folga é maior e ela só segue parte do movimento; de perto, segue tudo e solta a altura.
func _hold_lock(hand: Vector2, delta: float) -> void:
	if camera == null or not is_inside_tree():
		return
	var real := delta / maxf(Engine.time_scale, 0.05)
	var to := global_transform.affine_inverse() * (lock_at as Vector3) - camera.position
	var at := Vector2(atan2(-to.x, -to.z), asin(clampf(to.normalized().y, -1.0, 1.0)) - CAMERA_PITCH)
	var far := maxf(to.length(), 2.0)
	var ranged := not (loadout.holding_primary() or loadout.holding(WeaponCatalog.SHIELD))
	var gap := LOCK_LOOSE if ranged else LOCK_CLOSE
	var room := Vector2(clampf(gap.x / far, 0.015, 0.26), clampf(gap.y / far, 0.02, 0.3))
	if _lock_seen == Vector2.INF:
		_lock_seen = at
		_lock_new = LOCK_SETTLE
	_lock_new = maxf(0.0, _lock_new - real)
	look = leash(look + hand, at, _lock_seen, room, LOCK_FOLLOW if ranged else 1.0, _lock_new > 0.0, real, 9.0 * delta)
	_lock_seen = at


## O olhar (rad) um passo depois, com o alvo em `at` e antes em `seen`: acompanha parte (`follow`) do que ele andou e só
## corrige o que passa da folga `room`. `settling`: acabou de travar, vai até o peito.
static func leash(from: Vector2, at: Vector2, seen: Vector2, room: Vector2, follow: float, settling: bool, dt: float, most: float) -> Vector2:
	var pull := Vector2(wrapf(at.x - seen.x, -PI, PI), at.y - seen.y).limit_length(most) * follow
	var off := Vector2(wrapf(at.x - from.x, -PI, PI), at.y - from.y) - pull
	if not settling:
		off -= off.clamp(-room, room)
	pull += off * (1.0 - exp(-LOCK_RATE * dt))
	return from + Vector2(clampf(pull.x, -most, most), pull.y)


## Um puxão do mouse para o lado troca o alvo travado.
func _flick(by: float, delta: float) -> void:
	_flick_rest = maxf(0.0, _flick_rest - delta)
	_flicked = _flicked * exp(-8.0 * delta) + by
	if absf(_flicked) > FLICK and _flick_rest <= 0.0:
		lock_flick = -1 if _flicked > 0.0 else 1
		_flicked = 0.0
		_flick_rest = 0.35


## A sessão diz em quem o centro da tela está (−1 = ninguém) e onde fica o peito dele.
func follow_target(id: int, chest: Vector3) -> void:
	if id != _soft_id:
		_soft_seen = Vector2.INF
	_soft_id = id
	_soft_chest = chest


## A mira acompanha (ADR-98): com arma de fogo na mão, o olhar segue parte do movimento do alvo na tela e
## escorrega um pouco para ele. O mouse continua mandando: soma por cima.
func _stick(delta: float) -> void:
	if _soft_id < 0 or camera == null or boosting or not (gun.drawn or loadout.holding(WeaponCatalog.MACHINE_GUN) or loadout.holding(WeaponCatalog.SHOTGUN) or loadout.holding(WeaponCatalog.CROSSBOW)):
		_soft_seen = Vector2.INF
		return
	var to := global_transform.affine_inverse() * _soft_chest - camera.position
	var at := Vector2(atan2(-to.x, -to.z), asin(clampf(to.normalized().y, -1.0, 1.0)) - CAMERA_PITCH)
	var before := _soft_seen
	_soft_seen = at
	if before == Vector2.INF:
		return
	look = AimHelp.follow(look, before, at, delta)


## Para onde o piloto olha, no espaço da moto.
func look_direction() -> Vector3:
	return look_basis() * Vector3.FORWARD


func look_basis() -> Basis:
	return Basis.from_euler(Vector3(look.y + CAMERA_PITCH, look.x, 0.0))


## Quanto a câmera desfaz da inclinação do piso: metade no asfalto inclinado; na parede de subir (ADR-172),
## quase nada, porque ela é o chão.
func _bank_roll() -> float:
	if sim.track.twisted:
		return sim.world_up().signed_angle_to(sim.surface_up(), sim.visual_forward()) * (1.0 - CAMERA_BANK_FACTOR)
	return Vector3.UP.signed_angle_to(sim.surface_up(), sim.visual_forward()) * (1.0 - lerpf(CAMERA_BANK_FACTOR, CAMERA_WALL_FACTOR, sim.on_wall()))


## Atualiza o visual; com dt ≤ 0 encaixa direto no estado da simulação.
func sync_visuals(dt: float) -> void:
	var bank := _bank_roll()
	_view_bank = bank if dt <= 0.0 or absf(bank - _view_bank) > 2.0 else lerpf(_view_bank, bank, 1.0 - exp(-VIEW_BANK_RATE * dt / maxf(Engine.time_scale, 0.05)))
	_visual_lean = sim.lean if dt <= 0.0 else lerpf(_visual_lean, sim.lean, 1.0 - exp(-VISUAL_LEAN_RATE * dt))
	_update_view(dt)
	_apply_transform()
	if _outside != null and _outside.visible:
		_outside.follow(_aim_point(global_transform * LanceState.HAND))


## As peças da moto reagem (ADR-186), e a gente ouve: carcaça abrindo e travando, freio de ar, vapor.
func _react(dt: float) -> void:
	if dt <= 0.0:
		return
	var vel := sim.forward_vector() * sim.speed
	var pull := (vel - _was_vel) / dt
	_was_vel = vel
	if pull.length() > 90.0:  # virou de sentido ou voltou à pista: não é aceleração
		pull = Vector3.ZERO
	var ahead := sim.visual_forward()
	var air := sim.mode == BikeSim.Mode.AIR
	var rig: BikeRig = _cockpit.get("rig")
	if sim.events.has(&"dash"):
		rig.dash(Basis.looking_at(ahead, sim.surface_up()).inverse() * sim.dash_way())
	_cockpit.call("react", dt, {"speed": sim.speed, "top": sim.stats.max_speed, "accel": pull.dot(ahead), "side": pull.dot(ahead.cross(sim.surface_up())), "yaw_rate": sim.steering,
			"gas": pedal, "turbo": sim.bursting or boosting or sim.boost_speed > 0.0 or sim.surge > 0.35, "air": air, "fall": -sim.air_vel.dot(sim.world_up()) if air else 0.0})
	_clunk = maxf(0.0, _clunk - dt)
	if rig.events.is_empty() or not is_inside_tree():
		return
	var at := global_position + Vector3.UP * 0.8
	for event in rig.events:
		match event:
			&"turbo":
				Sfx.play_at(self, &"mag_in", at, -5.0, 0.5)
				_clunk = 0.4
			&"vent":
				Sfx.play_at(self, &"sizzle", at, -13.0, 1.5)
				_clunk = 0.4
			&"open", &"shut", &"brake":
				if _clunk <= 0.0:
					Sfx.play_at(self, &"mag_out" if event == &"shut" else &"mag_in", at, -15.0, {&"open": 0.72, &"shut": 0.62, &"brake": 0.55}[event])
					_clunk = 0.5


## Anda entre as duas visões. Mirando (F) a câmera volta ao olho: a mira de cada arma é feita para ele.
func _update_view(dt: float) -> void:
	if camera == null or _head != null or _watch != null:
		return
	var want := 1.0 if ViewMode.third and not aiming else 0.0
	_chase = want if dt <= 0.0 else move_toward(_chase, want, CHASE_RATE * dt / maxf(Engine.time_scale, 0.05))
	if _chase > 0.0:
		_update_arm(dt)
	if _chase > 0.0 and _outside == null and is_inside_tree():
		_outside = RiderOutside.new()
		add_child(_outside)
		_outside.setup(self, outside_palette)
		_outside.model.call("set_damage", 1.0 - _health, 0.0)
	_inside.visible = _chase < 0.5
	if _outside != null:
		_outside.visible = _chase > 0.25


var _arm := SHOULDER_OFFSET
var _shoulder := 1.0
var _shoulder_hold := 0.0


func _orbit() -> Basis:
	return Basis.from_euler(Vector3(look.y * 0.55, look.x, 0.0))


## Leva o braço da câmera para o ombro livre: rente ao muro, troca de lado.
func _update_arm(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.05)
	var goal := SHOULDER_OFFSET
	_shoulder_hold = maxf(0.0, _shoulder_hold - real)
	if sim.mode != BikeSim.Mode.TRACK or _off_wall():
		_shoulder = 1.0
	else:
		var out := sim.track.outward(sim.s)
		var orbit := Basis.looking_at(sim.visual_forward(), sim.surface_up()) * _orbit()
		var middle := sim.x + (orbit.z * goal.z).dot(out)
		var side := orbit.x.dot(out) * goal.x
		var right := sim.track.half_width - absf(middle + side)
		var left := sim.track.half_width - absf(middle - side)
		if minf(right, left) < SHOULDER_ROOM and absf(left - right) > 0.15:
			_shoulder = -1.0 if left > right else 1.0
			_shoulder_hold = 0.45
		elif _shoulder_hold <= 0.0 and right > 1.2:
			_shoulder = 1.0
	goal.x = goal.x * _shoulder - sim.steering * SHOULDER_SWING * smoothstep(5.0, 20.0, sim.speed)
	_arm = goal if dt <= 0.0 else _arm.lerp(goal, 1.0 - exp(-9.0 * real))


## Num trecho de parede de subir, do lado dela: ali o muro é piso e a câmera não precisa caber entre eles.
func _off_wall() -> bool:
	return sim.x > 0.0 and sim.track.lift_at(sim.s) > 0.3


## A câmera está fora da moto?
func seen_from_outside() -> bool:
	return _chase >= 0.5


## Onde fica a câmera (espaço da moto), dado onde está o olho do piloto.
func _eye(at: Vector3) -> Vector3:
	if _chase <= 0.0:
		return at
	var back := CHASE_PIVOT + _orbit() * _arm
	if sim.mode == BikeSim.Mode.TRACK and not _off_wall():
		# Entre os dois muros, sempre: apertada, ela encosta na moto e sobe um pouco.
		var out := (basis * Basis(Vector3.BACK, _camera_roll)).inverse() * sim.track.outward(sim.s)
		var limit := sim.track.half_width - 0.35
		var across := sim.x + out.dot(back)
		var over := across - clampf(across, -limit, limit)
		back += Vector3.UP * minf(0.9, absf(over) * 0.6) - out * over
	elif sim.track.walled:
		var here := sim.world_position()
		var turn := (basis * Basis(Vector3.BACK, _camera_roll))
		var there := here + turn * back
		back = turn.inverse() * (sim.track.keep(here, there, 0.4) - here)
	back.y = maxf(back.y, 0.6)
	return at.lerp(Basis(Vector3.BACK, _camera_roll) * back, smoothstep(0.0, 1.0, _chase))


## Boca da arma `id`: a da mão que está à vista.
func _muzzle_of(id: StringName, inside: Vector3) -> Vector3:
	var at: Variant = _outside.arms.muzzle(id) if _outside != null and seen_from_outside() else null
	return at if at is Vector3 else inside


func _kick_outside(id: StringName) -> void:
	if _outside != null and _outside.visible and not _outside.thrown:
		_outside.arms.kick(id)


func _apply_transform() -> void:
	if sim == null:
		return
	var forward := sim.visual_forward()
	var up := sim.surface_up()
	var look := Basis.looking_at(forward, up)
	var lean := _visual_lean + sim.wobble_angle()  # positivo em volta de forward baixa o lado direito
	global_transform = Transform3D(look.rotated(forward, lean), sim.world_position() + up * sim.lift)
	if _fallen:
		global_transform = global_transform * Transform3D(Basis(Vector3.UP, _spin) * Basis(Vector3.FORWARD, _tilt), Vector3.ZERO)
	if camera != null and _head == null and _watch == null:
		# A câmera quase não acompanha a inclinação da moto (ADR-120), e acompanha metade da da parede (R-05).
		# Na fita torcida (ADR-103) a câmera vai inteira com o asfalto: ele é o chão.
		var follow := lerpf(LEAN_FOLLOW.x, LEAN_FOLLOW.y, _chase)
		var roll := lean * (1.0 - follow) + _view_bank
		_camera_roll = roll
		camera.basis = Basis(Vector3.BACK, roll) * look_basis()
		camera.position = _eye(Vector3(0.0, EYE_HEIGHT, EYE_FORWARD))
		var lens := Vector2(FOV_MIN, FOV_MAX).lerp(SHOULDER_FOV, _chase)
		var fov := lerpf(lens.x, lens.y, clampf(sim.speed / sim.stats.max_speed, 0.0, 1.2)) + _fov_punch + _boost_fx * 14.0
		camera.fov = lerpf(fov, rules.ads_fov if rules != null else fov, _ads)


## View model (ADR-24, ADR-20): frente da moto, braços e lança presos à moto, não à câmera,
## para inclinarem com ela. A lança fica num pivô na mão esquerda e balança com inércia.
func _build_view_model() -> void:
	_inside = Node3D.new()
	_inside.name = "Inside"
	add_child(_inside)
	_cockpit = CockpitModel.new()
	_inside.add_child(_cockpit)
	var arms: Node3D = RiderArmsModel.new()
	_inside.add_child(arms)
	_arms = arms
	_lance_pivot = Node3D.new()
	_lance_pivot.name = "LancePivot"
	_lance_pivot.position = RiderArmsModel.LANCE_GRIP
	_lance_rest = lance_state.basis(rules, 0.0)
	_lance_pivot.basis = _lance_rest
	_inside.add_child(_lance_pivot)
	_lance = LanceModel.new()
	_lance_pivot.add_child(_lance)
	# Pistola na mesma mão (ADR-46): aparece no lugar da lança e aponta para onde se mira.
	_gun_pivot = Node3D.new()
	_gun_pivot.name = "GunPivot"
	_gun_pivot.position = RiderArmsModel.GUN_HAND
	_gun_pivot.visible = false
	_inside.add_child(_gun_pivot)
	_gun = GunModel.new()
	_gun.set("accent", Color(1.0, 0.45, 0.35))
	_gun_pivot.add_child(_gun)
	# Lança-chamas do rastro de fogo (ADR-54): mesma mão, mesma pega.
	_torch_pivot = Node3D.new()
	_torch_pivot.name = "TorchPivot"
	_torch_pivot.position = RiderArmsModel.GUN_HAND
	_torch_pivot.visible = false
	_inside.add_child(_torch_pivot)
	_torch = TorchModel.new()
	_torch.scale = Vector3.ONE * 1.25  # um pouco maior: deitado na direção do olhar ele encurta
	_torch_pivot.add_child(_torch)
	# Bazuca (ADR-55): mesma mão, tubo no ombro.
	_bazooka_pivot = Node3D.new()
	_bazooka_pivot.name = "BazookaPivot"
	_bazooka_pivot.position = BAZOOKA_HAND
	_bazooka_pivot.visible = false
	_inside.add_child(_bazooka_pivot)
	_bazooka = BazookaModel.new()
	_bazooka.scale = Vector3.ONE * BAZOOKA_SCALE  # menor que no mundo: colada no olho ela tomaria meia tela
	_bazooka.set("hand_loading", true)  # o foguete da recarga vem na mão direita (ADR-72)
	_bazooka.set("back_blast", false)  # o jato de trás passaria pela câmera
	_bazooka_pivot.add_child(_bazooka)
	# Metralhadora (ADR-72): mesma mão, na altura do quadril; mirando, sobe para o olho.
	_mg_pivot = Node3D.new()
	_mg_pivot.name = "MachineGunPivot"
	_mg_pivot.position = RiderArmsModel.GUN_HAND
	_mg_pivot.visible = false
	_inside.add_child(_mg_pivot)
	_mg = MachineGunModel.new()
	_mg_pivot.add_child(_mg)
	# Escopeta (ADR-91) e o botão da NUKE (ADR-92): mesma mão.
	_sg_pivot = Node3D.new()
	_sg_pivot.name = "ShotgunPivot"
	_sg_pivot.position = RiderArmsModel.GUN_HAND
	_sg_pivot.visible = false
	_inside.add_child(_sg_pivot)
	_sg = ShotgunModel.new()
	_sg.cloth = (RiderArmsModel.COLORS.blue as Color).lightened(0.12)
	_sg_pivot.add_child(_sg)
	_sg_shells = ShotgunModel.pair()
	_sg_shells.visible = false
	_inside.add_child(_sg_shells)
	_nuke_pivot = Node3D.new()
	_nuke_pivot.name = "NukePivot"
	_nuke_pivot.position = NUKE_HAND
	_nuke_pivot.visible = false
	_inside.add_child(_nuke_pivot)
	_nuke_box = NukeBoxModel.new()
	_nuke_pivot.add_child(_nuke_box)
	# Granada de luz, besta de neon e drone (ADR-142): mesma mão.
	_flash_model = FlashModel.new()
	_flash_model.pressed.connect(func() -> void: Sfx.play_at(self, &"flash_grip", global_position + Vector3.UP * 1.2, -6.0))
	_flash_model.lit_up.connect(_on_flash_lit)
	_flash_pivot = _hold(_flash_model, "FlashPivot", RiderArmsModel.GUN_HAND)
	_xb = CrossbowModel.new()
	_xb_pivot = _hold(_xb, "CrossbowPivot", RiderArmsModel.GUN_HAND)
	_drone_model = DroneHandModel.new()
	_drone_pivot = _hold(_drone_model, "DronePivot", NUKE_HAND)
	# Escudo de choque (ADR-136): a soqueira na mão e o painel na frente da moto.
	_knuckle_pivot = Node3D.new()
	_knuckle_pivot.name = "KnucklePivot"
	_knuckle_pivot.position = KNUCKLE_HAND
	_knuckle_pivot.visible = false
	_inside.add_child(_knuckle_pivot)
	_knuckle = KnuckleModel.new()
	_knuckle_pivot.add_child(_knuckle)
	_holo = HoloShield.new()
	_holo.clear_view = 1.0
	_inside.add_child(_holo)
	# Foguete solto da recarga, na mão direita, e o suporte com a reserva no tanque (ADR-72).
	_loose_rocket = Node3D.new()
	_loose_rocket.visible = false
	_inside.add_child(_loose_rocket)
	BazookaModel.build_rocket(_loose_rocket, BAZOOKA_SCALE)
	_rocket_rack = Node3D.new()
	_rocket_rack.visible = false
	_inside.add_child(_rocket_rack)
	_build_rocket_rack()
	# Clarão do pós-combustor atrás da moto: acende o asfalto e o piloto de laranja.
	_burner_light = OmniLight3D.new()
	_burner_light.position = Vector3(0, 0.7, 1.6)
	_burner_light.light_color = Color(1.0, 0.5, 0.15)
	_burner_light.omni_range = 9.0
	_burner_light.light_energy = 0.0
	_burner_light.visible = false
	add_child(_burner_light)
	# Espada de neon (ADR-63): mão esquerda, lâmina enorme raspando no chão.
	_sword_pivot = Node3D.new()
	_sword_pivot.name = "SwordPivot"
	_sword_pivot.visible = false
	_inside.add_child(_sword_pivot)
	_sword = SwordModel.new()
	_sword.set("length", rules.sword_length)
	_sword.set("trail_scale", 0.8)
	_sword_pivot.add_child(_sword)
	# Bastão (ADR-72): mesma mão e mesma pose da espada.
	_bat = BatModel.new()
	_bat.set("length", rules.sword_length)
	_bat.set("trail_scale", 0.8)
	_bat.visible = false
	_sword_pivot.add_child(_bat)
	# Machado do Vazio (ADR-89): mesma mão; erguido em vez de raspando.
	_axe = VoidAxeModel.new()
	_axe.set("length", WeaponStats.TABLE[WeaponCatalog.AXE].sword_length)
	_axe.set("trail_scale", 0.8)
	_axe.visible = false
	_sword_pivot.add_child(_axe)
	_aura = ShieldAura.new()
	_inside.add_child(_aura)
	_boost_aura = ShieldAura.new()
	_boost_aura.set("tint", Color(1.0, 0.7, 0.2))
	_boost_aura.set("shell_alpha", 0.0)
	_boost_aura.scale = Vector3(1.15, 1.1, 1.25)
	_inside.add_child(_boost_aura)
	_smoke = ImpactFx.smoke(self, Vector3(0, 0.95, -1.0))
	_sparks = ImpactFx.sparks(self, Vector3(0.2, 0.7, -0.9))


func _hold(model: Node3D, label: String, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = label
	pivot.position = at
	pivot.visible = false
	_inside.add_child(pivot)
	pivot.add_child(model)
	return pivot


## Impacto sofrido (ADR-27): câmera treme, piloto é jogado para trás, vibração no celular.
## `from`: de onde veio o golpe (mundo), para o indicador de direção do dano (ADR-39).
var hit_from := Vector3.ZERO
var hit_time := -10.0


func on_impact(effect: EncounterResolver.Effect, from: Vector3 = Vector3.ZERO) -> void:
	if effect.rider_damage + effect.bike_damage > 0.0:
		hit_from = from
		hit_time = Time.get_ticks_msec() / 1000.0
		_fov_punch = maxf(_fov_punch, clampf((effect.rider_damage + effect.bike_damage) * 0.4, 3.0, 14.0))
	_shake = maxf(_shake, clampf(effect.wobble * 0.5 + (effect.rider_damage + effect.bike_damage) * 0.006, 0.03, 0.25))
	_knock = maxf(_knock, effect.knockback)
	if _cockpit != null and effect.rider_damage + effect.bike_damage > 0.0:
		(_cockpit.get("rig") as BikeRig).hit(maxf(effect.knockback, 0.35), signf((global_transform.affine_inverse() * from).x) if from != Vector3.ZERO else 0.0)
	if _arms != null:
		# O corpo leva o tranco: joga para trás e torce para o lado de onde veio.
		var side := signf((global_transform.affine_inverse() * from).x) if from != Vector3.ZERO else 0.0
		_arms.call("impulse", Vector3(3.0 + effect.knockback * 6.0, -side * 2.0, side * 2.5))
		# E a cabeça chicoteia para o lado oposto (ADR-86).
		var hurt := clampf(0.4 + effect.knockback * 1.5 + (effect.rider_damage + effect.bike_damage) * 0.03, 0.4, 2.2)
		motion.view_kick(Vector3(0.9, side * 0.8, side * 0.9) * hurt)
		motion.recoil(Vector3(2.5, -side * 2.0, side * 2.5) * hurt, 0.5 * hurt, Vector3.ZERO)
	if _outside != null and _outside.visible and not _outside.thrown and effect.rider_damage + effect.bike_damage > 0.0:
		_outside.model.call("knock", maxf(effect.knockback, 0.2), signf((global_transform.affine_inverse() * from).x) if from != Vector3.ZERO else 0.0)
		_outside.model.call("flash", Color(1.0, 0.15, 0.1) if effect.rider_damage > 0.0 else Color(1.0, 0.95, 0.85), 0.9)
	var ms := int(40 + (effect.rider_damage + effect.bike_damage) * 3.0)
	Input.vibrate_handheld(clampi(ms, 30, 220))


## Explosão por perto (ADR-59): a câmera sacode forte e por quase 1 s; o aparelho vibra.
func quake(amount: float) -> void:
	_quake = clampf(maxf(_quake, amount), 0.0, 1.2)
	_fov_punch = maxf(_fov_punch, 10.0 * amount)
	Input.vibrate_handheld(clampi(int(amount * 300.0), 40, 300))


## Tremor contínuo do chão (o trem, ADR-164): sacode a câmera sem abrir o campo de visão nem vibrar o aparelho.
func rumble(amount: float) -> void:
	_quake = clampf(maxf(_quake, amount), 0.0, 1.2)


## Golpe dado: o tranco volta pelo braço (tremor curto).
func feel_strike(amount: float) -> void:
	_shake = maxf(_shake, amount)
	if _arms != null:
		_arms.call("impulse", Vector3(amount * 12.0, amount * 8.0, 0.0))  # o tranco volta pelo braço
		motion.view_kick(Vector3(-1.4, 0.6, 0.8) * minf(amount * 3.0, 1.2))
	Input.vibrate_handheld(clampi(int(amount * 600.0), 25, 120))


## Vida no painel (0 a 1) e fumaça/faíscas na frente da moto.
func set_health(rider_ratio: float, bike_ratio: float) -> void:
	if _cockpit != null:
		_cockpit.call("set_meters", rider_ratio, bike_ratio)
	_health = rider_ratio
	ride.wear = smoothstep(0.4, 0.9, 1.0 - bike_ratio)
	if _outside != null and not _outside.thrown:
		_outside.model.call("set_damage", 1.0 - rider_ratio, 0.0)
	if _cockpit != null:  # as chapas caem da moto que está à vista (ADR-187)
		var seen: MechBike = _outside.model.get("mech") if _outside != null and _outside.visible else _cockpit.get("mech")
		seen.shed(1.0 - bike_ratio, sim.speed)
	_smoke.emitting = bike_ratio < 0.7
	_sparks.emitting = bike_ratio < 0.4


## Energia da câmera lenta no painel (barra dourada do meio).
func set_energy(ratio: float) -> void:
	if _cockpit != null:
		_cockpit.call("set_energy", ratio)


## LEDs do painel: rival fora da visão à esquerda/direita.
func set_rival_leds(left: bool, right: bool, color: Color) -> void:
	rival_leds = [left, right, color]
	if _cockpit != null:
		_cockpit.call("set_leds", left, right, color)


## Derrota (ADR-35): o piloto é arrancado da moto. A câmera (a cabeça) voa com `push`, gira para
## trás, quica e para olhando o teto; a moto, sem piloto, desliza e rodopia.
func fall(push: Vector3 = Vector3.ZERO) -> void:
	if _fallen:
		return
	_fallen = true
	if _arms != null:
		_arms.visible = false
	if _lance_pivot != null:
		_lance_pivot.visible = false
	_aura.call("set_active", false)
	var slow := 1.0 - clampf(sim.speed / 30.0, 0.0, 1.0)
	_spin_rate = lerpf(1.2, 7.5, slow)
	if is_inside_tree():
		Sfx.play_at(get_parent(), &"crash", global_position, 0.0)
	if camera == null or get_parent() == null:
		return
	if push == Vector3.ZERO:
		push = sim.forward_vector() * sim.speed * 0.6 + sim.world_up() * 2.0
	if _outside != null and seen_from_outside():
		# De fora, quem voa é o corpo; a câmera fica e acompanha (ADR-95).
		_watch = _outside.throw_rider(push, sim.tumble_track())
		if _watch != null:
			var at := camera.global_transform
			camera.top_level = true
			camera.global_transform = at
			return
	if _outside != null:
		_outside.visible = true
		_outside.model.call("detach_rider").queue_free()
		_outside.thrown = true
	var flip := global_transform.basis.x * 2.2
	_head = RiderTumble.throw(camera, get_parent(), sim.tumble_track(), push, flip)
	_head.lifetime = 0.0


func _update_camera_fx(dt: float) -> void:
	if camera == null or dt <= 0.0:
		return
	if _fallen:
		sim.speed = move_toward(sim.speed, 0.0, 7.0 * dt)
		_spin += _spin_rate * dt
		_spin_rate *= exp(-0.9 * dt)
		_tilt = move_toward(_tilt, 1.35, dt * 4.0)
	if _head != null:
		return
	_shake = maxf(0.0, _shake - dt * 0.6)
	_quake = maxf(0.0, _quake - dt * 1.1)
	_fov_punch = maxf(0.0, _fov_punch - dt * 30.0)
	_knock = maxf(0.0, _knock - dt * 2.2)
	if _fallen:
		_fall = minf(1.0, _fall + dt * 1.2)
	var jitter := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0.0) * _shake * 0.25
	if _quake > 0.0:
		# Sacode baixo e pesado, em ondas, mais um tremido fino por cima.
		var t := Time.get_ticks_msec() / 1000.0
		var q := _quake * _quake
		jitter += Vector3(sin(t * 23.0) + 0.5 * sin(t * 51.0), sin(t * 19.0 + 1.3) + 0.5 * sin(t * 47.0), 0.0) * q * 0.09
		jitter += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0.0) * q * 0.03
	var head: Vector3 = _arms.get("head_offset") if _arms != null else Vector3.ZERO
	if _watch != null:
		if camera.top_level and is_instance_valid(_watch):  # assistindo a outro jogador, a câmera já não é daqui
			_watch_fall(jitter)
		return
	# Mirando, o olho fica atrás da mira: o balanço do corpo não o tira de lá (ADR-108).
	head *= 1.0 - smoothstep(0.0, 1.0, _ads)
	head *= HEAD_SWAY
	var eye := Vector3(0.0, EYE_HEIGHT - _fall * 1.0 + _knock * 0.08, EYE_FORWARD + _knock * 0.3) + head
	camera.position = _eye(eye) + jitter * (1.0 + _chase)
	# A suspensão chega à cabeça bem mais fraca que à moto: é para sentir, não para enjoar (ADR-112).
	var soft := (1.0 - _chase) * (1.0 - _ads)
	camera.position.y -= (ride.front + ride.rear) * 0.2 * soft
	var kick := Basis(Vector3.RIGHT, _knock * 0.35 + _fall * 0.5 + jitter.y * 0.5 + (ride.pitch + ride.lift) * 0.15 * soft)
	camera.basis = Basis(Vector3.BACK, _camera_roll + _fall * 1.3 + jitter.x * 0.4) * look_basis() * kick * Basis.from_euler(motion.view_rotation() * (1.0 - 0.6 * _chase) * HEAD_SWAY)


## A câmera de fora depois da queda: segue o corpo de longe, sem girar com a moto.
func _watch_fall(jitter: Vector3) -> void:
	var up: Vector3 = _watch.call("ground_up") if _watch.has_method("ground_up") else Vector3.UP
	var body := _watch.global_position + up * 0.4
	var away := camera.global_position - body
	away -= up * away.dot(up)
	away = (away.normalized() if away.length() > 0.1 else sim.forward_vector() * -1.0) * 4.5 + up * 1.9
	var k := 1.0 - exp(-get_physics_process_delta_time() * 3.0)
	camera.global_position = sim.track.keep(body, camera.global_position.lerp(body + away, k), 0.4) + jitter
	camera.global_position.y = minf(camera.global_position.y, sim.track.ceiling - 0.4)
	camera.look_at(body, up)


## Arma → nó que a leva.
func _pivots() -> Dictionary:
	return {WeaponCatalog.LANCE: _lance_pivot, WeaponCatalog.GUN: _gun_pivot, WeaponCatalog.MACHINE_GUN: _mg_pivot,
			WeaponCatalog.BAZOOKA: _bazooka_pivot, WeaponCatalog.SHOTGUN: _sg_pivot, WeaponCatalog.NUKE: _nuke_pivot, WeaponCatalog.SHIELD: _knuckle_pivot,
			WeaponCatalog.FLASH: _flash_pivot, WeaponCatalog.CROSSBOW: _xb_pivot, WeaponCatalog.DRONE: _drone_pivot, WeaponCatalog.SWORD: _sword_pivot, WeaponCatalog.BAT: _sword_pivot, WeaponCatalog.AXE: _sword_pivot}


## Balanço da lança: mola amortecida movida pela curva (guinada), aceleração (arfagem)
## e um tremor leve com a velocidade. A ponta atrasa um pouco em relação à moto.
func _update_lance_sway(dt: float) -> void:
	if _lance_pivot == null or sim == null or dt <= 0.0:
		return
	var yaw_rate := sim.steering * 2.0
	var accel := (sim.speed - _last_speed) / dt
	_last_speed = sim.speed
	var ratio := clampf(sim.speed / sim.stats.max_speed, 0.0, 1.0)
	_sway_time += dt
	var target := Vector2(
		clampf(-accel * 0.004, -0.05, 0.05) + sin(_sway_time * 23.0) * 0.004 * ratio,
		clampf(yaw_rate * 0.05, -0.06, 0.06) + sin(_sway_time * 17.0 + 1.3) * 0.003 * ratio)
	var force := (target - _sway) * LANCE_SWAY_STIFFNESS - _sway_velocity * LANCE_SWAY_DAMPING
	_sway_velocity += force * dt
	_sway += _sway_velocity * dt
	_lance.call("set_broken", lance_state.broken)
	var real_dt := dt / maxf(Engine.time_scale, 0.05)
	_ads = move_toward(_ads, 1.0 if aiming else 0.0, real_dt * 6.0)
	var height := sim.world_position().y
	motion.step(real_dt, look, yaw_rate, accel, ratio, clampf((height - _last_height) / dt, -20.0, 20.0), _ads)
	_last_height = height
	_boost_fx = move_toward(_boost_fx, 1.0 if boosting else 0.0, real_dt * (4.0 if boosting else 1.5))
	_recoil = maxf(0.0, _recoil - real_dt * 8.0)
	_tube_kick = maxf(0.0, _tube_kick - real_dt * 2.2)
	# Onde a moto quer a lança (ADR-49): na mão da física, girada pela postura e pela aparada,
	# com o balanço; a estocada leva a MÃO à frente, não a lança sozinha.
	var lance_basis := lance_state.basis(rules_of(WeaponCatalog.LANCE), ratio) * lance_state.parry_basis() * Basis.from_euler(Vector3(_sway.x, _sway.y, 0.0))
	var lance_want := Transform3D(lance_basis, LanceState.HAND + lance_basis * Vector3(0, 0, -minf(lance_state.thrust, LanceModel.SLIDE)))
	_lance.call("extend", lance_state.thrust - LanceModel.SLIDE)
	# Onde quer a pistola: no quadril apontando para a mira; mirando, alinhada com o olhar, as
	# miras no centro da tela. Coice e recarga entram por cima (o braço absorve).
	var gun_want := Transform3D(Basis.IDENTITY, RiderArmsModel.GUN_HAND)
	var right_hand := {}
	var spare := false
	if gun.drawn and camera != null:
		var eye := camera.position
		var target_local: Vector3
		if free_aim:
			target_local = eye + look_direction() * _aim_range()
		elif gun_target is Vector3:
			target_local = to_local(gun_target)
		else:
			target_local = RiderArmsModel.GUN_HAND + Vector3(0, 0, -60.0)
		var hip_basis := Basis.looking_at((target_local - RiderArmsModel.GUN_HAND).normalized(), Vector3.UP)
		_gun_aim_basis = _gun_aim_basis.orthonormalized().slerp(hip_basis, 1.0 - exp(-25.0 * dt))
		var ads_basis := camera.basis.orthonormalized()
		var ads_origin := eye + ads_basis * Vector3(0.0, -GunModel.SIGHT_Y, -ADS_DISTANCE)
		var k := smoothstep(0.0, 1.0, _ads)
		gun_want = Transform3D(_gun_aim_basis.slerp(ads_basis, k), RiderArmsModel.aim_hand(RiderArmsModel.GUN_HAND, _gun_aim_basis).lerp(ads_origin, k))
		var rp := _reload_step()
		if rp >= 0.0:
			gun_want = gun_want * ReloadAnim.pistol_pose(rp)
			right_hand = ReloadAnim.pistol_hand(rp, _gun_pivot.transform if _gun_pivot.visible else gun_want)
			if right_hand.has("mag"):
				spare = true
		_gun.set("pull", right_hand.get("slide", 0.0))
	var torch := loadout.holding(WeaponCatalog.FIRE)
	var tube := loadout.holding(WeaponCatalog.BAZOOKA)
	var mg := loadout.holding(WeaponCatalog.MACHINE_GUN)
	if mg and camera != null:
		# Metralhadora (ADR-72): no quadril apontando para a mira; mirando, a alça de transporte
		# vem para a frente do olho. Na recarga ela tomba, o tambor cai e a mão direita traz outro (ADR-86).
		var hand := RiderArmsModel.GUN_HAND + Vector3(0.0, -0.04, 0.06)
		var target_local := _aim_target_local(hand)
		var hip_basis := Basis.looking_at((target_local - hand).normalized(), Vector3.UP)
		_gun_aim_basis = _gun_aim_basis.orthonormalized().slerp(hip_basis, 1.0 - exp(-18.0 * dt))
		var ads_basis := camera.basis.orthonormalized()
		var ads_origin := camera.position + ads_basis * Vector3(0.0, -MachineGunModel.SIGHT_Y, -0.36)
		var k := smoothstep(0.0, 1.0, _ads)
		var rp := machine_gun.reload_progress(rules_of(WeaponCatalog.MACHINE_GUN)) if machine_gun.reload_left > 0.0 else -1.0
		gun_want = Transform3D(_gun_aim_basis.slerp(ads_basis, k), RiderArmsModel.aim_hand(hand, _gun_aim_basis).lerp(ads_origin, k))
		if rp >= 0.0:
			gun_want = gun_want * ReloadAnim.mg_pose(rp)
			right_hand = ReloadAnim.mg_hand(rp, _mg_pivot.transform if _mg_pivot.visible else gun_want)
		_mg.set("pull", right_hand.get("slide", 0.0))
		_mg.set("heat", machine_gun.heat)
		_mg.set("reload", rp)
	if tube and camera != null:
		# Bazuca no ombro apontando para a mira (ADR-55); mirando, a luneta vem para o olho (ADR-72).
		var aim_local := to_local(_rocket_aim(to_global(BAZOOKA_HAND))) if is_inside_tree() else BAZOOKA_HAND + Vector3(0, 0, -60.0)
		var want_basis := Basis.looking_at((aim_local - BAZOOKA_HAND).normalized(), Vector3.UP)
		_gun_aim_basis = _gun_aim_basis.orthonormalized().slerp(want_basis, 1.0 - exp(-12.0 * dt))
		var kick := _tube_kick * _tube_kick  # sobe de uma vez e assenta suave
		var ads_basis := camera.basis.orthonormalized()
		var scope := BazookaModel.SCOPE_EYE * BAZOOKA_SCALE
		# A ocular fica um pouco abaixo e à frente do olho: o tubo aparece embaixo à esquerda e o
		# centro da tela fica livre para o retículo (ADR-72).
		var ads_origin := camera.position + ads_basis * (-scope + Vector3(0.0, -0.075, -0.3))
		var k := smoothstep(0.0, 1.0, _ads)
		var shoulder := Transform3D(_gun_aim_basis.slerp(ads_basis, k) * Basis(Vector3.RIGHT, 0.45 * kick),
				RiderArmsModel.aim_hand(BAZOOKA_HAND, _gun_aim_basis).lerp(ads_origin, k) + Vector3(0, 0.03 * kick, 0.2 * kick))
		# Recarga (ADR-72): o tubo vem em pé para a frente do peito, a mão direita traz o foguete.
		var p := bazooka.reload_progress(rules_of(WeaponCatalog.BAZOOKA))
		var dip := smoothstep(0.0, 0.18, p) * (1.0 - smoothstep(0.84, 1.0, p)) if p > 0.0 else 0.0
		var load_xf := Transform3D(Basis(Vector3.UP, -0.35) * Basis(Vector3.RIGHT, 1.25) * Basis(Vector3.FORWARD, 0.2), BAZOOKA_LOAD)
		var seat := exp(-pow((p - BazookaModel.LOAD_END) * 22.0, 2.0)) if p > 0.0 else 0.0
		gun_want = shoulder.interpolate_with(load_xf, dip) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.025 * seat))
		right_hand = _rocket_reload(p)
		_bazooka.call("set_state", bazooka.loaded, p, bazooka.reserve)
	var sg := loadout.holding(WeaponCatalog.SHOTGUN)
	var button := loadout.holding(WeaponCatalog.NUKE)
	var toss := -1.0  # fração do malabarismo da escopeta
	if sg and camera != null:
		# Escopeta (ADR-91): no quadril; mirando, a massa de latão sobe para o olho.
		var hand := RiderArmsModel.GUN_HAND + Vector3(-0.05, 0.0, 0.0)
		var hip_basis := Basis.looking_at((_aim_target_local(hand) - hand).normalized(), Vector3.UP)
		_gun_aim_basis = _gun_aim_basis.orthonormalized().slerp(hip_basis, 1.0 - exp(-20.0 * dt))
		var ads_basis := camera.basis.orthonormalized()
		var ads_origin := camera.position + ads_basis * Vector3(0.0, -ShotgunModel.SIGHT_Y - 0.012, -0.42)
		var k := smoothstep(0.0, 1.0, _ads)
		gun_want = Transform3D(_gun_aim_basis.slerp(ads_basis, k), RiderArmsModel.aim_hand(hand, _gun_aim_basis).lerp(ads_origin, k))
		if shotgun.reload_left > 0.0:
			toss = shotgun.reload_progress(rules_of(WeaponCatalog.SHOTGUN))
			right_hand = ShotgunAnim.at(toss, gun_want)
			gun_want = right_hand.gun
		_sg.open = right_hand.get("open", 0.0)
		if toss < 0.0:
			_sg.set_shells(true)
	if button:
		# O botão (ADR-92): a caixinha na frente do peito, virada para quem segura; a direita bate nele.
		gun_want = Transform3D(Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, 0.42), NUKE_HAND)
		if _press >= 0.0:
			var box := _nuke_pivot.transform if _nuke_pivot.visible else gun_want
			var top := box * NukeBoxModel.BUTTON
			var up := box.basis.y
			var lift := 0.11 * (1.0 - smoothstep(0.05, PRESS_AT, _press)) + 0.07 * smoothstep(0.2, 0.4, _press) - 0.012 * smoothstep(PRESS_AT - 0.01, PRESS_AT, _press) * (1.0 - smoothstep(0.18, 0.26, _press))
			right_hand = {"xf": RiderArmsModel.grip_frame(top + up * (lift - 0.012), box.basis.x + Vector3(0, 0, -0.35), up, 0.012),
					"blend": smoothstep(0.0, 0.07, _press) * (1.0 - smoothstep(0.24, 0.5, _press)), "grip": 0.15}
	var xb := loadout.holding(WeaponCatalog.CROSSBOW)
	var can := loadout.holding(WeaponCatalog.FLASH)
	var perch := loadout.holding(WeaponCatalog.DRONE)
	if (xb or can) and camera != null:
		# Besta (ADR-143): no quadril; ao esticar, vem para o peito e a direita puxa a corda; mirando, o aro sobe
		# para o olho. A granada fica na palma: a mão aperta e as linhas acendem.
		var hand := RiderArmsModel.GUN_HAND + Vector3(-0.03, -0.01, 0.0) if xb else FlashAnim.HOLD
		var hip_basis := Basis.looking_at((_aim_target_local(hand) - hand).normalized(), Vector3.UP)
		_gun_aim_basis = _gun_aim_basis.orthonormalized().slerp(hip_basis, 1.0 - exp(-20.0 * dt))
		var ads_basis := camera.basis.orthonormalized()
		var ads_origin := camera.position + ads_basis * Vector3(0.0, -CrossbowModel.SIGHT_Y, -0.36)
		var k := smoothstep(0.0, 1.0, _ads) if xb else 0.0
		gun_want = Transform3D(_gun_aim_basis.slerp(ads_basis, k), RiderArmsModel.aim_hand(hand, _gun_aim_basis).lerp(ads_origin, k))
		if xb:
			var load := crossbow.progress(rules_of(WeaponCatalog.CROSSBOW))
			right_hand = _xb_anim.step(real_dt, crossbow.charge, load, _xb_pivot.transform if _xb_pivot.visible else gun_want)
			_xb.pull = CrossbowAnim.pull(crossbow.charge)
			_xb.armed = load >= CrossbowAnim.PUSHED
			_xb.carried = right_hand.bolt
			var lean: float = right_hand.lean
			var dip := smoothstep(0.08, 0.3, load) * (1.0 - smoothstep(CrossbowAnim.LAID, 0.95, load)) * (1.0 - k)
			var strain := 0.0035 * smoothstep(0.75, 1.0, crossbow.charge)  # no fim da corda os braços tremem
			gun_want.origin += Vector3(0.21, 0.02, 0.12) * lean * (1.0 - k) + Vector3(sin(_sway_time * 47.0), sin(_sway_time * 61.0), 0.0) * strain * (1.0 - 0.7 * k)
			gun_want = gun_want * Transform3D(Basis(Vector3.RIGHT, 0.3 * dip) * Basis(Vector3.BACK, 0.22 * lean * (1.0 - k)), Vector3.ZERO)
		else:
			_flash_model.loaded = flash.ammo > 0 or flash.armed()
			if _toss <= 0.0:
				_flash_model.dark = dark_flash
			_ball_low = 1.0 if _toss > 0.0 else lerpf(_ball_low, 0.0 if _flash_model.here() else 1.0, 1.0 - exp(-9.0 * real_dt))  # a mão desce para buscar a próxima
			var now := FlashAnim.pose(_toss, _ball_low, _flash_model.squeeze(), _flash_model.surge(), _sway_time)
			gun_want = gun_want * (now.xf as Transform3D)
			_ball_grip = now.grip
	if perch:
		# O drone pousado no berço, na frente do peito; ao soltar, a mão empurra para cima.
		_drone_model.loaded = drone.charges > 0
		var lift := sin(PI * _toss) * _toss
		gun_want = Transform3D(Basis(Vector3.UP, 0.15) * Basis(Vector3.RIGHT, 0.12 + 0.3 * lift), NUKE_HAND + Vector3(-0.06, -0.03 + 0.13 * lift, -0.1 - 0.1 * lift))
	if torch:
		# Pós-combustor (ADR-72): as duas mãos no guidão; o fogo sai do escapamento, atrás.
		pass
	var fist := loadout.holding(WeaponCatalog.SHIELD)
	_throwing = move_toward(_throwing, 0.0, dt * 3.0)
	_punch = lerpf(_punch, 1.0 if guard.open or _throwing > 0.4 else 0.0, 1.0 - exp(-22.0 * dt))
	if fist:
		# O punho espera junto do guidão e soca para a frente ao abrir; na aparada, sobe.
		var hold := KNUCKLE_HAND.lerp(KNUCKLE_OUT, _punch) + Vector3(0.0, 0.1, -0.06) * lance_state.parry_swing() + Vector3(0, 0, 0.09) * guard.flash
		gun_want = Transform3D(Basis(Vector3.UP, lerpf(0.35, -0.05, _punch)) * Basis(Vector3.RIGHT, lerpf(-0.1, 0.12, _punch)), hold)
	_knuckle.lit = 0.0 if guard.away else guard.reserve
	_holo.show_state(guard if not _fallen else null, rules_of(WeaponCatalog.SHIELD), sim.speed, real_dt)
	var blade := loadout.holding(WeaponCatalog.SWORD)
	var swung := WeaponCatalog.is_swung(loadout.active)
	if swung:
		var b := sword.blade(melee_rules())
		# Aparando (ADR-73): a arma sobe num tapa e fica atravessada na frente do corpo.
		var guard := lance_state.parry_swing()
		# Do olho do piloto a roda do braço quase toda fica fora da tela: aqui ela anda mais à frente (ADR-110).
		var near: Vector3 = b[0] if melee_rules().sword_sweep else (b[0] as Vector3).lerp(SWING_VIEW, 0.45 * _steady)
		var hand := near.lerp(GUARD_HAND, guard)
		var dir: Vector3 = (b[1] as Vector3).slerp(GUARD_DIR.normalized(), guard)
		gun_want = Transform3D(_axe.call("grip_basis", dir) if loadout.holding(WeaponCatalog.AXE) else SwordModel.basis_for(dir), hand)
	var mode := RiderArmsModel.Mode.LANCE
	if boosting or torch:
		mode = RiderArmsModel.Mode.BARS
	elif gun.drawn or tube or mg or swung or sg or button or fist or xb or can or perch:
		mode = RiderArmsModel.Mode.GUN
	# Peso, coice e troca de arma por cima da pose (ADR-86).
	var key: StringName = &"guidao" if mode == RiderArmsModel.Mode.BARS else loadout.active
	if _held == &"":
		_held = key
	if key != _held and not _swapping:
		motion.swap()
		_swapping = true
	if _swapping and (key == _held or not motion.lowering()):
		_held = key
		_swapping = false
	if not _swapping:
		_held_mode = mode
		_held_want = lance_want if mode == RiderArmsModel.Mode.LANCE else gun_want
	var pivots := _pivots()
	if _swapping:
		mode = _held_mode as RiderArmsModel.Mode
		right_hand = {}
		spare = false
		# A que entra já aponta para o alvo: um tiro agora sai do lugar certo.
		if pivots.has(key):
			(pivots[key] as Node3D).transform = gun_want if key != WeaponCatalog.LANCE else lance_want
	_steady = move_toward(_steady, 1.0 if sword.is_swinging() else 0.0, real_dt * 8.0)
	var pivot := GunModel.GRIP_CENTER if gun.drawn or mg or sg or button or xb or can or perch else Vector3.ZERO
	if mode == RiderArmsModel.Mode.LANCE:
		lance_want = (_held_want if _swapping else lance_want) * motion.pose(Vector3.ZERO, 0.3)
	elif swung:
		gun_want = (_held_want if _swapping else gun_want) * motion.pose(Vector3.ZERO, 0.35 * (1.0 - _steady))
	else:
		gun_want = (_held_want if _swapping else gun_want) * motion.pose(pivot, 1.0 - smoothstep(0.0, ShotgunAnim.TOSS, toss) * (1.0 - smoothstep(ShotgunAnim.BACK, 1.0, toss)))
	_arms.set("mode", mode)
	var air := sim.mode == BikeSim.Mode.AIR
	ride.step(dt, {"speed": sim.speed, "accel": accel, "yaw_rate": -yaw_rate, "lean": sim.lean, "slide": sim.slide, "air": air,
			"fall": -sim.air_vel.dot(sim.world_up()) if air else 0.0, "boost": boosting})
	# O giro sobe com o acelerador e cai a cada marcha.
	var gear := fmod(ratio * 5.0, 1.0) if ratio < 0.98 else 1.0
	_rev = lerpf(_rev, 0.12 + (0.35 + 0.5 * gear) * maxf(_throttle, 0.35 * ratio) + 0.05 * sin(_sway_time * 31.0) * _throttle, 1.0 - exp(-9.0 * dt))
	_cockpit.call("set_dials", roundi(sim.speed * sim.pace * 3.6), _rev)
	var bars: Transform3D = _cockpit.call("move", ride)
	_react(dt)
	var pose := {
		"bars": bars,
		"yaw_rate": yaw_rate, "accel": accel, "ratio": ratio, "throttle": _throttle, "brake": _brake,
		"lean": _visual_lean, "knock": _knock, "look": look, "lance": lance_want, "gun": gun_want,
		"thrust": clampf(lance_state.thrust / maxf(rules_of(WeaponCatalog.LANCE).thrust_reach, 0.01), 0.0, 1.0),
		"parry": lance_state.parry_swing(), "lowered": lance_state.lowered, "ads": _ads,
		"trigger": _recoil,
		"right": right_hand.get("xf", Transform3D.IDENTITY), "right_blend": right_hand.get("blend", 0.0),
		"right_grip": right_hand.get("grip", 0.0),
	}
	# Quem aponta uma arma de tiro gira o tronco junto com a mira (ADR-177); ao guardar, volta aos poucos.
	var pointing := mode == RiderArmsModel.Mode.GUN and (gun.drawn or tube or mg or sg or xb or can)
	_body_turn = lerpf(_body_turn, RiderArmsModel.aim_yaw(_gun_aim_basis) if pointing else 0.0, 1.0 - exp(-22.0 * dt))
	if pointing or absf(_body_turn) > 0.02:
		pose.turn = _body_turn
		pose.dive = smoothstep(0.1, 0.65, _gun_aim_basis.z.y) if pointing else 0.0
	if swung:
		pose.elbow = SwordState.elbow(melee_rules())
	elif _held == WeaponCatalog.FLASH and mode == RiderArmsModel.Mode.GUN:
		# A mão vai com a granada já com o peso e a troca somados: antes ela ficava parada e a bola andava só.
		pose.left = gun_want * FlashAnim.hand_frame()
		pose.left_grip = _ball_grip
		pose.elbow = FlashAnim.ELBOW
	if right_hand.has("left"):
		pose.left = right_hand.left
		pose.left_grip = right_hand.left_grip
	_arms.call("animate", dt, pose)
	# A arma fica onde a mão a levou; a lâmina segue a pose e a mão vai atrás.
	for id: StringName in pivots:
		var node: Node3D = pivots[id]
		node.visible = id == _held and mode != RiderArmsModel.Mode.BARS and not _fallen
		if node.visible:
			if id == WeaponCatalog.LANCE:
				node.transform = _arms.get("lance_xf")
			elif WeaponCatalog.is_swung(id):
				node.transform = gun_want
			else:
				node.transform = _arms.get("gun_xf")
	_sword_pivot.visible = WeaponCatalog.is_swung(_held) and mode != RiderArmsModel.Mode.BARS and not _fallen
	_torch_pivot.visible = false  # o lança-chamas de mão saiu (ADR-72): o fogo é do escapamento
	_update_rocket_props(_bazooka_pivot.visible, right_hand)
	if _spare_mag == null:
		_spare_mag = _gun.call("spare_mag")
		_inside.add_child(_spare_mag)
	_spare_mag.visible = spare and _gun_pivot.visible
	if _spare_mag.visible:
		_spare_mag.transform = right_hand.mag
	var shells: Variant = right_hand.get("shells")
	_sg_shells.visible = shells is Transform3D and _sg_pivot.visible
	if _sg_shells.visible:
		_sg_shells.transform = shells
	_update_burner(dt)
	_sword.visible = _held == WeaponCatalog.SWORD
	_bat.visible = _held == WeaponCatalog.BAT
	_axe.visible = _held == WeaponCatalog.AXE
	var held: Node3D = {WeaponCatalog.BAT: _bat, WeaponCatalog.AXE: _axe}.get(loadout.active, _sword)
	# O golpe leva o corpo e a cabeça junto (ADR-86).
	var swinging := swung and sword.phase == SwordState.Phase.ACTIVE
	if swinging and not _was_swinging:
		if melee_rules().sword_sweep:
			# A varrida arrasta o tronco inteiro da esquerda para a direita (ADR-94).
			_arms.call("impulse", Vector3(-4.0, -9.0, 5.0))
			motion.view_kick(Vector3(-0.5, -1.9, -1.5) * (0.8 + 0.4 * sword.swing_charge))
			_fov_punch = maxf(_fov_punch, 5.0 + 5.0 * sword.swing_charge)
			if is_inside_tree():
				Sfx.play_at(self, &"whoosh", global_position + Vector3(0, 1.3, -1.0), -1.0, 0.6)
		else:
			_arms.call("impulse", Vector3(-3.0, -3.5, -1.5))
			motion.view_kick(Vector3(-0.45, 0.3, 0.55))
	_was_swinging = swinging
	held.set("charge", sword.charge if not sword.is_swinging() else sword.swing_charge)
	held.set("swinging", swung and sword.phase in [SwordState.Phase.WINDUP, SwordState.Phase.ACTIVE, SwordState.Phase.SPIN])
	held.set("scraping", blade and sword.scraping and _sword_pivot.visible)
	_torch.set("firing", flame_on and torch and not _fallen)
	_torch.set("fuel", fire_fuel)
	var glow := Color(0, 0, 0, 0)
	if helmet_line:
		glow = Color(1.0, 0.82, 0.3, 0.55)
	elif lance_state.lowered > 0.3 and not lance_state.broken:
		glow = Color(1.0, 0.15, 0.1, 0.4 * lance_state.lowered)
	_lance.call("set_glow", glow)
	_aura.call("set_active", lance_state.shielding)
	_boost_aura.call("set_active", boosting and not _fallen)
