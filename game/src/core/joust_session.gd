extends "res://src/core/ride_session.gd"
## Justa no anel (M2): a pilotagem do M1 + rivais controlados por bots, todos contra todos,
## o árbitro que resolve cada golpe pela física da lança (ADR-27) e a camada de tela sem texto.
## Último de pé vence (ADR-16). Câmera lenta do jogador com energia (ADR-29).

const RivalBike := preload("res://src/vehicle/rival_bike.gd")
const TruckBoss := preload("res://src/vehicle/truck_boss.gd")
const RobotBoss := preload("res://src/vehicle/robot_boss.gd")
const RivalModel := preload("res://src/characters/rival_model.gd")
const JoustReferee := preload("res://src/joust/joust_referee.gd")
const JoustHud := preload("res://src/ui/joust_hud.gd")
const ControlHints := preload("res://src/ui/control_hints.gd")
const CombatFeedback := preload("res://src/ui/combat_feedback.gd")
const FallWarning := preload("res://src/ui/fall_warning.gd")
const LanceRack := preload("res://src/tracks/lance_rack.gd")
const BulletFx := preload("res://src/weapons/bullet_fx.gd")
const BoostOrb := preload("res://src/pickups/boost_orb.gd")
const BoostOverlay := preload("res://src/ui/boost_overlay.gd")
const RushOverlay := preload("res://src/ui/rush_overlay.gd")
const FireFx := preload("res://src/weapons/fire_fx.gd")
const DashFx := preload("res://src/fx/dash_fx.gd")
const IncomingFire := preload("res://src/ui/incoming_fire.gd")
const WeaponBar := preload("res://src/ui/weapon_bar.gd")
const RocketFx := preload("res://src/weapons/rocket_fx.gd")
const AmmoCrates := preload("res://src/pickups/ammo_crates.gd")
const LED_RANGE := 70.0  ## m: rival fora da visão mais perto que isso acende o LED do painel
const PLAYER_TEAM := Color(0.6, 0.1, 0.12)

## O jogador tem a pistola (ADR-46). Na arena, sim; na campanha, depois do primeiro chefe.
## Arsenal do jogador (ADR-54): armas nos coldres. Arena livre: todas.
var player_weapons: Array[StringName] = [WeaponCatalog.LANCE, WeaponCatalog.SWORD, WeaponCatalog.BAT, WeaponCatalog.AXE, WeaponCatalog.SHIELD, WeaponCatalog.GUN, WeaponCatalog.SHOTGUN, WeaponCatalog.FIRE, WeaponCatalog.MACHINE_GUN, WeaponCatalog.BAZOOKA, WeaponCatalog.NUKE, WeaponCatalog.FLASH, WeaponCatalog.CROSSBOW, WeaponCatalog.DRONE]  ## arena: arsenal completo (ADR-61, ADR-72)
var bullet_fx: Node3D
## Rastro de fogo (ADR-51): o jogador tem? E qual rival da arena rápida também usa (−1 = nenhum).
var arena_fire_rival := 1
var fire_fx: Node3D
var ammo_crates: Node3D
var local_pickups := true  ## caixas de munição sorteadas aqui (no PvP vêm do servidor)
## Esferas de boost (ADR-48): na campanha, a partir da segunda luta.
var orb_enabled := false
var orb: Node3D
var _orb_timer := 0.0
var _orb_s := 0.0
var _orb_x := 0.0
var _orb_rng := RandomNumberGenerator.new()
var _hints: Node

## Rivais no anel (ADR-16: até 4 oponentes). Cada um: fração do anel, x, sentido.
const DollTarget := preload("res://src/vehicle/doll_target.gd")
const SPAWNS := [[0.5, 4.0, -1], [0.25, -3.0, -1], [0.75, 2.0, 1], [0.62, -6.0, 1]]

@export var rival_count := 3
## Cores de cada rival (campanha: chefes com cores próprias). Vazio = paletas padrão.
var rival_palettes: Array[Dictionary] = []
var rival_styles: Array[StringName] = []  ## visual de chefe por rival (ADR-69)

var rules := JoustRules.new()
var feedback: CombatFeedback
var rivals: Array[Node3D] = []
var referee: Node
var racks: Array[Node3D] = []


