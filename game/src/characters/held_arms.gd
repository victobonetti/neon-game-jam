class_name HeldArms
extends RefCounted
## As armas na mão de um piloto visto de fora: os outros jogadores (RemoteBike, ADR-76) e o próprio jogador
## na terceira pessoa (RiderOutside, ADR-95). Lâminas são filhas da moto; as de tiro, do corpo do piloto.

const SwordModel := preload("res://src/weapons/sword_model.gd")
const BatModel := preload("res://src/weapons/bat_model.gd")
const VoidAxeModel := preload("res://src/weapons/void_axe_model.gd")
const MachineGunModel := preload("res://src/weapons/machine_gun_model.gd")
const BazookaModel := preload("res://src/weapons/bazooka_model.gd")
const GunModel := preload("res://src/weapons/gun_model.gd")

## O braço de cada arma de tiro (ADR-110): quanto estica a partir do ombro e quanto a mão sai da linha dele.
const AIM := {
	WeaponCatalog.GUN: [0.55, Vector3(0.02, -0.02, 0.0)],
	WeaponCatalog.SHOTGUN: [0.44, Vector3(-0.02, -0.1, 0.0)],
	WeaponCatalog.MACHINE_GUN: [0.36, Vector3(-0.1, -0.2, 0.0)],
	WeaponCatalog.SHIELD: [0.5, Vector3(0.04, -0.06, 0.0)],
	WeaponCatalog.BAZOOKA: [0.34, Vector3(-0.08, 0.0, 0.0)],
	WeaponCatalog.CROSSBOW: [0.42, Vector3(-0.04, -0.1, 0.0)],
	WeaponCatalog.FLASH: [0.4, Vector3(-0.04, -0.04, 0.0)],
}
const NUKE_HAND := Vector3(-0.16, 1.2, -0.5)

var model: Node3D  ## RivalModel
var _host: Node3D
var _kick := {}  ## arma → coice que falta (0 a 1)
var _led := false  ## `_toss` vem de fora
var _toss := 1.0  ## 0 a 1: o arremesso da granada, visto de fora (ADR-159)
var swords := {}  ## arma → modelo
var heavies := {}
var _rules_of: Callable
var guard: ShieldState  ## de quem segura: abre o painel (ADR-136)
var pace := 0.0  ## m/s da moto
var holo: HoloShield
var _xb_anim := CrossbowAnim.new()
var _xb_now := [0.0, 1.0]  ## carga e rearme da besta


func _init(host: Node3D, p_model: Node3D, weapons: Array, rules_of: Callable, cloth: Color) -> void:
	model = p_model
	_host = host
	_rules_of = rules_of
	for id: StringName in [WeaponCatalog.SWORD, WeaponCatalog.BAT, WeaponCatalog.AXE]:
		if not weapons.has(id):
			continue
		var blade: Node3D = SwordModel.new() if id == WeaponCatalog.SWORD else (BatModel.new() if id == WeaponCatalog.BAT else VoidAxeModel.new())
		blade.set("length", (rules_of.call(id) as JoustRules).sword_length)
		if id == WeaponCatalog.AXE:
			blade.set("grow", (rules_of.call(id) as JoustRules).sword_reach_out / float(WeaponStats.TABLE[id].sword_reach_out))
		blade.visible = false
		host.add_child(blade)
		swords[id] = blade
	var body: Node3D = model.get("_rider_body")
	for id: StringName in [WeaponCatalog.MACHINE_GUN, WeaponCatalog.BAZOOKA, WeaponCatalog.SHOTGUN, WeaponCatalog.NUKE, WeaponCatalog.SHIELD, WeaponCatalog.FLASH, WeaponCatalog.CROSSBOW, WeaponCatalog.DRONE]:
		if not weapons.has(id):
			continue
		var gun: Node3D
		match id:
			WeaponCatalog.MACHINE_GUN:
				gun = MachineGunModel.new()
			WeaponCatalog.BAZOOKA:
				gun = BazookaModel.new()
			WeaponCatalog.SHOTGUN:
				gun = ShotgunModel.new()
				gun.set("cloth", cloth)
			WeaponCatalog.SHIELD:
				gun = KnuckleModel.new()
				holo = HoloShield.new()
				host.add_child(holo)
			WeaponCatalog.FLASH:
				gun = FlashModel.new()
				gun.set("kind", (rules_of.call(id) as JoustRules).flash_rest)
			WeaponCatalog.CROSSBOW:
				gun = CrossbowModel.new()
			WeaponCatalog.DRONE:
				gun = DroneHandModel.new()
				gun.set("parts", (rules_of.call(id) as JoustRules).drone_parts)
			_:
				gun = NukeBoxModel.new()
		gun.scale = Vector3.ONE * (1.0 if id == WeaponCatalog.BAZOOKA else 1.25)
		gun.visible = false
		body.add_child(gun)
		heavies[id] = gun


