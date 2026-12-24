extends Node3D
## O que o Blindado deixa pelo caminho (ADR-116): fumaça e marca de pneu quando atravessa, faísca raspando no
## muro e, na pancada, clarão, lascas e poeira. Lê só a simulação: serve igual na campanha e na Caçada online.

signal slammed(side: float, power: float)  ## bateu no muro com o lado `side` dele (+1 = direita)

const SMOKE_EVERY := 0.03  ## s
const SQUEAL_EVERY := 0.38
const MARK_EVERY := 0.6  ## m
const MARKS := 220
const SLAM_SPEED := 5.0  ## m/s de lado: abaixo disso só raspa
const FULL_SLAM := 18.0
const NEAR := 120.0  ## m: mais longe, nem desenha
const WHEEL := Vector3(1.13, 0.06, 1.95)
const DUST := Color(0.62, 0.58, 0.55)
const CONCRETE := Color(0.45, 0.44, 0.47)

var sim: BikeSim
var _smoke := PuffCloud.new()
var _marks := MultiMesh.new()
var _next_mark := 0
var _sparks: CPUParticles3D
var _timer := 0.0
var _squeal := 0.0
var _last_mark: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _rest := 0.0
var _side_speed := 0.0  ## o empurrão de lado do quadro anterior: na batida ele já virou


func _ready() -> void:
	# Tudo em coordenadas do mundo: `top_level` guarda o lugar em que o caminhão nasceu.
	top_level = true
	global_transform = Transform3D.IDENTITY
	_smoke.max_puffs = 260
	add_child(_smoke)
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.36, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.015, 0.012, 0.02, 0.5)
	quad.material = m
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.mesh = quad
	_marks.instance_count = MARKS
	_marks.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _marks
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 4000.0
	add_child(node)
	_sparks = ImpactFx.sparks(self, Vector3.ZERO)
	_sparks.amount = 40
	_sparks.emitting = false


func _physics_process(delta: float) -> void:
	if sim == null:
		return
	_rest -= delta
	_timer -= delta
	_squeal -= delta
	var on_track := sim.mode == BikeSim.Mode.TRACK
	var wall := on_track and sim.hit_wall
	if wall and absf(_side_speed) > SLAM_SPEED and _rest <= 0.0:
		_rest = 0.4
		_slam(clampf(absf(_side_speed) / FULL_SLAM, 0.0, 1.0))
	_side_speed = sim.lateral_velocity
	var camera := get_viewport().get_camera_3d()
	if not on_track or (camera != null and camera.global_position.distance_to(sim.world_position()) > NEAR):
		_sparks.emitting = false
		return
	_sparks.emitting = wall and sim.speed > 6.0
	if wall:
		_sparks.global_position = contact()
	_slide(delta)


## Onde o casco encosta no muro.
func contact() -> Vector3:
	return sim.track.to_world(sim.s, signf(sim.x) * sim.track.half_width) + sim.surface_up() * 0.9


func _slide(delta: float) -> void:
	var loose := absf(sim.slip)
	if loose < 0.22 or sim.speed < 5.0:
		return
	var pose := sim.pose()
	var going := sim.forward_vector()
	for k in 2:
		var at := pose * Vector3(WHEEL.x * (k * 2 - 1), WHEEL.y, WHEEL.z)
		var step := at - _last_mark[k]
		if step.length() > 4.0:
			_last_mark[k] = at  # derrapada nova
		elif step.length() >= MARK_EVERY:
			_mark(_last_mark[k], at, pose.basis.y)
			_last_mark[k] = at
	if _timer <= 0.0:
		_timer = SMOKE_EVERY
		var thick := clampf(loose, 0.3, 1.0)
		for side: float in [-1.0, 1.0]:
			var at := pose * Vector3(WHEEL.x * side, 0.25, WHEEL.z)
			_smoke.emit(at, going * sim.speed * 0.18 + pose.basis.z * 1.5 + pose.basis.y * 0.8, randf_range(1.1, 1.9), 0.8, randf_range(3.0, 5.0),
					Color(0.8, 0.76, 0.8, 0.62 * thick), Color(0.5, 0.48, 0.55, 0.0), 1.6, 0.7)
	if _squeal <= 0.0:
		_squeal = SQUEAL_EVERY
		Sfx.play_at(get_parent(), &"skid", pose.origin, -4.0, randf_range(0.6, 0.72))


## Um trecho de borracha no chão, de uma posição da roda à outra.
func _mark(a: Vector3, b: Vector3, up: Vector3) -> void:
	var z := (b - a).normalized()
	var x := up.cross(z).normalized()
	_marks.set_instance_transform(_next_mark, Transform3D(Basis(x, z.cross(x), z * (a.distance_to(b) + 0.1)), (a + b) * 0.5))
	_next_mark = (_next_mark + 1) % MARKS
	_marks.visible_instance_count = maxi(_marks.visible_instance_count, _next_mark)


func _slam(power: float) -> void:
	slammed.emit(signf(sim.x) * sim.direction, power)
	var home := get_tree().current_scene
	if home == null:
		return
	var at := contact()
	var off := -signf(sim.x) * sim.track.outward(sim.s)
	Sfx.play_at(home, &"crash", at, lerpf(-6.0, 3.0, power), 0.62)
	Sfx.play_at(home, &"clang", at, lerpf(-10.0, -1.0, power), 0.55)
	ImpactFx.streaks(home, at, ImpactFx.SPARK, int(lerpf(20.0, 60.0, power)), 13.0, 0.5)
	ImpactFx.light_flash(home, at, ImpactFx.SPARK, 7.0 * power, 11.0, 0.2)
	ImpactFx.burst(home, at, CONCRETE, int(lerpf(6.0, 20.0, power)), 8.0, 0.1, 1.2, 9.8, ImpactFx.shard_mesh(0.16, CONCRETE))
	if power > 0.6:
		ImpactFx.star(home, at + off * 0.4, ImpactFx.SPARK, 1.6)
		Sfx.play_at(home, &"boom", at, -3.0, 0.8)
	for k in int(lerpf(5.0, 14.0, power)):
		_smoke.emit(at + sim.track.tangent(sim.s) * randf_range(-2.0, 2.0), off * randf_range(1.0, 5.0) + sim.surface_up() * randf_range(0.5, 3.0),
				randf_range(0.9, 1.8), 0.7, randf_range(2.5, 4.5), Color(DUST, 0.55), Color(DUST, 0.0), 1.8, 0.2)
	# A câmera de quem está por perto sente.
	var rider: Variant = home.get("bike")
	if rider is Node3D and (rider as Node3D).has_method("feel_strike"):
		var near := 1.0 - clampf((rider as Node3D).global_position.distance_to(at) / 45.0, 0.0, 1.0)
		if near > 0.0:
			rider.call("feel_strike", 0.16 * near * power)
			if near > 0.5 and power > 0.7:
				rider.call("quake", 0.55 * near)