func _ready() -> void:
	super()
	if DisplayServer.get_name() != "headless":
		var warmup := FxWarmup.new()
		warmup.session = self
		add_child(warmup)
	bike.set("rules", rules)
	bike.set("combat", true)
	referee = _make_referee()
	referee.rules = rules
	referee.set("start_health", CampaignRun.BASE_HEALTH)
	referee.call("add_fighter", bike, PLAYER_TEAM)
	_spawn_rivals()
	AimHelp.apply(referee.get("fighters")[0])  # igual no PC e no celular (ADR-98, ADR-160)
	add_child(referee)
	bullet_fx = BulletFx.new()
	bullet_fx.referee = referee
	add_child(bullet_fx)
	for rival in rivals:
		if (rival.get("brain") as RivalBrain).gun != null or rival.has_method("fire_burst"):
			bullet_fx.shooters.append(rival)
	bike.call("set_weapons", player_weapons)
	bike.call("refill_ammo")
	referee.get("fighters")[0].set("fire_owned", player_weapons.has(WeaponCatalog.FIRE))
	if arena_fire_rival >= 0 and arena_fire_rival < rivals.size():
		arm_fire(arena_fire_rival + 1, 0.45)
	fire_fx = FireFx.new()
	fire_fx.set("referee", referee)
	fire_fx.set("ui", ui)
	add_child(fire_fx)
	var dash_fx := DashFx.new()
	dash_fx.referee = referee
	add_child(dash_fx)
	referee.connect("launched", _on_launched)
	referee.connect("landed", _on_landed)
	referee.connect("fell", _on_fell)
	referee.connect("respawned", _on_respawned)
	bike.connect("fired", func(origin: Vector3, dir: Vector3, damage: float) -> void: referee.call("fire", 0, origin, dir, damage))
	bike.connect("mg_fired", func(origin: Vector3, dir: Vector3, damage: float) -> void: referee.call("fire", 0, origin, dir, damage, WeaponCatalog.MACHINE_GUN))
	bike.connect("wave_fired", _on_wave_fired)
	bike.connect("volley_fired", func(origin: Vector3, dir: Vector3, air: bool) -> void:
		if air:
			dir = air_shot_direction(origin)
		if dir != Vector3.ZERO:
			referee.call("fire_volley", 0, origin, dir))
	bike.connect("nuke_pressed", func(point: Vector3) -> void: referee.call("call_nuke", 0, point))
	var nuke_fx := NukeFx.new()
	nuke_fx.referee = referee
	nuke_fx.bike = bike
	add_child(nuke_fx)
	bike.connect("shield_thrown", func(origin: Vector3, dir: Vector3, force: float) -> void: referee.call("throw_shield", 0, origin, dir, force))
	# Granada de luz, besta e drone (ADR-142).
	bike.connect("flash_thrown", func(origin: Vector3, dir: Vector3) -> void: _gadgets().throw_flash(0, origin, dir))
	bike.connect("bolt_fired", func(origin: Vector3, dir: Vector3, damage: float) -> void: referee.call("fire", 0, origin, dir, damage, WeaponCatalog.CROSSBOW))
	bike.connect("drone_sent", func(origin: Vector3, dir: Vector3) -> void:
		if not _gadgets().mirror:  # online ele nasce no servidor
			_gadgets().launch(0, origin, dir))
	var gadget_fx := GadgetFx.new()
	gadget_fx.referee = referee
	add_child(gadget_fx)
	var disc_fx := DiscFx.new()
	disc_fx.referee = referee
	add_child(disc_fx)
	bike.connect("swapped", func() -> void: referee.call("weapon_swapped"))
	# Bazuca (ADR-55): foguetes, explosões e as caixas de foguete na pista.
	bike.connect("rocket_fired", func(origin: Vector3, dir: Vector3) -> void: referee.call("fire_rocket", 0, origin, dir))
	var rocket_fx := RocketFx.new()
	rocket_fx.referee = referee
	rocket_fx.player = bike
	add_child(rocket_fx)
	if local_pickups:
		ammo_crates = AmmoCrates.new()
		ammo_crates.track = track
		ammo_crates.bike = bike
		ammo_crates.rules = rules
		ammo_crates.referee = referee
		add_child(ammo_crates)
	referee.connect("shot_hit", _on_shot_hit)
	referee.connect("shot_parried", _on_shot_parried)
	referee.connect("struck", _on_struck)
	referee.connect("collided", _on_collided)
	referee.connect("rearmed", _on_rearmed)
	referee.connect("boost_changed", _on_boost_changed)
	referee.connect("rammed", _on_rammed)
	referee.connect("bashed", _on_bashed)
	referee.connect("shielded", _on_shielded)
	referee.connect("disc_thrown", func(_i: int, p: Vector3) -> void:
		Sfx.play_at(self, &"whoosh", p, 0.0, 0.8)
		Sfx.play_at(self, &"slash", p, -8.0, 1.5))
	referee.connect("disc_bounced", func(_i: int, p: Vector3) -> void:
		Sfx.play_at(self, &"ricochet", p, 0.0, 0.75)
		ImpactFx.streaks(self, p, WeaponCatalog.color_of(WeaponCatalog.SHIELD), 22, 11.0, 0.3)
		ImpactFx.light_flash(self, p, WeaponCatalog.color_of(WeaponCatalog.SHIELD), 3.0, 6.0, 0.12))
	referee.connect("disc_caught", func(i: int, p: Vector3) -> void:
		Sfx.play_at(self, &"clang", p, -8.0, 1.3)
		if i == 0:
			bike.call("feel_strike", 0.03))
	referee.connect("disc_hit", _on_disc_hit)
	referee.connect("shield_perfect", func(i: int, o: int, p: Vector3) -> void: _on_slash_parried(o, i, true, p))
	referee.connect("slashed", _on_slashed)
	referee.connect("slash_parried", _on_slash_parried)
	referee.connect("bullet_cut", _on_bullet_cut)
	referee.connect("skill_used", _on_skill_used)
	referee.connect("ghost_changed", _on_ghost_changed)
	referee.connect("skill_denied", _on_skill_denied)
	referee.get("fighters")[0].set("skill", SkillCatalog.chosen)  # a corrida e o online trocam pela deles
	_orb_rng.randomize()
	_orb_timer = rules.orb_first_delay
	_build_racks()
	controller.get("touch_controls").set("slow_available", bool(referee.get("skills_allowed")))
	# Visão do boost por baixo de toda a HUD (ADR-49).
	var boost_view := BoostOverlay.new()
	boost_view.referee = referee
	ui.add_child(boost_view)
	ui.move_child(boost_view, 0)
	var rush_view := RushOverlay.new()
	rush_view.referee = referee
	rush_view.bike = bike
	ui.add_child(rush_view)
	ui.move_child(rush_view, 0)
	var joust_hud := JoustHud.new()
	joust_hud.referee = referee
	joust_hud.camera_owner = bike
	ui.add_child(joust_hud)
	# Legenda dos comandos no PC e no gamepad (ADR-32); no celular os botões já estão na tela.
	# Números, barras de vida, seta de dano e sangue na tela (ADR-39).
	feedback = CombatFeedback.new()
	feedback.referee = referee
	feedback.camera_owner = bike
	ui.add_child(feedback)
	# Aviso de tiro chegando: mira grande que se fecha e seta de onde vem (ADR-53).
	var fall_warning := FallWarning.new()
	fall_warning.referee = referee
	ui.add_child(fall_warning)
	var drones := DroneAlert.new()
	drones.referee = referee
	drones.camera_owner = bike
	ui.add_child(drones)
	var incoming := IncomingFire.new()
	incoming.camera_owner = bike
	incoming.shooters = bullet_fx.shooters
	ui.add_child(incoming)
	var glare := BlindOverlay.new()
	glare.referee = referee
	ui.add_child(glare)
	hints = ControlHints.new()
	hints.referee = referee
	hints.gun_available = player_weapons.size() > 1
	hints.fire_available = player_weapons.has(WeaponCatalog.FIRE)
	hints.bazooka_available = player_weapons.any(func(w: StringName) -> bool: return WeaponCatalog.slot_of(w) == WeaponCatalog.HEAVY)
	hints.sword_available = player_weapons.has(WeaponCatalog.SWORD)
	ui.add_child(hints)
	# Arsenal na tela: lança e coldres, a arma na mão acesa (ADR-54).
	var weapon_bar := WeaponBar.new()
	weapon_bar.bike = bike
	weapon_bar.referee = referee
	ui.add_child(weapon_bar)
	_hints = hints
	# A HUD de pilotagem fica só com os botões: nada de texto na justa.
	hud.set("compact", true)


