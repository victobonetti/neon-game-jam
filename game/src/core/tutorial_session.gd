extends "res://src/core/joust_session.gd"
## O tutorial jogado (ADR-114): a mesma justa, num mundo simples, com um rival só, que aparece quando a lição
## precisa dele e volta à sua frente quando passa. Aqui se observa o que o piloto fez e se avisa o curso
## (`TutorialCourse`); o que está na tela é do `TutorialPanel`.

const TreinoArena := preload("res://src/tracks/treino_arena.gd")
const SCENE := "res://src/core/tutorial_session.tscn"
const MAP := &"treino"
const FAST := 120.0 / 3.6  ## m/s
const BRAKED_FROM := 25.0
const BRAKED_TO := 4.0
const FOE_AHEAD := 120.0  ## m à frente em que o rival aparece
const FOE_BEHIND := 18.0  ## m para trás: já passou, volta à frente
const GATE_GAP := 48.0  ## m entre portões
const GATE_HALF := 2.6  ## m de meia-largura
const THRUST_GRACE := 0.6  ## s entre a estocada e o golpe que ela dá
const GREEN := Color(0.45, 1.0, 0.6)
const RED := Color(0.95, 0.12, 0.18)

var course: TutorialCourse
var panel: TutorialPanel
var foe_kind := &""
var _was_fast := false
var _heading_from := 1
var _held := WeaponCatalog.LANCE
var _rockets := 0
var _thrust_at := -10.0
var _foe_wait := 0.0
var _gates: Array[Dictionary] = []  ## {node, s, x}
var _gate_side := 1.0


func _ready() -> void:
	rival_count = 1
	arena_fire_rival = -1
	player_weapons = [WeaponCatalog.LANCE]
	super()
	referee.set("endless", true)
	referee.get("fighters")[0].set("skill", SkillCatalog.TEMPO)
	_hints.process_mode = Node.PROCESS_MODE_DISABLED  # a legenda diria a resposta da prova
	hints.visible = false
	feedback.show_total = false
	var foe: Node3D = rivals[0]
	foe.call("arm_gun", 5.0)
	(foe.get("brain") as RivalBrain).gun.owned = false
	bullet_fx.shooters.append(foe)
	referee.connect("struck", _saw_strike)
	referee.connect("shot_hit", func(owner: int, _t: int, _r: Variant, _p: Vector3) -> void:
		if owner == 0:
			course.report(&"shot"))
	referee.connect("slashed", func(owner: int, _t: int, _r: Variant, _p: Vector3) -> void:
		if owner == 0:
			course.report(&"slash"))
	referee.connect("blasted", func(owner: int, target: int, _s: float, _p: Vector3) -> void:
		if owner == 0 and target > 0:
			course.report(&"blast"))
	referee.connect("skill_used", func(index: int, _id: StringName, _until: float) -> void:
		if index == 0:
			course.report(&"skill"))
	referee.connect("rammed", func(a: int, _b: int, _p: Vector3) -> void:
		if a == 0:
			course.report(&"ram"))
	referee.connect("eliminated", func(index: int) -> void:
		if index > 0:
			course.report(&"win"))
	course = TutorialCourse.new(TutorialCourse.saved_step())
	course.stepped.connect(_begin)
	course.scored.connect(func() -> void: Sfx.play(self, &"locked", -10.0))
	course.passed.connect(func(_s: Dictionary) -> void:
		panel.cheer()
		Sfx.play(self, &"pickup", -6.0))
	course.failed.connect(func(_s: Dictionary) -> void:
		Sfx.play(self, &"slow_out", -8.0)
		_begin_arms())
	course.finished.connect(_end)
	panel = TutorialPanel.new()
	panel.course = course
	panel.skipped.connect(course.skip)
	panel.again.connect(func() -> void: MatchLoader.go(get_tree(), SCENE, MAP))
	panel.leave.connect(func() -> void: get_tree().change_scene_to_file("res://src/boot/boot.tscn"))
	ui.add_child(panel)
	_begin()


func map_id() -> StringName:
	return MAP


func _make_arena() -> Node3D:
	return TreinoArena.new()


func _build_environment() -> void:
	TreinoArena.make_environment(self)
	add_child(RenderQuality.new())


