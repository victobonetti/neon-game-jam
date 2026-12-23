extends Node3D
## Cápsulas de bala (ADR-72): cada tiro da metralhadora cospe uma cápsula de latão pela janela
## à direita. Ela voa girando, quica no chão e FICA lá: a pista guarda o rastro de quem atirou.
## Tudo numa MultiMesh (uma chamada de desenho), com um limite; as mais antigas somem primeiro.
## Fica no mundo (top_level), não na moto.

const MAX_CASINGS := 700
const GRAVITY := 14.0

var _mm: MultiMesh
var _pos: PackedVector3Array
var _vel: PackedVector3Array
var _rot: PackedVector3Array  ## euler, para girar no ar
var _spin: PackedVector3Array
var _ground: PackedVector3Array  ## ponto do chão embaixo
var _normal: PackedVector3Array
var _flying: PackedByteArray
var _next := 0
var _count := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.009
	mesh.bottom_radius = 0.009
	mesh.height = 0.04
	mesh.radial_segments = 8
	mesh.rings = 0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.66, 0.24)
	mat.metallic = 0.8
	mat.roughness = 0.35
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.33, 0.1)
	mat.emission_energy_multiplier = 0.4  # brilha um pouco no escuro do Brejo
	mesh.material = mat
	_mm.mesh = mesh
	_mm.instance_count = MAX_CASINGS
	_mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 4000.0
	add_child(node)
	_pos.resize(MAX_CASINGS)
	_vel.resize(MAX_CASINGS)
	_rot.resize(MAX_CASINGS)
	_spin.resize(MAX_CASINGS)
	_ground.resize(MAX_CASINGS)
	_normal.resize(MAX_CASINGS)
	_flying.resize(MAX_CASINGS)


## Uma cápsula nova em `at`, com a velocidade `vel` (mundo). O chão é o plano por `ground`
## com normal `up` (a pista embaixo da moto, inclinada ou não).
func eject(at: Vector3, vel: Vector3, ground: Vector3, up: Vector3) -> void:
	if _mm == null:
		return
	var i := _next
	_next = (_next + 1) % MAX_CASINGS
	_count = mini(_count + 1, MAX_CASINGS)
	_pos[i] = at
	_vel[i] = vel
	_rot[i] = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0.0)
	_spin[i] = Vector3(_rng.randf_range(-30, 30), _rng.randf_range(-30, 30), _rng.randf_range(-10, 10))
	_ground[i] = ground
	_normal[i] = up.normalized()
	_flying[i] = 3  # quiques que faltam


func count() -> int:
	return _count


func _process(delta: float) -> void:
	if _mm == null:
		return
	var dt := minf(delta, 0.05)
	for i in _count:
		var b := _flying[i]
		if b > 0:
			var v := _vel[i] - _normal[i] * GRAVITY * dt
			v *= exp(-0.6 * dt)  # arrasto do ar
			var p := _pos[i] + v * dt
			var h := (p - _ground[i]).dot(_normal[i])
			_rot[i] += _spin[i] * dt
			if h <= 0.012:
				# Quica: perde quase tudo no chão (atrito), a cada vez menos.
				p -= _normal[i] * (h - 0.012)
				var vn := v.dot(_normal[i])
				var vt := v - _normal[i] * vn
				v = vt * 0.22 - _normal[i] * vn * 0.35
				_spin[i] *= 0.4
				b -= 1
				if b == 0:
					# Deitada no chão: alinha o eixo com a pista.
					_rot[i] = Vector3(PI * 0.5, _rot[i].y, 0.0)
			_vel[i] = v
			_pos[i] = p
			_flying[i] = b
		var basis := Basis.from_euler(_rot[i])
		if _flying[i] == 0:
			var up := _normal[i]
			var side := up.cross(Vector3(cos(_rot[i].y), 0.0, sin(_rot[i].y)))
			side = side.normalized() if side.length() > 0.1 else Vector3.RIGHT
			basis = Basis.looking_at(side, up) * Basis(Vector3.RIGHT, PI * 0.5)  # cilindro deitado
		_mm.set_instance_transform(i, Transform3D(basis, _pos[i]))
	_mm.visible_instance_count = _count
