extends "res://src/core/map_session.gd"
## Uma luta do roguelike (ADR-45, ADR-64). A mesma justa do modo arena, montada a partir da corrida
## atual (CampaignRun): rivais e chefes da luta, vida e melhorias do jogador. No fim mostra a
## escolha de melhoria (vitória) ou o resumo (derrota) e troca de cena para a próxima luta.

const CampaignOverlay := preload("res://src/ui/campaign_overlay.gd")
const SCENE := "res://src/core/campaign_session.tscn"
const BOSS_PALETTES := {
	&"ariete": {"white": Color(0.12, 0.12, 0.13), "blue": Color(0.55, 0.32, 0.08), "navy": Color(0.05, 0.05, 0.06), "gold": Color(1.0, 0.6, 0.15)},
	&"rainha": {"white": Color(0.92, 0.9, 0.95), "blue": Color(0.62, 0.08, 0.32), "navy": Color(0.18, 0.03, 0.1), "gold": Color(1.0, 0.85, 0.4)},
	&"blindado": {"white": Color(0.86, 0.88, 0.92), "blue": Color(0.9, 0.12, 0.1), "navy": Color(0.08, 0.08, 0.09), "gold": Color(1.0, 0.3, 0.2)},
	&"antipoda": {"white": Color(0.9, 0.9, 0.93), "blue": Color(0.05, 0.2, 0.75), "navy": Color(0.05, 0.07, 0.14), "gold": Color(0.4, 0.75, 1.0)},
	&"sahur": {"white": Color(0.42, 0.27, 0.15), "blue": Color(0.85, 0.2, 0.15), "navy": Color(0.3, 0.18, 0.08), "gold": Color(1.0, 0.85, 0.5)},
}
const MINION_PALETTE := {"white": Color(0.3, 0.28, 0.25), "blue": Color(0.4, 0.26, 0.1), "navy": Color(0.08, 0.06, 0.05), "gold": Color(0.6, 0.45, 0.2)}
const QuakeFx := preload("res://src/fx/quake_fx.gd")
const TRUCK_TIPS := {
	TruckBrain.Move.BROADSIDE: ["ELE FECHOU A PISTA!", "Passe pela ponta e bata no flanco."],
	TruckBrain.Move.WINDUP: ["ELE VAI TE ESPREMER!", "Freie: ele passa direto e bate no muro."],
	TruckBrain.Move.STUN: ["ELE FICOU ZONZO!", "Bata agora."],
	TruckBrain.Move.DASH: ["TURBINA!", "Saia da linha dele."],
}
const TRUCK_PARTS := [
	["LIMPA-TRILHO QUEBRADO!", "A couraça dele acabou."],
	["O NÚCLEO APARECEU!", "Todo golpe dói mais agora."],
	["A TORRE VOOU!", "Sem metralhadora, ele despeja mísseis."],
]
const STUCK_DAMAGE := 1.6  ## × no Antípoda preso no chão depois do salto
const STUN_TIME := 2.5  ## s de guarda aberta do Aríete depois de uma aparada perfeita sua
const END_DELAY := 2.2  ## s (tempo real) para ver a queda antes da tela de fim

var run: CampaignRun
var boss_index := -1
var boss_id: StringName = &""
var boss_phase := 1
var _boss_leap := 0
var _told_stuck := false
var _truck_move := 0
var _told_truck := {}
var _boss_stun_until := -1.0
var _feedback: Node