## Quem julga a luta: o árbitro daqui ou, no PvP, o espelho do servidor (ADR-76).
func _make_referee() -> Node:
	return JoustReferee.new()


func _spawn_rivals() -> void:
	var count := clampi(rival_count, 1, SPAWNS.size())
	for i in count:
		var spawn: Array = SPAWNS[i]
		var palette: Dictionary = rival_palettes[i] if i < rival_palettes.size() else RivalModel.PALETTES[i % RivalModel.PALETTES.size()]
		var style: StringName = rival_styles[i] if i < rival_styles.size() else &""
		spawn_rival(track.length() * float(spawn[0]), float(spawn[1]), int(spawn[2]), palette, 7 + i * 13, -1, style)


## A moto que o jogador escolheu (ADR-189), nas cores dele.
func wear_bike(id: StringName) -> void:
	if id != BikeCatalog.LEAO:
		bike.set("outside_palette", BikeCatalog.dress(RiderOutside.PALETTE, id))


## Cria um rival no anel e o registra no árbitro; devolve o índice de lutador. Usado também no
## meio da luta (lacaios do chefe, ADR-45). Com `slot` >= 1, entra no lugar daquele lutador.
## `style`: visual de chefe (ADR-69); &"blindado" troca a moto pelo caminhão (ADR-68) e
## &"antipoda", pelo robô (ADR-115); &"avesso" é o reflexo (ADR-168).
func spawn_rival(start_s: float, start_x: float, direction: int, palette: Dictionary, seed_value: int, slot: int = -1,
		style: StringName = &"") -> int:
	var rival: Node3D
	match style:
		&"blindado":
			rival = TruckBoss.new()
		&"antipoda":
			rival = RobotBoss.new()
		&"avesso":
			rival = AvessoBoss.new()
		&"boneco":
			rival = DollTarget.new()
		_:
			rival = RivalBike.new()
	rival.set("model_style", style)
	add_child(rival)
	rival.setup(track, BIKE_STATS, bike.get("sim"), rules, start_s, start_x, direction, palette, seed_value)
	(rival.get("brain") as RivalBrain).target_lance = bike.get("lance_state")
	var index := slot
	if slot < 0:
		index = referee.call("add_fighter", rival, palette.blue)
		rivals.append(rival)
	else:
		referee.call("replace_fighter", slot, rival, palette.blue)
		rivals[slot - 1] = rival
	rival.set("target_chooser", func() -> Array:
		var f: Object = referee.call("choose_target", index)
		return [f.get("sim"), f.get("lance")] if f != null else [])
	rival.connect("fired", func(origin: Vector3, dir: Vector3) -> void:
		if rival.get("gun_kind") == WeaponCatalog.SHOTGUN:
			referee.call("fire_volley", index, origin, dir, 0.7)
		else:
			referee.call("fire", index, origin, dir))
	rival.connect("quaked", func(s: float, x: float, reach: float) -> void: referee.call("quake", index, s, x, reach))
	if rival.has_method("fire_burst") and bullet_fx != null:
		bullet_fx.shooters.append(rival)  # laser e aviso da metralhadora (ADR-68)
	if referee.is_inside_tree():
		# O árbitro roda depois das motos: um rival novo vai para antes dele na árvore.
		move_child(rival, referee.get_index())
	return index


func _build_racks() -> void:
	var x: float = track.half_width - 0.3
	for s: float in referee.call("rack_positions", track):
		var rack: Node3D = LanceRack.new()
		add_child(rack)
		var forward := track.tangent(s)
		var up := track.surface_normal(s, x)
		var basis := Basis.looking_at(forward, up)
		rack.global_transform = Transform3D(basis, track.to_world(s, x))
		racks.append(rack)


## ONDA CORTANTE (ADR-73): 7 riscos de luz em leque a partir da espada.
func _on_wave_fired(origin: Vector3, dir: Vector3) -> void:
	var up := (bike.get("sim") as BikeSim).surface_up()
	for k in 7:
		referee.call("fire", 0, origin, dir.rotated(up, deg_to_rad((k - 3) * 3.0)), 1.2, WeaponCatalog.SWORD, true)
	Sfx.play_at(self, &"zap", origin, -4.0, 0.7)


## COLAPSO do Machado do Vazio (ADR-89): implosão roxa no ponto do golpe.
func _collapse_fx(point: Vector3) -> void:
	var violet := WeaponCatalog.color_of(WeaponCatalog.AXE)
	Sfx.play_at(self, &"void_on", point, 2.0, 0.7)
	Sfx.play_at(self, &"boom", point, -6.0, 1.3)
	ImpactFx.streaks(self, point, violet, 70, 18.0, 0.5)
	ImpactFx.light_flash(self, point, violet, 12.0, 14.0, 0.35)
	ImpactFx.ring(self, point, Vector3.UP, violet, JoustReferee.COLLAPSE_RADIUS * 0.6)


