extends "res://src/core/joust_session.gd"
## Uma luta do roguelike (ADR-45, ADR-64). A mesma justa do modo arena, montada a partir da corrida
## atual (CampaignRun): rivais e chefes da luta, vida e melhorias do jogador. No fim mostra a
## escolha de melhoria (vitória) ou o resumo (derrota) e troca de cena para a próxima luta.

const CampaignOverlay := preload("res://src/ui/campaign_overlay.gd")
const SerraArena := preload("res://src/tracks/serra_arena.gd")
const BrejoArena := preload("res://src/tracks/brejo_arena.gd")
const Headlights := preload("res://src/vehicle/headlights.gd")
const SCENE := "res://src/core/campaign_session.tscn"
const BOSS_PALETTES := {
	&"ariete": {"white": Color(0.12, 0.12, 0.13), "blue": Color(0.55, 0.32, 0.08), "navy": Color(0.05, 0.05, 0.06), "gold": Color(1.0, 0.6, 0.15)},
	&"rainha": {"white": Color(0.92, 0.9, 0.95), "blue": Color(0.62, 0.08, 0.32), "navy": Color(0.18, 0.03, 0.1), "gold": Color(1.0, 0.85, 0.4)},
	&"blindado": {"white": Color(0.62, 0.64, 0.66), "blue": Color(0.9, 0.12, 0.1), "navy": Color(0.08, 0.08, 0.09), "gold": Color(1.0, 0.3, 0.2)},
	&"sahur": {"white": Color(0.42, 0.27, 0.15), "blue": Color(0.85, 0.2, 0.15), "navy": Color(0.3, 0.18, 0.08), "gold": Color(1.0, 0.85, 0.5)},
}
const MINION_PALETTE := {"white": Color(0.3, 0.28, 0.25), "blue": Color(0.4, 0.26, 0.1), "navy": Color(0.08, 0.06, 0.05), "gold": Color(0.6, 0.45, 0.2)}
const STUN_TIME := 2.5  ## s de guarda aberta do Aríete depois de uma aparada perfeita sua
const END_DELAY := 2.2  ## s (tempo real) para ver a queda antes da tela de fim

var run: CampaignRun
var overlay: Control
var boss_index := -1
var boss_id: StringName = &""
var boss_phase := 1
var _boss_stun_until := -1.0
var _feedback: Node
var weather: SerraWeather  ## vento e gelo da Serra (ADR-50); null no anel
var _was_warning := false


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
	if is_brejo():
		_setup_brejo()
	elif is_serra():
		weather = SerraWeather.new(track as SerraTrack)
		arena.set("follow", bike)
		get_tree().create_timer(4.2, false).timeout.connect(func() -> void:
			overlay.call("banner", "A SERRA", "Vento na barragem empurra para o abismo. Gelo na encosta."))


func map_id() -> StringName:
	if run == null:
		run = CampaignRun.current if CampaignRun.current != null else CampaignRun.start()
	return CampaignRun.map_of(run.level)


func is_serra() -> bool:
	return map_id() == &"serra"


func is_brejo() -> bool:
	return map_id() == &"brejo"


func _make_track() -> RingTrack:
	match map_id():
		&"serra":
			return SerraTrack.new()
		&"brejo":
			return BrejoTrack.new()
	return super()


func _make_arena() -> Node3D:
	match map_id():
		&"serra":
			return SerraArena.new()
		&"brejo":
			return BrejoArena.new()
	return super()


func _build_environment() -> void:
	match map_id():
		&"serra":
			SerraArena.make_environment(self)
		&"brejo":
			BrejoArena.make_environment(self)
		_:
			super()
			return
	add_child(PsxPost.new())


## Brejo (ADR-67): noite, faróis em todas as motos (e no caminhão), vaga-lumes atrás de você.
func _setup_brejo() -> void:
	arena.set("follow", bike)
	Headlights.attach(bike, true)
	for r: Node3D in rivals:
		Headlights.attach(r, false)
	get_tree().create_timer(4.2, false).timeout.connect(func() -> void:
		overlay.call("banner", "O BREJO", "Noite fechada. Poças no asfalto seguram e escorregam."))


func spawn_rival(start_s: float, start_x: float, direction: int, palette: Dictionary, seed_value: int, slot: int = -1,
		style: StringName = &"") -> int:
	var index := super(start_s, start_x, direction, palette, seed_value, slot, style)
	if is_brejo() and is_inside_tree() and bike != null and arena != null:
		Headlights.attach(referee.get("fighters")[index].get("node"), false)  # lacaios que chegam no meio da luta
	return index


## Vento e gelo em todas as motos de pé; aviso (assobio) antes da rajada.
func _update_weather(delta: float) -> void:
	if track is BrejoTrack:
		var brejo := track as BrejoTrack
		for f: Object in referee.get("fighters"):
			var fs: BikeSim = f.get("sim")
			if f.get("down"):
				continue
			var wet := brejo.apply_water(fs, delta)
			if not wet:
				fs.grip = 1.0
			if f.get("node") == bike:
				arena.call("set_splash", wet and fs.speed > 6.0)
		return
	if weather == null:
		return
	var clock: float = referee.get("clock")
	for f: Object in referee.get("fighters"):
		var fs: BikeSim = f.get("sim")
		if not f.get("down") and not fs.is_off_track():
			weather.apply(fs, clock, delta)
		elif fs.is_off_track():
			fs.grip = 1.0
	arena.call("set_wind", weather.wind_visual(clock))
	var warn := weather.warning(clock)
	if warn and not _was_warning:
		Sfx.play(self, &"wind", -4.0)
	_was_warning = warn


