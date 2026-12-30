extends "res://src/core/map_session.gd"
## Sandbox (ADR-66, ADR-150, ADR-165): qualquer mapa, a começar pelo do tutorial, com todas as armas do catálogo, motos que não atacam, bonecos parados
## para testar golpes (ADR-153), todos renascem,
## jogador invulnerável e munição sem fim. U abre os aprimoramentos: qualquer um, quantos quiser.

const TreinoArena := preload("res://src/tracks/treino_arena.gd")
const PATH := "res://src/core/sandbox_session.tscn"

const REVIVE_DELAY := 4.0  ## s de jogo com a moto caída antes de voltar
const DOLL_DELAY := 1.5  ## o mesmo para um boneco parado
## Bonecos parados: [m à frente da largada, x]. Três lado a lado, um sozinho e dois em fila; o meio da pista fica livre.
const DOLLS := [[90.0, -8.0], [90.0, -4.0], [90.0, 4.0], [170.0, -3.5], [280.0, 4.0], [286.0, 4.0]]
## Na LINHA ZERO: três lado a lado, dois em fila, um sozinho e um no trilho, para o trem.
const METRO_DOLLS := [[82.0, -4.4], [82.0, -1.8], [82.0, 4.2], [133.0, 2.5], [160.0, -3.0], [213.0, 3.6], [219.0, 3.6]]

var run := SandboxRun.new()
var panel: SandboxPanel
var _down_time: Array[float] = []
var _movers := 0  ## quantos dos `rivals` andam; os outros são bonecos parados
var _start_s := 0.0
var _way := 1
var _open_button: Button
var _camera_button: Button


func _ready() -> void:
	var weapons: Array[StringName] = []
	for id: StringName in WeaponCatalog.DATA:
		weapons.append(id)
	player_weapons = weapons
	run.weapons = weapons
	run.skill = SkillCatalog.chosen
	run.bike = BikeCatalog.chosen
	arena_fire_rival = -1
	super()
	referee.set("endless", true)
	for i in rivals.size():
		_down_time.append(0.0)
		if i < _movers:
			_make_dummy(i + 1)
	var label := Label.new()
	label.text = "SANDBOX  •  invulnerável, munição infinita"
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 24.0
	ui.add_child(label)
	_open_button = MenuPage.button("", 150.0, open_panel)
	_open_button.focus_mode = Control.FOCUS_NONE
	_open_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_open_button.offset_left = -75.0
	_open_button.offset_right = 75.0
	_open_button.offset_top = 40.0
	_open_button.offset_bottom = 66.0 if MobileMode.active() else 60.0
	ui.add_child(_open_button)
	_camera_button = MenuPage.button("", 150.0, toggle_camera)
	_camera_button.focus_mode = Control.FOCUS_NONE
	_camera_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_camera_button.offset_left = -75.0
	_camera_button.offset_right = 75.0
	_camera_button.offset_top = _open_button.offset_bottom + 3.0
	_camera_button.offset_bottom = _camera_button.offset_top + (26.0 if MobileMode.active() else 20.0)
	ui.add_child(_camera_button)
	_show_camera()
	referee.connect("perk_fired", func(id: StringName, point: Vector3) -> void:
		if id == &"colapso":
			_collapse_fx(point))
	use_upgrades(SandboxRun.kept)
	wear_bike(run.bike)
	setup_map()


func _spawn_rivals() -> void:
	super()
	_movers = rivals.size()
	_start_s = (bike.get("sim") as BikeSim).s
	for k in dolls().size():
		_stand_doll(k)
	for i in rivals.size():
		_team(i + 1)


## Todos do mesmo lado: as motos não batem nos bonecos nem brigam entre si.
func _team(index: int) -> void:
	referee.get("fighters")[index].set("side", 1)


## O boneco `k` no lugar dele, de frente para quem sai da largada.
func _stand_doll(k: int, slot: int = -1) -> void:
	var way := (bike.get("sim") as BikeSim).direction if slot < 0 else _way
	_way = way
	spawn_rival(track.wrap_s(_start_s + float(dolls()[k][0]) * way), dolls()[k][1], -way, RivalModel.PALETTES[0], 91 + k, slot, &"boneco")


func map_id() -> StringName:
	return SandboxRun.map


static func dolls_of(map: StringName) -> Array:
	return METRO_DOLLS if map == &"metro" else DOLLS


func dolls() -> Array:
	return dolls_of(SandboxRun.map)


func _make_arena() -> Node3D:
	return TreinoArena.new() if map_id() == &"treino" else super()


func _build_environment() -> void:
	if map_id() != &"treino":
		super()
		return
	TreinoArena.make_environment(self)
	add_child(RenderQuality.new())


## O vento e o gelo da Serra não mexem com os bonecos parados.
func weather_fighters() -> Array:
	return (referee.get("fighters") as Array).slice(0, 1 + _movers)


