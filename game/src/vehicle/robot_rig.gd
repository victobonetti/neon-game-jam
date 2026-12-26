class_name RobotRig
extends RefCounted
## O que se vê e se ouve dos golpes do Antípoda (ADR-169), igual na campanha e na Caçada: a pose do machado, ele
## girando pela pista, a moto que voa e os sons. Na Caçada os avisos do servidor (`cue`) movem o relógio daqui.

const TwinAxe := preload("res://src/weapons/twin_axe_model.gd")
const HANDS := Vector3(1.9, 1.85, 1.9)  ## a mão de quem pilota → a mão do robô

var host: Node3D
var sim: BikeSim
var model: Node3D
var axe: Node3D
var act := RobotBoss.Act.RIDE
var time := 0.0
var from := Vector3.ZERO  ## o arremesso: de onde saiu, no mundo
var to := Vector3.ZERO
var daze_time := 1.0
var _pose := [Vector3(-0.9, 1.6, -0.8), Vector3.FORWARD]


func _init(p_host: Node3D, p_sim: BikeSim, p_model: Node3D, reach: float) -> void:
	host = p_host
	sim = p_sim
	model = p_model
	axe = TwinAxe.new()
	axe.call("set_reach", reach)
	host.add_child(axe)


## Mão e lâmina no tamanho dele: a pose do Machado do Vazio, com o golpe descendo até a altura de quem
## pilota. `raised`: erguido para o arremesso; `away`: a mão vazia, estendida.
static func axe_pose(hand: Vector3, dir: Vector3, swinging: bool, raised: float = 0.0, away: float = 0.0) -> Array:
	hand *= HANDS
	if swinging:
		dir = (dir + Vector3(0, -0.48, 0)).normalized()
	else:
		dir = Vector3(-0.5, 0.42, -0.75).normalized()  # em repouso, erguido ao lado
		hand = Vector3(-1.35, 1.75, -0.85)
	hand = hand.lerp(Vector3(-1.5, 3.3, 0.7), raised).lerp(Vector3(-1.1, 2.2, -1.5), away)
	dir = dir.slerp(Vector3(-0.35, 0.5, 0.8).normalized(), raised)
	return [hand, dir]


## Onde o machado arremessado está `t` s depois de solto: vai até `to` e volta para a mão.
static func flight(me: BikeSim, start: Vector3, end: Vector3, t: float) -> Vector3:
	var u := t / RobotBoss.OUT
	if u <= 1.0:
		return _stick(me.track, start.lerp(end, 1.0 - pow(1.0 - u, 1.6)), minf(u * 5.0, 1.0))
	return _stick(me.track, end.lerp(me.pose() * Vector3(-1.1, 2.0, -1.5), pow(minf(u - 1.0, 1.0), 1.5)), clampf((2.0 - u) * 5.0, 0.0, 1.0))


## Voa à altura do peito, seguindo o piso nas curvas e ladeiras.
static func _stick(track: RingTrack, p: Vector3, k: float) -> Vector3:
	if not track.twisted and absf(track.project(p).y) > track.half_width + 1.0:
		return p
	var floor_at := NukeState.ground(track, p)
	return p.lerp(floor_at + NukeState.up(track, floor_at) * 1.1, k * 0.9)


func start(next: int) -> void:
	act = next as RobotBoss.Act
	time = 0.0


## Aviso vindo do servidor (Caçada).
func cue(what: StringName, point: Vector3, seconds: float) -> void:
	match what:
		&"wind":
			start(RobotBoss.Act.WIND)
		&"axe":
			from = sim.pose() * Vector3(-1.1, 2.0, -1.8)
			to = point
			start(RobotBoss.Act.FLYING)
		&"pull":
			start(RobotBoss.Act.PULL)
		&"lift":
			start(RobotBoss.Act.LIFT)
		&"daze":
			daze_time = seconds
			start(RobotBoss.Act.DAZED)
		&"free":
			start(RobotBoss.Act.RIDE)
		&"hurl":
			throw_bike(point)
			start(RobotBoss.Act.RIDE)
	hear(what, point)