## Mostra a arma `weapon` na mão. `aim`: para onde aponta, no espaço da moto (com o corpo virado, no do peito).
func show(weapon: StringName, sword: SwordState, shotgun: ShotgunState, boosting: bool, aim: Vector3) -> void:
	var turned := RiderBody.twist_frame(model.get("twist"))
	model.call("show_torch", false, false)
	model.call("show_gun", weapon == WeaponCatalog.GUN and not boosting, aim)
	var pivot: Variant = model.get("lance_pivot")
	if is_instance_valid(pivot):
		(pivot as Node3D).visible = weapon == WeaponCatalog.LANCE and not boosting
	for id: StringName in swords:
		var blade: Node3D = swords[id]
		blade.visible = weapon == id and not boosting
		if not blade.visible:
			continue
		var at := sword.blade(_rules_of.call(id))
		blade.call("pose", at[0], at[1])
		blade.transform = turned * blade.transform
		model.call("hold", blade.transform, 1.0, SwordState.elbow(_rules_of.call(id)))
		blade.set("charge", sword.swing_charge if sword.is_swinging() else sword.charge)
		blade.set("swinging", sword.phase in [SwordState.Phase.WINDUP, SwordState.Phase.ACTIVE, SwordState.Phase.SPIN])
		blade.set("scraping", sword.scraping)
	if holo != null:
		holo.show_state(guard if weapon == WeaponCatalog.SHIELD and not boosting else null, _rules_of.call(WeaponCatalog.SHIELD), pace, _host.get_process_delta_time())
		if holo.visible:
			holo.transform = turned
			aim = Vector3(0.0, 0.05, -1.0)  # soca para a frente
	for id: StringName in heavies:
		if not is_instance_valid(heavies[id]):
			continue
		var gun: Node3D = heavies[id]
		gun.visible = weapon == id and not boosting
		if gun.visible and aim.length() > 0.1:
			var size := gun.scale
			_kick[id] = move_toward(_kick.get(id, 0.0), 0.0, _host.get_process_delta_time() * 5.0)
			gun.transform = turned * aimed(aim, id, _kick[id])
			gun.basis = gun.basis.scaled(size)
			if id == WeaponCatalog.FLASH:
				if not _led:
					_toss = minf(1.0, _toss + _host.get_process_delta_time() / FlashAnim.TIME)
				gun.position += FlashAnim.outside(_toss)
			if id == WeaponCatalog.SHIELD and guard != null:
				gun.set("lit", 0.0 if guard.away else guard.reserve)
			model.call("hold", gun.transform, size.x, Vector3(-0.55, -0.8, 0.25))
			if id == WeaponCatalog.CROSSBOW:
				_draw_string(gun, size.x)
			if id == WeaponCatalog.SHOTGUN and shotgun.reload_left > 0.0:
				_juggle(gun, shotgun.reload_progress(_rules_of.call(id)))


## A arma no fim do braço que aponta para `aim`, com o coice subindo pelo ombro.
static func aimed(aim: Vector3, id: StringName, kick := 0.0) -> Transform3D:
	var dir := aim.normalized()
	if id == WeaponCatalog.NUKE or id == WeaponCatalog.DRONE:
		return Transform3D(Basis(Vector3.RIGHT, 0.35), NUKE_HAND)
	var arm: Array = AIM.get(id, AIM[WeaponCatalog.GUN])
	var side := dir.cross(Vector3.UP)
	var up := kick * kick
	if side.length() > 0.01:
		dir = dir.rotated(side.normalized(), 0.22 * up)
	return Transform3D(Basis.looking_at(dir, Vector3.UP if side.length() > 0.01 else Vector3.BACK), RiderBody.aim_hand(dir, float(arm[0]) - 0.08 * up, arm[1]))