func _ready() -> void:
	if run == null:
		run = CampaignRun.current if CampaignRun.current != null else CampaignRun.start()
	var data := run.level_data()
	var profiles: Array = data.rivals
	if data.has("boss"):
		boss_id = data.boss
		profiles = [boss_id]
		rival_palettes = [BOSS_PALETTES[boss_id]]
		rival_styles = [boss_id]  # visual próprio de cada chefe (ADR-68, ADR-69)
	rival_count = profiles.size()
	player_weapons = run.weapons.duplicate()  # coldres da corrida (ADR-54)
	bike_stats_override = run.bike_stats(BIKE_STATS)
	arena_fire_rival = -1
	orb_enabled = run.level >= 1  # esferas de boost a partir da segunda luta (ADR-48)
	super()
	for i in rivals.size():
		_configure_rival(i + 1, profiles[i])
	if boss_id != &"":
		boss_index = 1
		# Dano do chefe pela luta (ADR-65): o primeiro bate menos, o segundo mais. A vida já
		# veio escalada em `_configure_rival`.
		var bf: Object = referee.get("fighters")[boss_index]
		bf.set("dmg_out", float(bf.get("dmg_out")) * float(data.get("dmg_scale", 1.0)))
		bf.set("is_boss", true)
		if boss_id == &"antipoda":
			_add_quakes(bf)
		elif boss_id == &"blindado":
			_arm_truck(bf)
	_configure_player()
	for child in ui.get_children():
		if child.get_script() == JoustHud:
			child.set("end_button_enabled", false)
		elif child.get_script() == CombatFeedback:
			_feedback = child
	referee.connect("finished", _on_finished)
	referee.connect("struck", _on_campaign_struck)
	referee.connect("slashed", _on_bat)
	referee.connect("slash_parried", _on_bat)
	overlay = CampaignOverlay.new()
	overlay.run = run
	ui.add_child(overlay)
	overlay.connect("continue_pressed", _next)
	overlay.connect("restart_pressed", _restart)
	overlay.connect("menu_pressed", _to_menu)
	overlay.call("show_intro")
	referee.connect("perk_fired", _on_perk_fired)
	if run.perks().has(&"largada"):
		referee.call("grant_boost", 0)
	if boss_id == &"sahur":
		Sfx.play(self, &"tung", 2.0)
	overlay.connect("cards_changed", _keep)
	_keep()
	setup_map()


## Guarda a corrida no aparelho (ADR-134).
func _keep() -> void:
	if run == CampaignRun.current:
		RunSave.store(run)


## A corrida acabou: entra no histórico e não há mais o que continuar.
func _close_run(won: bool) -> void:
	if run == CampaignRun.current:
		RunSave.clear()
		History.add_run(run, won)


func map_id() -> StringName:
	if run == null:
		run = CampaignRun.current if CampaignRun.current != null else CampaignRun.start()
	return CampaignRun.map_of(run.level)


func _configure_rival(index: int, profile_id: StringName) -> void:
	var p: Dictionary = CampaignRun.RIVALS[profile_id]
	# A vida varia com a luta da corrida (ADR-65): mais fracos no começo, mais fortes no fim.
	var health: float = p.health * float(run.level_data().get("health_scale", CampaignRun.health_scale(run.level)))
	var f: Object = referee.get("fighters")[index]
	BossKit.configure(f, p, health)
	if p.has("gun") and not bullet_fx.shooters.has(f.get("node")):
		bullet_fx.shooters.append(f.get("node"))


func _configure_player() -> void:
	var s := run.stats
	var me: Object = referee.get("fighters")[0]
	# Melhorias (ADR-73): comportamentos no árbitro e na moto, números de cada arma nas regras dela.
	var perks := run.perks()
	bike.set("perks", perks)
	bike.call("build_weapon_rules", run.weapon_mods)
	bike.call("refill_ammo")
	if perks.has(&"sobrevivente"):
		run.rider = maxf(run.rider, 0.7 * s.max_rider)
		run.machine = maxf(run.machine, 0.7 * s.max_machine)
	if perks.has(&"ima"):
		rules.orb_respawn *= 0.5
		_orb_timer *= 0.5
	run.apply_to_fighter(me)
	me.set("rider", run.rider)
	me.set("machine", run.machine)
	referee.set("energy", SkillCatalog.start_charge(perks))


## O Antípoda (ADR-115): pesado demais para ser arrancado da moto; o alvo e a onda têm desenho próprio.
func _add_quakes(boss: Object) -> void:
	boss.set("unseat_scale", 0.0)
	var fx := QuakeFx.new()
	fx.referee = referee
	fx.boss = boss.get("node")
	add_child(fx)


