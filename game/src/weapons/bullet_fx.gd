extends Node3D
## Balas e mira dos pistoleiros na tela (ADR-46). Lê o árbitro a cada quadro:
## - cada bala em voo vira um traço brilhante esticado no sentido do voo (âmbar; devolvida = ciano);
## - rival mirando: laser vermelho da arma até o alvo, piscando cada vez mais rápido até o tiro.

const TRACER_LENGTH := 2.2
const AMBER := Color(1.0, 0.75, 0.3)
const CYAN := Color(0.4, 1.0, 1.0)
const LASER := Color(1.0, 0.1, 0.12)

var referee: Node
var shooters: Array[Node3D] = []  ## rival_bike.gd com `gun_aim` (0..1) e `gun_aim_from/to`
var _tracers: Array[MeshInstance3D] = []
var _lasers: Array[MeshInstance3D] = []
var _amber: ShaderMaterial
var _cyan: ShaderMaterial
var _pink: ShaderMaterial  ## virote da besta (ADR-142)
var _laser: StandardMaterial3D
var _box: BoxMesh
var _streak: Mesh  ## risco de 1 m ao longo de Y, a cabeça na frente (ADR-85)
var _time := 0.0


func _ready() -> void:
	top_level = true
	_amber = ImpactFx.sprite_material(ImpactFx.Look.SPARK, AMBER, false)
	_cyan = ImpactFx.sprite_material(ImpactFx.Look.SPARK, CYAN, false)
	_pink = ImpactFx.sprite_material(ImpactFx.Look.SPARK, Color(1.0, 0.25, 0.5), false)
	_streak = ImpactFx.spark_mesh(0.5, 1.0, AMBER)
	_laser = _glow(LASER, 3.0)
	_laser.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box = BoxMesh.new()
	_box.size = Vector3.ONE


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _process(delta: float) -> void:
	_time += delta / maxf(Engine.time_scale, 0.05)
	if referee == null:
		return
	var bullets: Array = referee.get("bullets")
	_grow(_tracers, bullets.size())
	for i in _tracers.size():
		var t := _tracers[i]
		t.visible = i < bullets.size()
		if not t.visible:
			continue
		var b: Dictionary = bullets[i]
		var vel: Vector3 = b.vel
		var dir := vel.normalized()
		var wave: bool = b.get("wave", false)  # leque de luz da espada (ADR-73): risco mais grosso
		var bolt: bool = b.get("weapon", &"") == WeaponCatalog.CROSSBOW
		var length := minf(6.0, 1.0 + float(b.traveled)) if bolt else TRACER_LENGTH
		_stretch(t, b.pos - dir * length * 0.5, dir, length, 0.34 if wave else 0.24 if bolt else 0.13, true)
		t.material_override = _cyan if b.reflected or wave else _pink if bolt else _amber
	_grow(_lasers, shooters.size())
	for i in _lasers.size():
		var l := _lasers[i]
		var s: Node3D = shooters[i] if i < shooters.size() else null
		var aim: float = float(s.get("gun_aim")) if is_instance_valid(s) and s.is_inside_tree() else 0.0
		l.visible = aim > 0.0
		if not l.visible:
			continue
		var from: Vector3 = s.get("gun_aim_from")
		var to: Vector3 = s.get("gun_aim_to")
		var length := from.distance_to(to)
		if length < 0.5:
			l.visible = false
			continue
		var blink := 0.5 + 0.5 * sin(_time * lerpf(10.0, 40.0, aim))
		_laser.albedo_color = Color(LASER, 0.35 + 0.5 * blink)
		_stretch(l, (from + to) * 0.5, (to - from) / length, length, 0.025 + 0.04 * aim)


func _grow(pool: Array[MeshInstance3D], count: int) -> void:
	while pool.size() < count:
		var m := MeshInstance3D.new()
		m.mesh = _box if is_same(pool, _lasers) else _streak
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.material_override = _laser if is_same(pool, _lasers) else _amber
		add_child(m)
		pool.append(m)


## Caixa unitária esticada ao longo de `dir`, centrada em `center`.
func _stretch(m: MeshInstance3D, center: Vector3, dir: Vector3, length: float, width: float, streak: bool = false) -> void:
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var basis := Basis.looking_at(dir, up)
	if streak:
		basis *= Basis(Vector3.RIGHT, -PI * 0.5)  # Y do risco na direção do voo
	m.global_transform = Transform3D(basis * Basis.from_scale(Vector3(width, length, width) if streak else Vector3(width, width, length)), center)