## Prepara o mundo para o passo que começou.
func _begin() -> void:
	var step := course.step()
	_was_fast = false
	_heading_from = (bike.get("sim") as BikeSim).direction
	_clear_gates()
	_drop_orb()
	ammo_crates.call("clear")
	_begin_arms()
	foe_kind = step.get("foe", &"")
	_park_foe()
	_foe_wait = 1.2
	var me: Object = referee.get("fighters")[0]
	me.set("boost_until", 0.01 if me.call("boosted", referee.get("clock")) else -1.0)  # o árbitro apaga no próximo tick
	if step.id == &"skill" or step.id == &"p_skill":
		referee.set("slow_active", false)
	referee.set("energy", 1.0)


func _begin_arms() -> void:
	var arms: Array = course.step().arms
	bike.call("set_weapons", arms)
	(bike.get("loadout") as Loadout).active = arms[0]
	bike.call("_sync_weapons")
	bike.call("refill_ammo")
	referee.get("fighters")[0].set("fire_owned", arms.has(WeaponCatalog.FIRE))
	_held = arms[0]
	if course.step().id == &"caixa":
		var tube: BazookaState = bike.get("bazooka")
		tube.loaded = false
		tube.reserve = 0
		_rockets = 0
		ammo_crates.set("_timer", 0.0)


func _physics_process(delta: float) -> void:
	super(delta)
	if referee == null or course == null or course.over:
		return
	var dt := delta / maxf(Engine.time_scale, 0.05)
	course.tick(dt)
	if course.over:
		return
	_protect()
	_watch(delta)
	_drive_foe(delta)
	match course.step().on:
		&"gate":
			_step_gates()
		&"boost":
			_step_orb()
		&"ram":
			if course.cheer <= 0.0:
				referee.call("grant_boost", 0)


## Só o duelo machuca. O árbitro roda depois: a vida volta antes de alguém cair.
func _protect() -> void:
	var fighters: Array = referee.get("fighters")
	var me: Object = fighters[0]
	var dueling := foe_kind == &"duelo"
	me.set("assist_unseat", 0.0)
	me.set("fuel", 1.0)
	me.set("dmg_in", 0.5 if dueling else 0.0)
	if not dueling:
		me.set("rider", me.get("max_rider"))
		me.set("machine", me.get("max_machine"))
		referee.set("energy", 1.0)
		var foe: Object = fighters[1]
		foe.set("rider", foe.get("max_rider"))
		foe.set("machine", foe.get("max_machine"))
		foe.set("unseat_scale", 0.0)
		if course.step().on != &"crate":
			(bike.get("bazooka") as BazookaState).reserve = maxi(1, (bike.get("bazooka") as BazookaState).reserve)
	elif minf(float(me.get("rider")) / float(me.get("max_rider")), float(me.get("machine")) / float(me.get("max_machine"))) < 0.3:
		# Perderia: levanta os dois e recomeça, sem tela de derrota.
		panel.say("Ele levou essa. Vida cheia, de novo!", 4.0)
		Sfx.play(self, &"slow_out", -6.0)
		_start_duel()


func _start_duel() -> void:
	for f: Object in referee.get("fighters"):
		f.set("rider", f.get("max_rider"))
		f.set("machine", f.get("max_machine"))
	_park_foe()
	_foe_wait = 1.2


# --- O que o piloto fez --------------------------------------------------------------------------

func _watch(delta: float) -> void:
	var sim: BikeSim = bike.get("sim")
	var me: Object = referee.get("fighters")[0]
	if sim.speed > FAST:
		course.report(&"fast")
	if sim.speed > BRAKED_FROM:
		_was_fast = true
	elif sim.speed < BRAKED_TO and _was_fast:
		_was_fast = false
		course.report(&"stopped")
	if sim.direction != _heading_from:
		_heading_from = sim.direction
		if sim.slide > 0.5:
			course.report(&"spun")
		elif course.step().on == &"spun":
			panel.say("Virou, mas sem derrapar. Venha mais rápido e segure o freio junto.")
	var held: StringName = me.call("held")
	if held != _held:
		_held = held
		course.report(&"swap")
	if float(me.get("plate")) > 0.9:
		course.report(&"plate")
	if (bike.get("sword") as SwordState).phase == SwordState.Phase.SPIN:
		course.report(&"spin", delta)
	if bool(me.get("flaming")):
		course.report(&"flame", delta)
	var tube: BazookaState = bike.get("bazooka")
	var rockets := tube.reserve + int(tube.loaded)
	if rockets > _rockets:
		course.report(&"crate")
	_rockets = rockets
	if (bike.get("lance_state") as LanceState).thrust_time >= 0.0:
		_thrust_at = referee.get("clock")