func _configure_rival(index: int, profile_id: StringName) -> void:
	var p: Dictionary = CampaignRun.RIVALS[profile_id]
	# A vida varia com a luta da corrida (ADR-65): mais fracos no começo, mais fortes no fim.
	var health: float = p.health * float(run.level_data().get("health_scale", CampaignRun.health_scale(run.level)))
	referee.call("set_max_health", index, health, health)
	var f: Object = referee.get("fighters")[index]
	f.set("dmg_out", p.dmg)
	f.set("dmg_in", p.get("armor", 1.0))
	var brain: RivalBrain = f.get("node").get("brain")
	brain.read_chance = p.read
	brain.feint_chance = p.feint
	brain.line_error = p.line
	brain.cruise_ratio = p.cruise
	brain.shield_timing = p.get("shield_timing", brain.shield_timing)
	if p.has("fire"):
		arm_fire(index, p.fire)
	if p.has("sword"):
		arm_sword(index, p.sword)
	if p.has("gun"):
		var g: Dictionary = p.gun
		arm_rival(f.get("node"), g.spread, g.lead, g.telegraph)
	if p.has("weights"):
		var w: Dictionary = p.weights
		brain.weights = {RivalBrain.Plan.CHEST: w.chest, RivalBrain.Plan.HELMET: w.helmet, RivalBrain.Plan.EARLY: w.early,
				RivalBrain.Plan.SHIELD: w.shield, RivalBrain.Plan.NONE: w.none}


func _configure_player() -> void:
	var s := run.stats
	referee.call("set_max_health", 0, s.max_rider, s.max_machine, false)
	var me: Object = referee.get("fighters")[0]
	# Melhorias (ADR-73): comportamentos no árbitro e na moto, números de cada arma nas regras dela.
	var perks := run.perks()
	me.set("perks", perks)
	bike.set("perks", perks)
	bike.call("build_weapon_rules", run.weapon_mods)
	bike.call("refill_ammo")
	if perks.has(&"sobrevivente"):
		run.rider = maxf(run.rider, 0.7 * s.max_rider)
		run.machine = maxf(run.machine, 0.7 * s.max_machine)
	if perks.has(&"ima"):
		rules.orb_respawn *= 0.5
		_orb_timer *= 0.5
	me.set("rider", run.rider)
	me.set("machine", run.machine)
	me.set("dmg_out", s.dmg_out)
	me.set("in_kind", {&"bullet": s.in_bullet, &"fire": s.in_fire, &"blast": s.in_blast, &"collision": s.in_collision})
	me.set("unseat_scale", s.unseat)
	me.set("dmg_in", s.dmg_in)
	me.set("parry_bonus", s.parry_bonus)
	me.set("thorns", s.thorns)
	me.set("counter_time", s.counter_time)
	me.set("adrenaline", s.adrenaline)
	me.set("titanium", s.titanium)
	referee.set("focus_drain_scale", s.focus_drain_scale)
	referee.set("focus_hit_refill", s.focus_hit_refill)
	(bike.get("lance_state") as LanceState).shield_cooldown_scale = s.cooldown_scale
	(bike.get("lance_state") as LanceState).shield_bonus = s.shield_bonus


## Uma melhoria agiu (ADR-73): aviso curto e som.
func _on_perk_fired(id: StringName, point: Vector3) -> void:
	overlay.call("banner", UpgradeCatalog.find(id).name + "!")
	match id:
		&"tungtung":
			Sfx.play_at(self, &"tung", point, 0.0, 1.1)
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
		var armor: float = CampaignRun.RIVALS[&"ariete"].armor if boss_phase == 1 else 1.0
		boss.set("dmg_in", armor * (2.5 if clock <= _boss_stun_until else 1.0))
	var left := minf(float(boss.get("rider")) / float(boss.get("max_rider")), float(boss.get("machine")) / float(boss.get("max_machine")))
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
	elif boss_id == &"blindado":
		boss.get("node").call("overdrive")
		overlay.call("banner", "SOBRECARGA!", "Espinhos em brasa e a metralhadora não para.")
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
	await get_tree().create_timer(END_DELAY, true, false, true).timeout
	if not is_inside_tree():
		return
	if won:
		run.win(float(me.get("rider")), float(me.get("machine")), dealt)
		if run.is_last():
			overlay.call("show_victory")
		else:
			run.deal()
			hints.visible = false  # não disputar espaço com as cartas
			overlay.call("show_cards")
	else:
		run.dealt += dealt
		overlay.call("show_defeat")
	var input := controller as Node
	if input.has_method("release_mouse"):
		input.call("release_mouse")


func _next() -> void:
	run.advance()
	_change(SCENE)


func _restart() -> void:
	CampaignRun.start()
	_change(SCENE)


func _to_menu() -> void:
	CampaignRun.current = null
	_change("res://src/boot/boot.tscn")


func _change(path: String) -> void:
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(path)