## Skills (ADR-97): som e efeito no mundo; a tela é da JoustHud e da BoostOverlay.
func _on_skill_used(index: int, id: StringName, _until: float) -> void:
	var f: Object = referee.get("fighters")[index]
	var sim: BikeSim = f.get("sim")
	var at := sim.world_position() + sim.surface_up() * 0.8
	var color := SkillCatalog.color_of(id)
	match id:
		SkillCatalog.FANTASMA:
			Sfx.play_at(self, &"warp", at, 0.0, 0.8)
			Sfx.play_at(self, &"void_on", at, -4.0, 1.5)
			ImpactFx.streaks(self, at, color, 50, 14.0, 0.5)
			ImpactFx.light_flash(self, at, color, 8.0, 14.0, 0.3)
		SkillCatalog.PULSO:
			var radius := SkillCatalog.pulse_radius(f.get("perks"))
			Sfx.play_at(self, &"boom", at, -2.0, 1.7)
			Sfx.play_at(self, &"zap", at, 0.0, 0.6)
			ImpactFx.ring(self, sim.world_position() + sim.surface_up() * 0.35, sim.surface_up(), color, radius, 0.7)
			ImpactFx.ring(self, at, sim.surface_up(), Color.WHITE, radius * 0.6, 0.45)
			ImpactFx.streaks(self, at, color, 80, 34.0, 0.5)
			ImpactFx.light_flash(self, at, color, 14.0, radius, 0.4)


func _on_ghost_changed(index: int, on: bool) -> void:
	if not on and index == 0:
		Sfx.play(self, &"slow_out", -6.0, 1.3)


func _on_skill_denied(_wait: float) -> void:
	Sfx.play(self, &"crack", -20.0, 1.6)


var hints: ControlHints
var _was_slow := false
var slow_speeds_lance := true  ## na câmera lenta a sua lança anda no tempo de verdade


func _process(_delta: float) -> void:
	if referee == null:
		return
	if controller.call("take_slow_request"):
		referee.call("use_skill")
	if controller.call("take_lock_request"):
		toggle_lock()
	# Som da câmera lenta e música abafada só quando o jogador a liga (ADR-37).
	var slow: bool = referee.get("slow_active")
	if slow != _was_slow:
		Sfx.play(self, &"slow_in" if slow else &"slow_out", -6.0)
		_was_slow = slow
	var music := get_node_or_null(^"/root/Music")
	if music != null:
		music.set("slow_wanted", slow)
	var touch: Control = controller.get("touch_controls")
	var me: Object = referee.get("fighters")[0]
	touch.set("energy", referee.get("energy"))
	touch.set("dash_ready", (bike.get("sim") as BikeSim).dash_ready())
	touch.set("locked", locked > 0)
	touch.set("skill", me.get("skill"))
	touch.set("slow_min", me.get("skill_cost"))
	touch.set("slow_active", slow or bool(referee.call("skill_active", 0)))
	touch.set("weapon_count", (bike.get("loadout") as Loadout).order().size())
	bike.call("set_energy", referee.get("energy"))


func _physics_process(_delta: float) -> void:
	if referee == null:
		return
	var next: Object = referee.call("next_opponent")
	var p: BikeSim = bike.get("sim")
	var aim: Variant = null
	var strength := 0.0
	if next != null:
		var other: BikeSim = next.get("sim")
		var d: float = JoustReferee.approach(p, other)
		if rules.in_warning(d, p.speed + other.speed):
			aim = JoustReferee.lateral_left_of(p, other)
			bike.set("aim_target_lean", other.lean + other.wobble_angle())
			# Ímã na ponta (ADR-31): fraco na aproximação, forte na reta final e mais ainda na câmera lenta.
			strength = rules.magnet_decision if rules.in_decision(d, p.speed + other.speed) else rules.magnet_warning
			if bool(referee.get("slow_active")):
				strength = rules.magnet_focus
	# Mira automática da pistola sem o mouse preso: peito do rival de frente (ADR-46).
	bike.set("gun_target", referee.call("chest_of", fighters_index_of(next)) if next != null else null)
	# Sem o mouse, o círculo da NUKE (ADR-92) vai para onde o rival estará quando a bomba chegar.
	var drop: Variant = null
	if next != null and (bike.get("loadout") as Loadout).holding(WeaponCatalog.NUKE):
		var ahead: BikeSim = next.get("sim")
		drop = ahead.world_position() + ahead.forward_vector() * ahead.speed * (bike.call("rules_of", WeaponCatalog.NUKE) as JoustRules).nuke_delay
	bike.set("nuke_target", drop)
	bike.set("aim_lateral", aim)
	_step_lock(_delta)
	referee.get("fighters")[0].set("aim_locked", locked > 0)
	_mark_soft_target()
	bike.set("aim_strength", strength)
	bike.set("lance_time_boost", 1.0 / maxf(Engine.time_scale, 0.05) if referee.get("slow_active") and slow_speeds_lance else 1.0)
	bike.set("helmet_line", referee.get("player_helmet_line"))
	var broken: bool = (bike.get("lance_state") as LanceState).broken
	for rack in racks:
		rack.set("highlight", broken)
	_update_leds()
	_update_orb(_delta)
	_update_rival_fire()


# --- Mira travada (ADR-182) ----------------------------------------------------------------------

const LOCK_RANGE := 150.0  ## m
const LOCK_CONE := 42.0  ## graus do centro da tela em que ela procura alguém
const LOCK_LOST := 1.5  ## s sem ver o alvo até soltar
var locked := -1  ## índice de quem está na mira travada
var _lock_lost := 0.0


func toggle_lock() -> void:
	if locked > 0:
		_lock_on(-1)
		return
	var found := _lock_find(deg_to_rad(LOCK_CONE))
	if found > 0:
		_lock_on(found)
	else:
		Sfx.play(self, &"crack", -20.0, 1.6)


func _lock_on(i: int) -> void:
	if i != locked:
		Sfx.play(self, &"locked" if i > 0 else &"slow_out", -10.0, 1.3)
	locked = i
	_lock_lost = 0.0
	bike.set("_lock_seen", Vector2.INF)  # alvo novo: a mira vai até ele
	bike.set("lock_at", referee.call("chest_of", i) if i > 0 else null)


func _step_lock(delta: float) -> void:
	if locked < 0:
		return
	var fighters: Array = referee.get("fighters")
	if bool(referee.get("over")) or bool(fighters[0].get("down")):
		_lock_on(-1)
		return
	if locked >= fighters.size() or bool(fighters[locked].get("down")):
		_lock_on(_lock_find(PI))  # caiu: passa para o mais perto da mira
		return
	_lock_lost = 0.0 if _can_lock(locked, LOCK_RANGE * 1.15) else _lock_lost + delta
	if _lock_lost > LOCK_LOST:
		_lock_on(-1)
		return
	var side := int(bike.get("lock_flick"))
	bike.set("lock_flick", 0)
	if side != 0:
		var other := _lock_find(PI, side)
		if other > 0:
			_lock_on(other)
	bike.set("lock_at", referee.call("chest_of", locked))