func _saw_strike(attacker: int, defender: int, result: EncounterResolver.Result, _point: Vector3) -> void:
	var how := result.attacker.outcome
	if defender == 0 and how in [EncounterResolver.Outcome.PARRIED, EncounterResolver.Outcome.PERFECT_PARRY]:
		course.report(&"parry")
	if attacker != 0 or how in [EncounterResolver.Outcome.NONE, EncounterResolver.Outcome.PARRIED, EncounterResolver.Outcome.PERFECT_PARRY]:
		return
	var step := course.step()
	if how == EncounterResolver.Outcome.SHAFT:
		if step.on in [&"lance_hit", &"helmet_hit", &"thrust_hit"]:
			panel.say("Pegou com o cabo. É a PONTA que machuca: passe um pouco mais longe dele.")
		return
	if step.on == &"helmet_hit" and how != EncounterResolver.Outcome.CRIT:
		panel.say("Acertou, mas não no capacete. Mire mais alto.")
	elif step.on == &"thrust_hit" and float(referee.get("clock")) - _thrust_at > THRUST_GRACE:
		panel.say("Esse foi com a lança parada. Tente com um toque rápido.")
	course.report(&"lance_hit")
	if how == EncounterResolver.Outcome.CRIT:
		course.report(&"helmet_hit")
	if float(referee.get("clock")) - _thrust_at <= THRUST_GRACE:
		course.report(&"thrust_hit")


# --- O rival -------------------------------------------------------------------------------------

## Fora de cena: ninguém o vê, o árbitro o ignora.
func _park_foe() -> void:
	if (rivals[0].get("eliminated") as bool):
		_replace_foe()
	var f: Object = referee.get("fighters")[1]
	f.set("down", true)
	f.get("node").set("visible", false)
	f.get("node").set("process_mode", Node.PROCESS_MODE_DISABLED)


## Derrubado no duelo e o piloto voltou um passo: entra outro no lugar.
func _replace_foe() -> void:
	var old := rivals[0]
	bullet_fx.shooters.erase(old)
	spawn_rival(0.0, 0.0, 1, RivalModel.PALETTES[0], 7, 1)
	rivals[0].call("arm_gun", 5.0)
	(rivals[0].get("brain") as RivalBrain).gun.owned = false
	bullet_fx.shooters.append(rivals[0])
	old.queue_free()


func _drive_foe(delta: float) -> void:
	if foe_kind == &"" or course.cheer > 0.0:
		return
	var f: Object = referee.get("fighters")[1]
	var node: Node3D = f.get("node")
	var p: BikeSim = bike.get("sim")
	if f.get("down"):
		if node.get("eliminated"):
			return
		_foe_wait -= delta
		if _foe_wait <= 0.0:
			_bring_foe()
		return
	var fs: BikeSim = f.get("sim")
	var half := track.length() * 0.5
	var ahead := wrapf(fs.s - p.s, -half, half) * p.direction
	if foe_kind != &"duelo" and (ahead < -FOE_BEHIND or ahead > FOE_AHEAD + 40.0):
		_foe_wait -= delta
		if _foe_wait <= 0.0:
			_bring_foe()
	else:
		_foe_wait = 0.5


## O rival surge à frente do piloto, vindo de encontro a ele.
func _bring_foe() -> void:
	var f: Object = referee.get("fighters")[1]
	var node: Node3D = f.get("node")
	var p: BikeSim = bike.get("sim")
	var fs: BikeSim = f.get("sim")
	fs.s = track.wrap_s(p.s + FOE_AHEAD * p.direction)
	fs.x = clampf(p.x + 1.5 * p.direction, -8.0, 6.0)
	fs.direction = -p.direction
	fs.heading = 0.0
	fs.steering = 0.0
	fs.lean = 0.0
	fs.slide = 0.0
	fs.mode = BikeSim.Mode.TRACK
	fs.speed = 18.0
	f.set("down", false)
	node.set("process_mode", Node.PROCESS_MODE_INHERIT)
	node.set("visible", true)
	(f.get("lance") as LanceState).rearm()
	_train_foe(node.get("brain"))
	WarpFx.arrive(self, fs.world_position())
	Sfx.play_at(self, &"warp", fs.world_position(), -8.0)