## Mísseis e minas do Blindado (ADR-167).
func _arm_truck(boss: Object) -> void:
	var truck: Node3D = boss.get("node")
	truck.set("referee", referee)
	var fx := HazardFx.new()
	fx.track = track
	add_child(fx)
	fx.follow(truck.get("hazards"))
	truck.connect("broke", func(part: int) -> void:
		if not bool(referee.get("over")):
			overlay.call("banner", TRUCK_PARTS[part - 1][0], TRUCK_PARTS[part - 1][1]))


## O salto muda as zonas de acerto dele; preso no chão, ele leva mais dano.
func _watch_antipoda(boss: Object, clock: float) -> void:
	var node: Node3D = boss.get("node")
	boss.set("hit_scale", node.get("hit_scale"))
	var leap: int = node.get("leap")
	if leap == _boss_leap:
		return
	_boss_leap = leap
	if leap == RobotBoss.Leap.CHARGE and int(node.get("flips")) == 0:
		overlay.call("banner", "ELE VIROU A GRAVIDADE!", "Saia do círculo azul no asfalto.")
	elif leap == RobotBoss.Leap.STUCK:
		boss.set("open_mult", STUCK_DAMAGE)
		boss.set("open_until", clock + RobotBoss.STUCK)
		var gap := RivalBrain.along_distance(bike.get("sim"), node.get("sim"))
		if not _told_stuck and gap > 0.0 and gap < 95.0:
			_told_stuck = true
			overlay.call("banner", "ELE ESTÁ PRESO!", "A cabeça desceu: bata agora.")


## Atravessado ou zonzo, o Blindado leva mais (ADR-116). Cada manobra é explicada na primeira vez.
func _watch_truck(boss: Object, clock: float) -> void:
	var truck: Node3D = boss.get("node")
	var open: float = truck.call("exposed")
	if open > 1.0 and not (boss.call("opened", clock) and float(boss.get("open_mult")) > open):
		boss.set("open_mult", open)
		boss.set("open_until", clock + 0.1)
	var move: int = (truck.get("brain") as TruckBrain).move
	if move == _truck_move:
		return
	_truck_move = move
	var tip: Array = TRUCK_TIPS.get(move, [])
	if tip.is_empty() or _told_truck.has(move) or absf(RivalBrain.along_distance(bike.get("sim"), truck.get("sim"))) > 100.0:
		return
	_told_truck[move] = true
	overlay.call("banner", tip[0], tip[1])


## Uma melhoria agiu (ADR-73): aviso curto e som.
func _on_perk_fired(id: StringName, point: Vector3) -> void:
	overlay.call("banner", UpgradeCatalog.find(id).name + "!")
	match id:
		&"tungtung":
			Sfx.play_at(self, &"tung", point, 0.0, 1.1)
		&"colapso":
			_collapse_fx(point)
		&"fenix":
			Sfx.play(self, &"boost", 0.0)
		_:
			Sfx.play_at(self, &"crit", point, -2.0, 0.8)


func _physics_process(delta: float) -> void:
	super(delta)
	if referee != null and not bool(referee.get("over")):
		_update_weather(delta)
	if referee == null or boss_index < 0 or bool(referee.get("over")):
		return
	var boss: Object = referee.get("fighters")[boss_index]
	if boss.get("down"):
		return
	var clock: float = referee.get("clock")
	if boss_id == &"ariete":
		var armor: float = CampaignRun.RIVALS[&"ariete"].armor if boss_phase == 1 and not boss.call("opened", clock) else 1.0  # o PULSO tira as placas
		boss.set("dmg_in", armor * (2.5 if clock <= _boss_stun_until else 1.0))
	elif boss_id == &"antipoda":
		_watch_antipoda(boss, clock)
	elif boss_id == &"blindado":
		_watch_truck(boss, clock)
	var left := minf(float(boss.get("rider")) / float(boss.get("max_rider")), float(boss.get("machine")) / float(boss.get("max_machine")))
	if boss_id == &"blindado":
		boss.get("node").call("wear", left, boss)
	if boss_phase == 1 and left <= 0.5:
		_boss_phase_two(boss)