func _unhandled_input(event: InputEvent) -> void:
	if SandboxPanel.opens(event):
		open_panel()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_C:
		toggle_camera()
	else:
		super(event)


## Prende ou solta a moto da câmera (ADR-185). Solta, só faz sentido de fora.
func toggle_camera() -> void:
	SandboxRun.free_camera = not SandboxRun.free_camera
	if SandboxRun.free_camera and not ViewMode.third:
		ViewMode.toggle()
	_show_camera()


func _show_camera() -> void:
	(bike.get("sim") as BikeSim).free_hull = SandboxRun.free_camera
	_camera_button.text = "CÂMERA SOLTA: %s%s" % ["SIM" if SandboxRun.free_camera else "NÃO", "" if MobileMode.active() else "  (C)"]


func open_panel() -> void:
	if is_instance_valid(panel) or SettingsPanel.is_open(get_tree()):
		return
	panel = SandboxPanel.new(run, SandboxRun.map)
	panel.map_picked.connect(_change_map)
	panel.closed.connect(use_upgrades)
	ui.add_child(panel)


## Outro mapa: a cena recomeça nele, com os mesmos aprimoramentos.
func _change_map(id: StringName) -> void:
	SandboxRun.map = id
	MatchLoader.go(get_tree(), PATH, SandboxRun.map)


## Põe em jogo só as melhorias `ids`; o que estava ligado antes sai por inteiro.
func use_upgrades(ids: Array) -> void:
	run.set_taken(ids)
	SandboxRun.kept = run.taken.duplicate()
	bike.set("perks", run.perks())
	bike.call("set_stats", run.bike_stats(BIKE_STATS))
	bike.call("build_weapon_rules", run.weapon_mods)
	bike.call("refill_ammo")
	run.apply_to_fighter(referee.get("fighters")[0])
	_open_button.text = "APRIMORAMENTOS: %d%s" % [run.taken.size(), "" if MobileMode.active() else "  (U)"]


func _physics_process(delta: float) -> void:
	super(delta)
	if referee == null:
		return
	_update_weather(delta)
	_protect_player()
	var fighters: Array = referee.get("fighters")
	for i in rivals.size():
		if not fighters[i + 1].get("down"):
			continue
		_down_time[i] += delta
		if _down_time[i] >= (REVIVE_DELAY if i < _movers else DOLL_DELAY):
			_down_time[i] = 0.0
			_revive(i + 1)


## Todo tick: o árbitro roda depois, então o que ele aplicar neste passo não machuca. O muro tira
## vida da moto direto, por isso repete.
func _protect_player() -> void:
	var me: Object = referee.get("fighters")[0]
	me.set("dmg_in", 0.0)
	me.set("assist_unseat", 0.0)
	me.set("rider", me.get("max_rider"))
	me.set("machine", me.get("max_machine"))
	me.set("fuel", 1.0)
	referee.set("energy", 1.0)
	(bike.get("bazooka") as BazookaState).reserve = rules.bazooka_reserve_max
	(bike.get("machine_gun") as MachineGunState).reserve = rules.mg_reserve_max
	(bike.get("nuke") as NukeState).charges = maxi(1, (bike.get("nuke") as NukeState).charges)
	(bike.get("drone") as DroneState).charges = maxi(1, (bike.get("drone") as DroneState).charges)
	(referee.call("gadgets") as Gadgets).spent.erase(0)  # antimatéria à vontade
	var lance := bike.get("lance_state") as LanceState
	if lance.broken:
		lance.rearm()


## Boneco: vem de frente sem baixar a lança nem aparar, e só olha para o jogador.
func _make_dummy(index: int) -> void:
	var node: Node3D = referee.get("fighters")[index].get("node")
	var brain: RivalBrain = node.get("brain")
	brain.weights = {RivalBrain.Plan.NONE: 1.0}
	brain.plan = RivalBrain.Plan.NONE
	brain.read_chance = 0.0
	brain.feint_chance = 0.0
	brain.line_error = 0.0
	brain.cruise_ratio = 0.55
	node.set("target_chooser", func() -> Array: return [bike.get("sim"), bike.get("lance_state")])


## Quem caiu volta: a moto do outro lado do anel, vindo de frente; o boneco, no lugar dele.
func _revive(index: int) -> void:
	var old := rivals[index - 1]
	if index > _movers:
		_stand_doll(index - 1 - _movers, index)
		_team(index)
		old.queue_free()
		return
	var p := bike.get("sim") as BikeSim
	var s := track.wrap_s(p.s + track.length() * (0.4 + 0.1 * index))
	var palette: Dictionary = RivalModel.PALETTES[(index - 1) % RivalModel.PALETTES.size()]
	spawn_rival(s, clampf(-3.0 + 3.0 * (index - 1), -4.0, 4.0), -p.direction, palette, 7 + index * 13, index)
	_make_dummy(index)
	_team(index)
	old.queue_free()
