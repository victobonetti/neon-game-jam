class_name RiderOutside
extends Node3D
## O jogador visto de fora (ADR-95): a moto e o piloto inteiros, com a mesma escultura dos rivais e as armas
## na mão. Só desenha: quem decide tudo é a moto (`bike.gd`), que o cria na primeira vez em que a terceira
## pessoa é usada.

const RivalModel := preload("res://src/characters/rival_model.gd")
const ShieldAura := preload("res://src/fx/shield_aura.gd")
## As cores do guidão e das mangas da primeira pessoa.
const PALETTE := {"white": Color(0.9, 0.85, 0.72), "blue": Color(0.62, 0.05, 0.08), "navy": Color(0.2, 0.05, 0.07), "gold": Color(0.88, 0.7, 0.25)}

var bike: Node3D
var model: Node3D
var arms: HeldArms
var thrown := false
var _boost_aura: Node3D
var _weapons: Array = []


func setup(p_bike: Node3D, palette: Dictionary) -> void:
	bike = p_bike
	model = RivalModel.new()
	model.set("palette", palette)
	model.set("sim", bike.get("sim"))
	add_child(model)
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
	var drift := sim.drift_yaw()
	transform = drifted(drift, float(bike.get("_visual_lean")) + sim.wobble_angle())
	var lance: LanceState = bike.get("lance_state")
	model.call("show_lance", lance, bike.call("rules_of", WeaponCatalog.LANCE), sim.speed / sim.stats.max_speed)
	aim_lance(model, basis)
	var hand := bike.global_transform * LanceState.HAND
	arms.guard = bike.get("guard")
	arms.pace = sim.speed
	arms.feed((bike.get("flash") as FlashState).ammo > 0 or (bike.get("flash") as FlashState).armed(), bike.get("crossbow"), (bike.get("drone") as DroneState).charges > 0)
	arms.swing_at(1.0 - float(bike.get("_toss")))
	arms.show(loadout.active, bike.get("sword"), bike.get("shotgun"), bike.get("boosting"), global_basis.inverse() * (aim - hand))
	model.call("look_toward", aim)
	_boost_aura.call("set_active", bike.get("boosting"))


## Traseira para fora (ADR-122): o corpo gira em volta do chão, não do eixo já deitado, e perto da roda da
## frente: é a de trás que escapa.
static func drifted(angle: float, lean: float) -> Transform3D:
	if absf(angle) < 0.001:
		return Transform3D.IDENTITY
	var tilt := Basis(Vector3.FORWARD, lean)
	var turn := tilt.inverse() * Basis(Vector3.UP, -angle) * tilt
	var pivot := Vector3(0.0, 0.0, -0.4)
	return Transform3D(turn, pivot - turn * pivot)


## A lança continua apontando para onde ela fere, não para onde a moto virou.
static func aim_lance(on: Node3D, body: Basis) -> void:
	var lance: Node3D = on.get("lance_pivot")
	if lance != null:
		lance.basis = body.inverse() * lance.basis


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