func _can_lock(i: int, reach: float) -> bool:
	var f: Object = referee.get("fighters")[i]
	if f.get("down") or referee.call("allied", 0, i) or f.call("ghosted", referee.get("clock")):
		return false
	var from: Vector3 = referee.call("chest_of", 0)
	var to: Vector3 = referee.call("chest_of", i)
	return from.distance_to(to) < reach and not track.blocks(from, to)


## O rival mais perto do centro da tela, até `cone` rad. Com `side` (−1 ou 1), só os daquele lado de quem está travado.
func _lock_find(cone: float, side: int = 0) -> int:
	var camera: Camera3D = bike.get("camera")
	if camera == null or not camera.is_inside_tree():
		return -1
	var best := -1
	var best_angle := cone
	for i in range(1, (referee.get("fighters") as Array).size()):
		if i == locked or not _can_lock(i, LOCK_RANGE):
			continue
		var to := camera.global_basis.inverse() * ((referee.call("chest_of", i) as Vector3) - camera.global_position)
		var angle := Vector3.FORWARD.angle_to(to)
		if side != 0:
			if atan2(to.x, -to.z) * side <= 0.0:
				continue
			angle = absf(atan2(to.x, -to.z))
		if angle < best_angle:
			best_angle = angle
			best = i
	return best


## Quem está mais perto do centro da tela: é nele que a mira acompanha (ADR-98).
func _mark_soft_target() -> void:
	var camera: Camera3D = bike.get("camera")
	if camera == null or not camera.is_inside_tree() or not bool(bike.get("free_aim")) or locked > 0:
		bike.call("follow_target", -1, Vector3.ZERO)
		return
	var fighters: Array = referee.get("fighters")
	var ahead := -camera.global_basis.z
	var best := -1
	var best_angle := deg_to_rad(AimHelp.STICK_ANGLE)
	for i in range(1, fighters.size()):
		if fighters[i].get("down") or referee.call("allied", 0, i) or (fighters[i].get("sim") as BikeSim).untouchable():
			continue
		var to: Vector3 = referee.call("chest_of", i) - camera.global_position
		if to.length() < AimHelp.STICK_RANGE and ahead.angle_to(to) < best_angle:
			best_angle = ahead.angle_to(to)
			best = i
	bike.call("follow_target", best, referee.call("chest_of", best) if best > 0 else Vector3.ZERO)


## Esfera de boost (ADR-48): aparece longe do jogador, em ponto sorteado do anel; passar por
## ela liga o boost. Depois de pega, outra só volta em `orb_respawn` s.
func _update_orb(delta: float) -> void:
	if not orb_enabled or bool(referee.get("over")):
		return
	var p: BikeSim = bike.get("sim")
	if orb == null:
		_orb_timer -= delta
		if _orb_timer > 0.0:
			return
		var length := track.length()
		var s_at := wrapf(p.s + length * _orb_rng.randf_range(0.25, 0.75), 0.0, length)
		var x_at := track.item_x(s_at, _orb_rng, 0.55)
		orb = BoostOrb.new()
		add_child(orb)
		_orb_s = s_at
		_orb_x = x_at
		orb.global_position = track.to_world(s_at, x_at) + track.surface_normal(s_at, x_at) * 1.3
		NukeFx.stand(orb, track, s_at)
		return
	# Qualquer um pega (ADR-49): o jogador e os rivais.
	var fighters: Array = referee.get("fighters")
	for i in fighters.size():
		var f: Object = fighters[i]
		if bool(f.get("down")):
			continue
		var fs: BikeSim = f.get("sim")
		var reach := rules.orb_pickup_radius * (2.0 if f.call("has_perk", &"ima") else 1.0)
		if (fs.pose() * Vector3(0, 1.0, 0)).distance_to(orb.global_position) < reach:
			Sfx.play_at(self, &"pickup", orb.global_position, -4.0)
			ImpactFx.light_flash(self, orb.global_position, Color(1.0, 0.75, 0.3), 6.0, 10.0, 0.25)
			orb.queue_free()
			orb = null
			_orb_timer = rules.orb_respawn
			referee.call("grant_boost", i)
			_set_orb_seek(null, 0.0)
			return
	_set_orb_seek(_orb_s, _orb_x)


## Dá o rastro de fogo a um lutador rival (ADR-51); `chance`: quanto o cérebro usa.
func arm_sword(index: int, chance: float) -> void:
	var node: Node3D = referee.get("fighters")[index].get("node")
	node.call("arm_sword", chance)
	referee.get("fighters")[index].set("sword", node.get("sword"))


func arm_fire(index: int, chance: float) -> void:
	var f: Object = referee.get("fighters")[index]
	f.set("fire_owned", true)
	var brain: RivalBrain = f.get("node").get("brain")
	brain.fire_owned = true
	brain.fire_chance = chance


## O cérebro de cada rival sabe do tanque e das chamas no caminho (ADR-51).
func _update_rival_fire() -> void:
	var fighters: Array = referee.get("fighters")
	var trails: FireTrails = referee.call("fires")
	for i in range(1, fighters.size()):
		var f: Object = fighters[i]
		var brain: RivalBrain = f.get("node").get("brain")
		brain.fire_fuel = f.get("fuel")
		brain.fire_block_x = NAN if trails.flames.is_empty() else trails.blocking_x(f.get("sim"), i, 40.0, 2.4)


## Salto da fenda (ADR-52, ADR-62): som e efeito; no jogador, tranco na câmera.
func _on_launched(_index: int, point: Vector3) -> void:
	Sfx.play_at(self, &"whoosh", point, -4.0, 0.7)


