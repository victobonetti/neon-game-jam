class_name RiderOutside
extends Node3D
## O jogador visto de fora (ADR-95): a moto e o piloto inteiros, com a mesma escultura dos rivais e as armas
## na mão. Só desenha: quem decide tudo é a moto (`bike.gd`), que o cria na primeira vez em que a terceira
## pessoa é usada.

const RivalModel := preload("res://src/characters/rival_model.gd")
const ShieldAura := preload("res://src/fx/shield_aura.gd")
## As cores do guidão e das mangas da primeira pessoa.
const PALETTE := {"frame": MechBike.Frame.LEAO, "white": Color(0.9, 0.85, 0.72), "blue": Color(0.62, 0.05, 0.08), "navy": Color(0.2, 0.05, 0.07), "gold": Color(0.88, 0.7, 0.25)}

var bike: Node3D
var model: Node3D
var arms: HeldArms
var thrown := false
var _boost_aura: Node3D
var _weapons: Array = []
var _reach := 0.0  ## 0 a 1: virado para o alvo, com a câmera solta (ADR-185)
var _twist := 0.0
const TWIST_MAX := 1.7  ## rad que o corpo vira sobre o banco; o resto é do braço


func setup(p_bike: Node3D, palette: Dictionary) -> void:
	bike = p_bike
	model = RivalModel.new()
	model.set("palette", palette)
	model.set("sim", bike.get("sim"))
	add_child(model)
	model.call("share", bike.get("_cockpit").rig, bike.get("ride"))
	_boost_aura = ShieldAura.new()
	_boost_aura.set("tint", Color(1.0, 0.7, 0.2))
	_boost_aura.set("shell_alpha", 0.12)
	_boost_aura.scale = Vector3(1.15, 1.1, 1.25)
	add_child(_boost_aura)
	_arm()


func _arm() -> void:
	if arms != null:
		for node: Variant in arms.swords.values() + arms.heavies.values() + [arms.holo]:
			if is_instance_valid(node):
				(node as Node).queue_free()
	_weapons = (bike.get("loadout") as Loadout).order().duplicate()
	arms = HeldArms.new(self, model, _weapons, Callable(bike, "rules_of"), (model.get("palette").blue as Color).lightened(0.12))


## Copia o estado da moto. `aim`: ponto do mundo para onde se mira.
func follow(aim: Vector3) -> void:
	if thrown:
		return
	var loadout: Loadout = bike.get("loadout")
	if loadout.order() != _weapons:
		_arm()
	var sim: BikeSim = bike.get("sim")
	# Moto e piloto viram juntos, como uma peça só (ADR-184): nada se torce.
	basis = Basis(Vector3.UP, -sim.nose) if sim.hover else Basis.IDENTITY
	var hand := bike.global_transform * LanceState.HAND
	var to: Vector3 = bike.global_basis.inverse() * (aim - hand)
	if sim.free_hull or _reach > 0.0:
		to = _twist_to(to, sim)
	var lance: LanceState = bike.get("lance_state")
	model.call("show_lance", lance, bike.call("rules_of", WeaponCatalog.LANCE), sim.speed / sim.stats.max_speed)
	arms.guard = bike.get("guard")
	arms.pace = sim.speed
	arms.feed((bike.get("flash") as FlashState).ammo > 0 or (bike.get("flash") as FlashState).armed(), bike.get("crossbow"), (bike.get("drone") as DroneState).charges > 0)
	arms.swing_at(1.0 - float(bike.get("_toss")))
	arms.show(loadout.active, bike.get("sword"), bike.get("shotgun"), bike.get("boosting"), to)
	model.call("look_toward", aim)
	_boost_aura.call("set_active", bike.get("boosting"))
	if sim.dodge > 0.0:
		model.call("flash", Color.WHITE, 1.3)  # a esquiva acende o corpo todo (ADR-182)


## Câmera solta (ADR-185): a moto não vira para o golpe, quem vira é o piloto, com as pernas presas no banco. Fora do
## ataque ele pilota de frente, com a arma pronta. Devolve a mira em relação ao peito.
func _twist_to(to: Vector3, sim: BikeSim) -> Vector3:
	var dt := get_physics_process_delta_time()
	var ranged := not (bike.get("loadout") as Loadout).holding_primary()
	_reach = move_toward(_reach, 1.0 if sim.free_hull and sim.attacking() else 0.0, dt * (9.0 if sim.attacking() else 3.0))
	var yaw := wrapf(atan2(-to.x, -to.z) + sim.nose, -PI, PI)
	var full := split(yaw, _twist, ranged)
	_twist = lerpf(_twist, full.x * smoothstep(0.0, 1.0, _reach), 1.0 - exp(-22.0 * dt))
	model.set("twist", _twist)
	var rest := (full.x + full.y) * smoothstep(0.0, 1.0, _reach) - _twist
	return Basis(Vector3.UP, rest) * Vector3(0.0, to.y, -Vector2(to.x, to.z).length())


## Reparte a virada de `yaw` (rad, + = esquerda) entre o corpo (x) e o braço (y). O braço da arma é o esquerdo: abre
## muito para fora e pouco por cima do peito, então o que fica atrás à direita sai pela esquerda. `now`: virado agora.
static func split(yaw: float, now: float, ranged: bool) -> Vector2:
	if ranged and yaw < (-2.35 if now > 0.3 else -2.55):
		yaw += TAU
	var body := clampf(yaw * (0.75 if ranged and yaw > 0.0 else 1.0), -TWIST_MAX, TWIST_MAX)
	return Vector2(body, yaw - body if ranged else 0.0)


## O piloto é arrancado da moto. Devolve o corpo voando.
func throw_rider(push: Vector3, track: RingTrack) -> Node3D:
	thrown = true
	arms.hide()
	_boost_aura.call("set_active", false)
	var body: Node3D = model.call("detach_rider")
	if body == null:
		return null
	var flip := global_basis.x * (4.0 + 3.0 * clampf(push.length() / 15.0, 0.0, 1.0))
	var fly := RiderTumble.throw(body, bike.get_parent(), track, push, flip)
	fly.lifetime = 0.0
	return fly