func _train_foe(brain: RivalBrain) -> void:
	brain.weights = {&"lanca": {RivalBrain.Plan.CHEST: 1.0}, &"duelo": {RivalBrain.Plan.CHEST: 0.5, RivalBrain.Plan.SHIELD: 0.15, RivalBrain.Plan.NONE: 0.35}}.get(
			foe_kind, {RivalBrain.Plan.NONE: 1.0})
	brain.decided = true  # esquece o encontro de antes
	brain._reset_encounter()
	brain.lance_down = false
	brain.shield_up = false
	brain.read_chance = 0.1 if foe_kind == &"duelo" else 0.0
	brain.feint_chance = 0.0
	brain.line_error = 0.15 if foe_kind == &"duelo" else 0.0
	brain.cruise_ratio = 0.7 if foe_kind == &"duelo" else (0.2 if course.step().on == &"thrust_hit" else 0.45)
	brain.gun.owned = foe_kind == &"tiro"
	if foe_kind == &"duelo":
		var f: Object = referee.get("fighters")[1]
		f.set("unseat_scale", 1.0)
		f.set("dmg_in", 1.4)
		f.set("dmg_out", 0.7)


# --- Portões, esfera -----------------------------------------------------------------------------

func _step_gates() -> void:
	var p: BikeSim = bike.get("sim")
	var half := track.length() * 0.5
	if course.cheer > 0.0:
		return
	while _gates.size() < 2:
		var from: float = _gates[-1].s if not _gates.is_empty() else track.wrap_s(p.s + 25.0 * p.direction)
		_add_gate(track.wrap_s(from + GATE_GAP * p.direction))
	var g: Dictionary = _gates[0]
	var ahead := wrapf(float(g.s) - p.s, -half, half) * p.direction
	if absf(ahead) > GATE_GAP * 2.6:
		_clear_gates()  # deu meia-volta: a fila recomeça à frente dele
		return
	if ahead > 0.0:
		return
	if absf(p.x - float(g.x)) < GATE_HALF:
		course.report(&"gate")
		ImpactFx.light_flash(self, (g.node as Node3D).global_position + Vector3.UP, GREEN, 5.0, 9.0, 0.2)
	else:
		panel.say("Passou por fora. O próximo já está à frente.")
	(g.node as Node3D).queue_free()
	_gates.remove_at(0)


func _add_gate(s: float) -> void:
	_gate_side = -_gate_side
	var x := _gate_side * 3.6 - 1.5
	var node := Node3D.new()
	add_child(node)
	var glow := LowPoly.material(GREEN, 0.0, 2.5)
	for k: float in [-GATE_HALF, GATE_HALF]:
		LowPoly.part(node, LowPoly.box(Vector3(k, 1.6, 0), Vector3(0.22, 3.2, 0.22)), glow)
	LowPoly.part(node, LowPoly.box(Vector3(0, 3.2, 0), Vector3(GATE_HALF * 2.0 + 0.22, 0.22, 0.22)), glow)
	node.global_transform = Transform3D(Basis.looking_at(track.tangent(s), Vector3.UP), track.to_world(s, x))
	_gates.append({"node": node, "s": s, "x": x})


func _clear_gates() -> void:
	for g in _gates:
		(g.node as Node3D).queue_free()
	_gates.clear()


## A esfera fica logo à frente e só o piloto a pega.
func _step_orb() -> void:
	var p: BikeSim = bike.get("sim")
	var half := track.length() * 0.5
	if course.cheer > 0.0:
		return
	if orb != null:
		var ahead := wrapf(_orb_s - p.s, -half, half) * p.direction
		if (p.pose() * Vector3(0, 1.0, 0)).distance_to(orb.global_position) < rules.orb_pickup_radius:
			Sfx.play_at(self, &"pickup", orb.global_position, -4.0)
			_drop_orb()
			referee.call("grant_boost", 0)
			course.report(&"boost")
			return
		if ahead > -6.0 and ahead < 130.0:
			return
		_drop_orb()
	_orb_s = track.wrap_s(p.s + 85.0 * p.direction)
	_orb_x = _orb_rng.randf_range(-6.0, 4.0)
	orb = BoostOrb.new()
	add_child(orb)
	orb.global_position = track.to_world(_orb_s, _orb_x) + Vector3.UP * 1.3


func _drop_orb() -> void:
	if orb != null:
		orb.queue_free()
		orb = null


func _end() -> void:
	foe_kind = &""
	_park_foe()
	controller.call("release_mouse")
	panel.show_end()