## O relógio de quem só desenha.
func tick(delta: float) -> void:
	time += delta
	var ends: float = {RobotBoss.Act.WIND: 1.2, RobotBoss.Act.FLYING: RobotBoss.OUT * 2.0, RobotBoss.Act.PULL: RobotBoss.PULL_TIME + 0.5,
			RobotBoss.Act.LIFT: 2.0, RobotBoss.Act.DAZED: daze_time}.get(act, INF)
	if time >= ends:
		start(RobotBoss.Act.RIDE)


func pulling() -> bool:
	return act == RobotBoss.Act.PULL and time > RobotBoss.PULL_WARN


## Onde o machado está na tela: na mão ou girando pela pista.
func show(delta: float, sword: SwordState, rules: JoustRules) -> void:
	var swinging := sword.is_swinging()
	var b := sword.blade(rules)
	var flying := act == RobotBoss.Act.FLYING
	var want := axe_pose(b[0], b[1], swinging, clampf(time / RobotBoss.WIND, 0.0, 1.0) if act == RobotBoss.Act.WIND else 0.0, 1.0 if flying else 0.0)
	var k := 1.0 - exp(-delta * (60.0 if swinging else 9.0))
	_pose[0] = (_pose[0] as Vector3).lerp(want[0], k)
	_pose[1] = (_pose[1] as Vector3).slerp(want[1], k)
	axe.visible = true
	axe.call("pose", _pose[0], _pose[1])
	model.call("hold", axe.transform)
	if flying:
		var up := sim.world_up()
		var flat := Basis(up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized(), up, Vector3.ZERO)
		flat.z = flat.x.cross(flat.y)
		var spin := flat * Basis(Vector3.UP, time * -19.0)
		axe.global_transform = Transform3D(spin.scaled(Vector3.ONE * TwinAxe.SIZE), flight(sim, from, to, time) + spin.z * 3.0)
	axe.set("swinging", swinging or flying)
	model.set("gravity", 1.0 if act == RobotBoss.Act.PULL else 0.0)
	model.set("bow", 1.0 if act == RobotBoss.Act.DAZED else 0.0)
	model.set("lift", clampf(time / 0.4, 0.0, 1.0) if act == RobotBoss.Act.LIFT else 0.0)


func hide() -> void:
	axe.visible = false
	model.set("gravity", 0.0)


func hear(what: StringName, point: Vector3) -> void:
	if not host.is_inside_tree():
		return
	var at := host.global_position + sim.surface_up() * 2.0
	match what:
		&"wind":
			Sfx.play_at(host.get_parent(), &"lock", at, 4.0, 0.6)
		&"axe":
			Sfx.play_at(host.get_parent(), &"slash", at, 3.0, 0.5)
		&"pull":
			Sfx.play_at(host.get_parent(), &"warp", at, 4.0, 0.5)
		&"lift":
			Sfx.play_at(host.get_parent(), &"crunch", at, 4.0, 0.6)
		&"hurl":
			Sfx.play_at(host.get_parent(), &"whoosh", point, 4.0, 0.5)


## A moto sai girando num arco até `at`.
func throw_bike(at: Vector3) -> void:
	if not host.is_inside_tree():
		return
	model.call("set_phase", 2)
	var pack: Node3D = model.call("drop_bike")
	host.get_parent().add_child(pack)
	var start_at := host.global_transform
	start_at.origin += start_at.basis.y * 3.4
	pack.global_transform = start_at
	var up := NukeState.up(sim.track, at)
	var tween := pack.create_tween()
	tween.tween_method(func(u: float) -> void:
		var p := start_at.origin.lerp(at, u) + up * (sin(u * PI) * 9.0)
		pack.global_transform = Transform3D(start_at.basis * Basis(Vector3.RIGHT, u * 11.0) * Basis(Vector3.BACK, u * 4.0), p), 0.0, 1.0, RobotBoss.HURL)
	tween.tween_callback(pack.queue_free)