## DISPARO NO AR (ADR-91): para o peito do rival mais perto; ZERO se não há ninguém no alcance.
func air_shot_direction(from: Vector3) -> Vector3:
	var own: JoustRules = bike.call("rules_of", WeaponCatalog.SHOTGUN)
	var i: int = referee.call("_nearest_rival", 0, from, own.sg_range)
	return ((referee.call("chest_of", i) as Vector3) - from).normalized() if i >= 0 else Vector3.ZERO


func _on_landed(index: int, kind: StringName, point: Vector3) -> void:
	match kind:
		&"land":
			Sfx.play_at(self, &"thud", point, -6.0)
			if index == 0:
				bike.call("feel_strike", 0.25)
		&"hard_land":
			Sfx.play_at(self, &"crunch", point, -3.0)
			ImpactFx.burst(self, point, Color(1.0, 0.85, 0.5), 18, 5.0)
			if index == 0:
				bike.call("feel_strike", 0.6)
		_:
			Sfx.play_at(self, &"crash", point, -2.0)
			ImpactFx.burst(self, point, Color(1.0, 0.8, 0.4), 26, 7.0)
			if index == 0:
				bike.call("feel_strike", 1.0)


## Queda do mapa (ADR-62): a moto se desfaz no abismo; o aviso na tela fica com o FallWarning.
func _on_fell(index: int, point: Vector3) -> void:
	Sfx.play_at(self, &"fall", point, 0.0)
	WarpFx.fall(self, point)
	if index == 0:
		Sfx.play(self, &"fall", -4.0)
		bike.call("feel_strike", 1.0)


## Volta à pista: coluna de luz, anel e faíscas onde a moto reaparece.
func _on_respawned(index: int, point: Vector3) -> void:
	Sfx.play_at(self, &"warp", point, 0.0)
	WarpFx.arrive(self, point)
	if index == 0:
		Sfx.play(self, &"warp", -6.0)


## Rivais com a esfera logo à frente (até 70 m, no sentido deles) desviam para pegar.
func _set_orb_seek(s_at: Variant, x_at: float) -> void:
	for rival in rivals:
		var brain: RivalBrain = rival.get("brain")
		brain.seek_x = null
		if s_at == null or bool(rival.get("eliminated")):
			continue
		var rs: BikeSim = rival.get("sim")
		var ahead := wrapf(float(s_at) - rs.s, -track.length() * 0.5, track.length() * 0.5) * rs.direction
		if ahead > 5.0 and ahead < 70.0:
			brain.seek_x = x_at


func _on_boost_changed(index: int, on: bool) -> void:
	if index != 0:
		if on:
			var node: Node3D = (referee.get("fighters") as Array)[index].get("node")
			Sfx.play_at(self, &"boost", node.global_position, -2.0)
		return
	if on:
		Sfx.play(self, &"boost", -6.0)
	else:
		Sfx.play(self, &"slow_out", -14.0, 1.3)


func _on_rammed(_a: int, _b: int, point: Vector3) -> void:
	ImpactFx.light_flash(self, point, Color(1.0, 0.7, 0.25), 5.0, 9.0, 0.15)
	Sfx.play_at(self, &"crit", point, -2.0, 0.8)


## Batida de escudo (ADR-136): do tranco surdo ao estouro, conforme a força.
func _on_bashed(a: int, b: int, power: float, point: Vector3) -> void:
	var k := clampf(power, 0.0, 1.0)
	var glow := WeaponCatalog.color_of(WeaponCatalog.SHIELD).lerp(ImpactFx.CRIT_GOLD, k * 0.6)
	Sfx.play_at(self, &"crunch", point, lerpf(-9.0, 1.0, k), lerpf(1.2, 0.75, k))
	Sfx.play_at(self, &"zap", point, lerpf(-12.0, -3.0, k), 0.7)
	ImpactFx.streaks(self, point, glow, int(lerpf(14.0, 90.0, k)), lerpf(7.0, 20.0, k), 0.45)
	ImpactFx.light_flash(self, point, glow, lerpf(2.0, 9.0, k), lerpf(4.0, 11.0, k), 0.2)
	ImpactFx.star(self, point, glow, lerpf(0.3, 1.3, k))
	if k > 0.35:
		_shock(point, glow, lerpf(1.2, 3.0, k))
		var victim: Node3D = referee.get("fighters")[b].get("node")
		ImpactFx.blood(self, point, (victim.global_position - point).normalized(), k * 0.8, victim.global_position.y)
	if a == 0:
		bike.call("feel_strike", lerpf(0.03, 0.17, k))


func _on_disc_hit(owner: int, target: int, force: float, point: Vector3) -> void:
	var k := clampf(force, 0.2, 1.0)
	var glow := WeaponCatalog.color_of(WeaponCatalog.SHIELD)
	Sfx.play_at(self, &"sever", point, lerpf(-7.0, -1.0, k), 1.15)
	ImpactFx.streaks(self, point, glow, int(50.0 * k), 13.0, 0.4)
	ImpactFx.star(self, point, glow, 0.8 * k)
	ImpactFx.light_flash(self, point, glow, 6.0 * k, 8.0, 0.15)
	var victim: Node3D = referee.get("fighters")[target].get("node")
	ImpactFx.blood(self, point, (victim.global_position - point).normalized(), 0.4 * k, victim.global_position.y)
	if owner == 0:
		bike.call("feel_strike", 0.05)


## O escudo segurou: faíscas frias; zerou, estilhaça.
func _on_shielded(_index: int, _owner: int, left: float, point: Vector3) -> void:
	var glow := WeaponCatalog.color_of(WeaponCatalog.SHIELD)
	Sfx.play_at(self, &"ricochet", point, -8.0, 0.8)
	ImpactFx.streaks(self, point, glow, 14, 9.0, 0.25)
	if left <= 0.0:
		Sfx.play_at(self, &"crack", point, 0.0, 0.7)
		ImpactFx.burst(self, point, glow, 40, 9.0, 0.05, 0.6, 1.5)
		ImpactFx.light_flash(self, point, glow, 6.0, 8.0, 0.2)