## Metade da vida: o Aríete perde as placas e chama 2 lacaios; a Rainha entra em fúria.
func _boss_phase_two(boss: Object) -> void:
	boss_phase = 2
	var brain: RivalBrain = boss.get("node").get("brain")
	brain.cruise_ratio = 1.0
	var model: Node3D = boss.get("node").get("model")
	if model != null and model.has_method("set_phase"):
		model.call("set_phase", 2)
	if boss_id == &"sahur":
		Sfx.play(self, &"tung", 2.0)
		overlay.call("banner", "TUNG TUNG TUNG!", "Ele ficou bravo.")
	elif boss_id == &"antipoda":
		boss.get("node").call("overdrive")
		overlay.call("banner", "DE PERNAS PARA O AR!", "A onda do pouso vai longe: apare quando ela chegar.")
	elif boss_id == &"blindado":
		boss.get("node").call("overdrive")
		overlay.call("banner", "SOBRECARGA!", "Mais rápido, e a metralhadora não para.")
	elif boss_id == &"ariete":
		overlay.call("banner", "AS PLACAS CAÍRAM!", "Ele chamou reforços.")
		var p := bike.get("sim") as BikeSim
		for k in 2:
			var s := p.s + track.length() * (0.35 + 0.3 * k)
			var index := spawn_rival(s, -3.0 + 6.0 * k, 1 if k == 0 else -1, MINION_PALETTE, 101 + k * 17)
			_configure_rival(index, &"lacaio")
	else:
		boss.set("dmg_out", float(boss.get("dmg_out")) * 1.35)
		brain.feint_chance = 0.75
		arm_rival(boss.get("node"), 1.4, 0.9, 0.75)
		overlay.call("banner", "ELA SACOU A PISTOLA!", "Aparada perfeita devolve a bala.")


## Cada bastonada do Sahur faz tung, acertando ou aparada (ADR-71).
func _on_bat(owner: int, _target: int, _extra: Variant, point: Vector3) -> void:
	if boss_id == &"sahur" and owner == boss_index:
		Sfx.play_at(self, &"tung", point, -2.0, 1.15)


func _on_campaign_struck(attacker: int, defender: int, result: EncounterResolver.Result, _point: Vector3) -> void:
	# Aparada perfeita sua na carga do Aríete: guarda aberta (ADR-45).
	if boss_id == &"ariete" and attacker == boss_index and defender == 0 \
			and result.defender.outcome == EncounterResolver.Outcome.PERFECT_PARRY:
		_boss_stun_until = float(referee.get("clock")) + STUN_TIME
		var boss: Object = referee.get("fighters")[boss_index]
		(boss.get("node").get("sim") as BikeSim).apply_impact(0.0, 0.5, STUN_TIME * 0.6, 0.6)
		overlay.call("banner", "GUARDA ABERTA!", "Ataque agora: dano ×2,5")


func _on_finished(won: bool) -> void:
	var me: Object = referee.get("fighters")[0]
	var dealt: float = float(_feedback.get("dealt_total")) if _feedback != null else 0.0
	if not won:  # antes da espera: fechar o jogo ao cair não desfaz a queda
		run.dealt += dealt
		_close_run(false)
	await get_tree().create_timer(END_DELAY, true, false, true).timeout
	if not is_inside_tree():
		return
	if won:
		run.win(float(me.get("rider")), float(me.get("machine")), dealt)
		if run.is_last():
			_close_run(true)
			overlay.call("show_victory")
		else:
			run.deal()
			_keep()
			hints.visible = false  # não disputar espaço com as cartas
			overlay.call("show_cards")
	else:
		overlay.call("show_defeat")
	var input := controller as Node
	if input.has_method("release_mouse"):
		input.call("release_mouse")


func _next() -> void:
	run.advance()
	_change(SCENE)


func _restart() -> void:
	SkillSelect.open(ui, func() -> void:
		CampaignRun.start()
		_change(SCENE))


func _to_menu() -> void:
	CampaignRun.current = null
	_change("res://src/boot/boot.tscn")


func _change(path: String) -> void:
	Engine.time_scale = 1.0
	if path == SCENE:
		MatchLoader.go(get_tree(), path, CampaignRun.map_of(CampaignRun.current.level))
	else:
		get_tree().change_scene_to_file(path)
