extends "res://src/core/joust_session.gd"
## Sandbox de armas (ADR-66): o anel do primeiro mapa com todas as armas do catálogo, bonecos
## que não atacam e renascem, jogador invulnerável e munição sem fim. Esc volta ao menu.

const REVIVE_DELAY := 4.0  ## s de jogo com o boneco caído antes de voltar

var _down_time: Array[float] = []


func _ready() -> void:
	var weapons: Array[StringName] = []
	for id: StringName in WeaponCatalog.DATA:
		weapons.append(id)
	player_weapons = weapons
	arena_fire_rival = -1
	super()
	referee.set("endless", true)
	for i in rivals.size():
		_make_dummy(i + 1)
		_down_time.append(0.0)
	var label := Label.new()
	label.text = "SANDBOX  •  invulnerável, munição infinita  •  Esc: menu"
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 24.0
	ui.add_child(label)


func _physics_process(delta: float) -> void:
	super(delta)
	if referee == null:
		return
	_protect_player()
	var fighters: Array = referee.get("fighters")
	for i in rivals.size():
		if not fighters[i + 1].get("down"):
			continue
		_down_time[i] += delta
		if _down_time[i] >= REVIVE_DELAY:
			_down_time[i] = 0.0
			_revive(i + 1)


## Todo tick: o árbitro roda depois, então o que ele aplicar neste passo não machuca. O muro tira
## vida da moto direto e o celular (ADR-57) reescreve os `assist_*`, por isso repete.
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


## O boneco caído volta do outro lado do anel, vindo de frente.
func _revive(index: int) -> void:
	var old := rivals[index - 1]
	var p := bike.get("sim") as BikeSim
	var s := track.wrap_s(p.s + track.length() * (0.4 + 0.1 * index))
	var palette: Dictionary = RivalModel.PALETTES[(index - 1) % RivalModel.PALETTES.size()]
	spawn_rival(s, -3.0 + 3.0 * (index - 1), -p.direction, palette, 7 + index * 13, index)
	_make_dummy(index)
	old.queue_free()