## LEDs do painel: o rival vivo mais perto, se estiver fora da visão (cor = postura dele).
func _update_leds() -> void:
	var camera: Camera3D = bike.get("camera")
	var nearest: Node3D = null
	var nearest_d := LED_RANGE
	if camera != null and not bool(referee.get("over")):
		for f: Object in referee.call("alive_rivals"):
			var node: Node3D = f.get("node")
			var d := camera.global_position.distance_to(node.global_position)
			if d < nearest_d:
				nearest_d = d
				nearest = node
	if nearest == null:
		bike.call("set_rival_leds", false, false, Color.RED)
		return
	var target := nearest.global_position + (nearest.get("sim") as BikeSim).world_up()
	var visible := camera.is_position_in_frustum(target)
	var side := (camera.global_transform.affine_inverse() * target).x
	var color := Color(1.0, 0.2, 0.15)
	match int(nearest.call("stance")):
		EncounterResolver.Stance.SHIELD:
			color = Color(0.3, 0.95, 1.0)
		EncounterResolver.Stance.NONE:
			color = Color(1.0, 0.95, 0.85)
	bike.call("set_rival_leds", not visible and side < 0.0, not visible and side >= 0.0, color)


func _on_struck(attacker: int, _defender: int, result: EncounterResolver.Result, point: Vector3) -> void:
	var fighters: Array = referee.get("fighters")
	_strike_sound(result, point)
	var team: Color = fighters[attacker].get("team")
	match result.attacker.outcome:
		EncounterResolver.Outcome.PARRIED, EncounterResolver.Outcome.PERFECT_PARRY:
			ImpactFx.burst(self, point, ImpactFx.PARRY_CYAN, 40, 8.0, 0.04, 0.5, 2.0)
		EncounterResolver.Outcome.SHAFT:
			ImpactFx.burst(self, point, ImpactFx.SPARK, 12, 5.0, 0.03, 0.3)
		EncounterResolver.Outcome.CRIT:
			ImpactFx.burst(self, point, ImpactFx.CRIT_GOLD, 36, 9.0, 0.05, 0.8)
		EncounterResolver.Outcome.BIKE, EncounterResolver.Outcome.WHEEL:
			ImpactFx.burst(self, point, ImpactFx.SPARK, 30, 7.0, 0.03, 0.5)
		_:
			ImpactFx.burst(self, point, ImpactFx.SPARK, 16, 6.0, 0.03, 0.4)
	if result.attacker.lance_breaks:
		ImpactFx.splinters(self, point, team)
	_contact_fx(attacker, _defender, result, point)
	if attacker == 0:
		bike.call("feel_strike", 0.12 if result.attacker.lance_breaks else 0.05)


## Som de cada golpe (ADR-37): metal, crítico, aura aparando, lança partindo.
func _strike_sound(result: EncounterResolver.Result, point: Vector3) -> void:
	match result.attacker.outcome:
		EncounterResolver.Outcome.PARRIED, EncounterResolver.Outcome.PERFECT_PARRY:
			Sfx.play_at(self, &"zap", point, 0.0)
		EncounterResolver.Outcome.CRIT:
			Sfx.play_at(self, &"crit", point, 0.0)
		EncounterResolver.Outcome.SHAFT:
			Sfx.play_at(self, &"clang", point, -8.0, 0.8)
		_:
			Sfx.play_at(self, &"clang", point, -3.0)
	if result.attacker.lance_breaks:
		Sfx.play_at(self, &"crack", point, -2.0)


## Contato bem visível (ADR-39): riscos de faísca e clarão de luz em todo golpe que acerta;
## sangue quando o golpe pega o piloto (capacete, peito, braço).
func _contact_fx(attacker: int, defender: int, result: EncounterResolver.Result, point: Vector3) -> void:
	var fighters: Array = referee.get("fighters")
	var d := result.defender
	var hurt := d.rider_damage + d.bike_damage
	if hurt <= 0.0:
		if result.attacker.outcome == EncounterResolver.Outcome.PARRIED or result.attacker.outcome == EncounterResolver.Outcome.PERFECT_PARRY:
			ImpactFx.light_flash(self, point, ImpactFx.PARRY_CYAN, 5.0, 7.0, 0.2)
			ImpactFx.streaks(self, point, ImpactFx.PARRY_CYAN, 24, 10.0, 0.35)
			_shock(point, ImpactFx.PARRY_CYAN, 1.5)
		return
	var crit := result.attacker.outcome == EncounterResolver.Outcome.CRIT
	var power := clampf(hurt / 40.0, 0.2, 1.0)
	ImpactFx.streaks(self, point, ImpactFx.CRIT_GOLD if crit else ImpactFx.SPARK, int(lerpf(20.0, 60.0, power)), lerpf(9.0, 16.0, power), 0.45)
	ImpactFx.light_flash(self, point, ImpactFx.CRIT_GOLD if crit else ImpactFx.SPARK, lerpf(3.0, 9.0, power), lerpf(5.0, 10.0, power), 0.18)
	ImpactFx.star(self, point, ImpactFx.CRIT_GOLD if crit else ImpactFx.SPARK, lerpf(0.45, 1.1, power))
	if crit:
		_shock(point, ImpactFx.CRIT_GOLD, 2.2)
	if d.rider_damage > 0.0:
		var atk: Node3D = fighters[attacker].get("node")
		var victim: Node3D = fighters[defender].get("node")
		var forward := -atk.global_transform.basis.z
		ImpactFx.blood(self, point, forward, clampf(d.rider_damage / 35.0, 0.15, 1.0), victim.global_position.y)