## A segunda mão estica a corda e traz o virote (ADR-143).
func _draw_string(gun: Node3D, size: float) -> void:
	var hand := _xb_anim.step(_host.get_process_delta_time(), _xb_now[0], _xb_now[1], gun.transform, size)
	gun.set("pull", CrossbowAnim.pull(_xb_now[0]))
	gun.set("armed", _xb_now[1] >= CrossbowAnim.PUSHED)
	gun.set("carried", hand.bolt)
	model.call("reach_right", hand.xf, hand.blend)


## O malabarismo visto de fora: a escopeta voa por cima da cabeça dele, girando.
func _juggle(gun: Node3D, p: float) -> void:
	var u := clampf((p - ShotgunAnim.TOSS) / (ShotgunAnim.BACK - ShotgunAnim.TOSS), 0.0, 1.0)
	var turn := Basis(Vector3.RIGHT, TAU * 3.0 * u)
	var center := gun.transform * ShotgunAnim.MASS + Vector3.UP * 4.0 * 1.1 * u * (1.0 - u)
	gun.basis = turn * gun.basis
	gun.position = center - gun.basis * ShotgunAnim.MASS


## Onde o arremesso está (0 a 1): o do jogador é o mesmo da moto dele, na primeira pessoa e aqui.
func swing_at(u: float) -> void:
	_toss = u
	_led = true


## Tranco de um tiro.
func kick(id: StringName) -> void:
	if id == WeaponCatalog.GUN:
		model.call("gun_kick")
	elif heavies.has(id) and is_instance_valid(heavies[id]):
		(heavies[id] as Node).call("kick")
		if id == WeaponCatalog.FLASH:
			if not _led and _toss >= 1.0:  # dos outros só se sabe quando ela já saiu
				_toss = FlashAnim.RELEASE
			model.call("kick_body", 1.2)
			return
		_kick[id] = 0.35 if id == WeaponCatalog.MACHINE_GUN else 1.0
		model.call("kick_body", 0.35 if id == WeaponCatalog.MACHINE_GUN else 2.5)


## Boca da arma no mundo, ou null.
func muzzle(id: StringName) -> Variant:
	if id == WeaponCatalog.GUN:
		return (model.get("_gun") as Node3D).to_global(GunModel.MUZZLE)
	if not heavies.has(id) or not is_instance_valid(heavies[id]):
		return null
	var at: Vector3 = {WeaponCatalog.MACHINE_GUN: MachineGunModel.MUZZLE, WeaponCatalog.BAZOOKA: BazookaModel.MUZZLE, WeaponCatalog.SHOTGUN: ShotgunModel.MUZZLE,
			WeaponCatalog.FLASH: FlashModel.MUZZLE, WeaponCatalog.CROSSBOW: CrossbowModel.MUZZLE, WeaponCatalog.DRONE: DroneHandModel.MUZZLE}.get(id, Vector3.ZERO)
	return (heavies[id] as Node3D).to_global(at)


## O que resta na mão das armas do ADR-142 (só quem joga sabe; dos outros, vê-se a mão cheia).
func feed(flash_ready: bool, crossbow: CrossbowState, drone_ready: bool) -> void:
	for id: StringName in [WeaponCatalog.FLASH, WeaponCatalog.DRONE]:
		if heavies.has(id) and is_instance_valid(heavies[id]):
			(heavies[id] as Node).set("loaded", flash_ready if id == WeaponCatalog.FLASH else drone_ready)
	if heavies.has(WeaponCatalog.CROSSBOW) and is_instance_valid(heavies[WeaponCatalog.CROSSBOW]):
		_xb_now = [crossbow.charge, crossbow.progress(_rules_of.call(WeaponCatalog.CROSSBOW))]


func hide() -> void:
	if holo != null:
		holo.visible = false
	for blade: Node3D in swords.values():
		blade.visible = false