## Anel de choque de frente para quem joga (ADR-85): aparada, crítico.
func _shock(point: Vector3, color: Color, radius: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var to := camera.global_position - point if camera != null else Vector3.BACK
	ImpactFx.ring(self, point, to.normalized() if to.length() > 0.1 else Vector3.BACK, color, radius)


## Espada de neon (ADR-63): chiado de plasma, faíscas ciano e o clarão do corte.
const SWORD_GLOW := Color(0.35, 1.0, 0.95)


## Cor da energia de quem golpeou: a do machado é roxa (ADR-89).
func _blade_glow(index: int) -> Color:
	var by: StringName = (referee.get("fighters") as Array)[index].call("melee_id")
	return WeaponCatalog.color_of(by) if by == WeaponCatalog.AXE else SWORD_GLOW


func _on_slashed(attacker: int, defender: int, result: EncounterResolver.Result, point: Vector3) -> void:
	var glow := _blade_glow(attacker)
	var crit := result.attacker.outcome == EncounterResolver.Outcome.CRIT
	Sfx.play_at(self, &"sever", point, 0.0 if crit else -3.0, 0.9 if crit else 1.0)
	if crit:
		Sfx.play_at(self, &"crit", point, -4.0)
	var fast: float = referee.call("impact_bonus", attacker, defender) / 0.4  # 0 a 1: o choque rápido estoura mais
	ImpactFx.streaks(self, point, glow, int(50.0 + 40.0 * fast), 14.0 + 8.0 * fast, 0.45)
	ImpactFx.burst(self, point, ImpactFx.CRIT_GOLD if crit else glow, 36, 8.0, 0.04, 0.6, 1.5)
	ImpactFx.light_flash(self, point, glow, 8.0, 9.0, 0.2)
	_contact_fx(attacker, defender, result, point)
	if attacker == 0:
		# O machado pesa: o tranco do acerto é o dobro (ADR-94).
		bike.call("feel_strike", (0.17 if glow != SWORD_GLOW else 0.08) * (1.0 + 0.8 * fast))
	if glow != SWORD_GLOW:
		_shock(point, glow, 2.6)
		Sfx.play_at(self, &"crunch", point, -4.0, 0.7)


func _on_slash_parried(_attacker: int, _defender: int, perfect: bool, point: Vector3) -> void:
	Sfx.play_at(self, &"clang", point, -2.0, 0.7)
	Sfx.play_at(self, &"zap", point, -3.0, 1.2 if perfect else 1.0)
	ImpactFx.streaks(self, point, ImpactFx.PARRY_CYAN, 40 if perfect else 24, 12.0, 0.4)
	ImpactFx.light_flash(self, point, ImpactFx.PARRY_CYAN, 7.0 if perfect else 4.0, 8.0, 0.2)
	ImpactFx.star(self, point, ImpactFx.PARRY_CYAN, 0.9 if perfect else 0.6)
	_shock(point, ImpactFx.PARRY_CYAN, 2.4 if perfect else 1.4)


func _on_bullet_cut(owner: int, point: Vector3) -> void:
	Sfx.play_at(self, &"sizzle", point, -6.0, 1.4)
	ImpactFx.streaks(self, point, _blade_glow(owner), 14, 8.0, 0.25)


func _on_collided(_a: int, _b: int, point: Vector3) -> void:
	Sfx.play_at(self, &"crunch", point, 0.0)
	ImpactFx.streaks(self, point, ImpactFx.SPARK, 60, 14.0, 0.5)
	ImpactFx.light_flash(self, point, ImpactFx.SPARK, 7.0, 9.0, 0.2)
	ImpactFx.burst(self, point, ImpactFx.SPARK, 40, 9.0, 0.035, 0.6)
	ImpactFx.star(self, point, ImpactFx.SPARK, 1.2)


func fighters_index_of(f: Object) -> int:
	return (referee.get("fighters") as Array).find(f)


## Dá a pistola a um rival já criado e põe o laser dele na tela (ADR-46).
func arm_rival(rival: Node3D, spread: float, lead: float = 0.7, telegraph_scale: float = 1.0) -> void:
	rival.call("arm_gun", spread, lead, telegraph_scale)
	if bullet_fx != null and not bullet_fx.shooters.has(rival):
		bullet_fx.shooters.append(rival)


## Bala acertou (ADR-46): faíscas e estalo; no piloto, um pouco de sangue.
func _on_shot_hit(owner: int, target: int, result: EncounterResolver.Result, point: Vector3) -> void:
	var d := result.defender
	var crit := result.attacker.outcome == EncounterResolver.Outcome.CRIT
	ImpactFx.burst(self, point, ImpactFx.CRIT_GOLD if crit else ImpactFx.SPARK, 14, 6.0, 0.03, 0.3)
	ImpactFx.streaks(self, point, ImpactFx.SPARK, 8, 9.0, 0.25)
	ImpactFx.star(self, point, ImpactFx.CRIT_GOLD if crit else ImpactFx.SPARK, 0.4 if crit else 0.22, 0.09)
	ImpactFx.light_flash(self, point, ImpactFx.SPARK, 2.5, 4.0, 0.08)
	if float(referee.get("fighters")[target].get("plate")) >= 1.0:
		ImpactFx.streaks(self, point, WeaponBar.STEEL, 10, 7.0, 0.3)  # a couraça segurou (ADR-109)
	Sfx.play_at(self, &"crit" if crit else &"clang", point, -6.0 if crit else -9.0, 1.5)
	if d.rider_damage > 0.0:
		var victim: Node3D = referee.get("fighters")[target].get("node")
		var shooter: Node3D = referee.get("fighters")[owner].get("node")
		ImpactFx.blood(self, point, (point - shooter.global_position).normalized(), clampf(d.rider_damage / 30.0, 0.1, 0.6), victim.global_position.y)
	if target == 0:
		bike.call("feel_strike", 0.04)


## Bala na aura (ADR-46): ricochete ciano; a perfeita volta para quem atirou.
func _on_shot_parried(_owner: int, _target: int, perfect: bool, point: Vector3) -> void:
	Sfx.play_at(self, &"ricochet", point, -4.0)
	Sfx.play_at(self, &"zap", point, -6.0, 1.3)
	ImpactFx.streaks(self, point, ImpactFx.PARRY_CYAN, 30 if perfect else 16, 11.0, 0.3)
	ImpactFx.light_flash(self, point, ImpactFx.PARRY_CYAN, 5.0 if perfect else 3.0, 6.0, 0.15)


func _on_rearmed(_index: int, point: Vector3) -> void:
	ImpactFx.burst(self, point, Color(1.0, 0.66, 0.24), 20, 3.0, 0.04, 0.6, 1.0)


func _gadgets() -> Gadgets:
	return referee.call("gadgets")
