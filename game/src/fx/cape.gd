class_name Cape
extends MeshInstance3D
## Capa de pano da Rainha (ADR-86): uma malha de pontos presa nos ombros, que o vento da corrida
## levanta e a inércia balança. Os pontos vivem no mundo; a malha é refeita a cada quadro.

const COLS := 7
const ROWS := 9
const LENGTH := 1.35
const WIDTH_TOP := 0.34
const WIDTH_END := 0.86
const GRAVITY := 7.0

var anchor := Transform3D.IDENTITY  ## peito, no espaço de quem carrega a capa
var wind := Vector3.ZERO  ## velocidade da moto (m/s, mundo)
var top := Vector3(0, 1.42, 0.075)

var _at := PackedVector3Array()
var _old := PackedVector3Array()
var _started := false
var _t := 0.0


static func make(color: Color, lining: Color, trim: Color) -> Cape:
	var c := Cape.new()
	c.mesh = ArrayMesh.new()
	c.top_level = true
	c.cast_shadow = SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/fx/cape.gdshader")
	m.set_shader_parameter("outside", color)
	m.set_shader_parameter("inside", lining)
	m.set_shader_parameter("trim", trim)
	m.set_shader_parameter("detail_tex", SceneLook.detail())
	c.material_override = m
	c.set_meta(&"ink", true)
	return c


func _pin(k: int, holder: Transform3D) -> Vector3:
	var u := float(k) / (COLS - 1) * 2.0 - 1.0
	return holder * (anchor * (top + Vector3(u * WIDTH_TOP * 0.5, -0.03 * u * u, -0.05 * u * u)))


## Um passo do pano. `holder`: quem carrega (espaço da moto no mundo).
func step(dt: float, holder: Transform3D) -> void:
	_t += dt
	var down := (holder.basis * Vector3(0, -0.35, 1.0)).normalized()
	if not _started:
		_started = true
		_at.resize(COLS * ROWS)
		for i in _at.size():
			var row := i / COLS
			var u := float(i % COLS) / (COLS - 1) * 2.0 - 1.0
			_at[i] = _pin(i % COLS, holder) + down * LENGTH * row / (ROWS - 1) + holder.basis.x * u * (WIDTH_END - WIDTH_TOP) * 0.5 * row / (ROWS - 1)
		_old = _at.duplicate()
	if dt <= 0.0:
		_rebuild(holder)
		return
	dt = minf(dt, 0.033)
	var air := -wind
	var speed := air.length()
	var flow := air.normalized() if speed > 0.5 else Vector3.ZERO
	var up := holder.basis.y.normalized()
	for i in range(COLS, _at.size()):
		var p := _at[i]
		var moved := p - _old[i] - wind * dt  # em relação à moto
		moved = moved * exp(-2.2 * dt) + wind * dt
		_old[i] = p
		var row := float(i / COLS) / (ROWS - 1)
		var flutter := sin(_t * (7.0 + speed * 0.22) - row * 5.0 + (i % COLS) * 0.55)
		var force := Vector3.DOWN * GRAVITY + flow * speed * 1.1 + up * (speed * 0.12 + flutter * speed * 0.28 * row)
		_at[i] = p + moved + force * dt * dt
	var drop := LENGTH / (ROWS - 1)
	for k in COLS:
		_at[k] = _pin(k, holder)
	var inv := holder.affine_inverse()
	for _pass in 4:
		for i in range(COLS, _at.size()):
			var above := _at[i - COLS]
			_at[i] = above + (_at[i] - above).normalized() * drop
		for row in range(1, ROWS):
			var gap := lerpf(WIDTH_TOP, WIDTH_END, float(row) / (ROWS - 1)) / (COLS - 1)
			for k in COLS - 1:
				var i := row * COLS + k
				var d := _at[i + 1] - _at[i]
				var fix := d * (0.5 * (1.0 - gap / maxf(d.length(), 0.001)))
				_at[i] += fix
				_at[i + 1] -= fix
			# As pontas não se fecham num barbante: a barra guarda a largura.
			var a := row * COLS
			var b := a + COLS - 1
			var wide := lerpf(WIDTH_TOP, WIDTH_END, float(row) / (ROWS - 1)) * 0.82
			var across := _at[b] - _at[a]
			if across.length() < wide:
				var side := across.normalized() if across.length() > 0.05 else holder.basis.x.normalized()
				var push := side.slerp(holder.basis.x.normalized(), 0.15) * (wide - across.length())
				for k in COLS:
					_at[a + k] += push * (float(k) / (COLS - 1) - 0.5)
	for i in range(COLS, _at.size()):  # não atravessa as costas nem a garupa
		var l := inv * _at[i]
		var floor_y := 0.98 if l.z > 0.25 and l.z < 1.2 and absf(l.x) < 0.3 else 0.12
		if l.y < floor_y or l.z < 0.16:
			l.y = maxf(l.y, floor_y)
			l.z = maxf(l.z, 0.16)
			_at[i] = holder * l
	_rebuild(holder)


func _rebuild(holder: Transform3D) -> void:
	global_transform = Transform3D(Basis.IDENTITY, holder.origin)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	for i in _at.size():
		var row := i / COLS
		var k := i % COLS
		verts.append(_at[i] - holder.origin)
		var across := _at[row * COLS + mini(k + 1, COLS - 1)] - _at[row * COLS + maxi(k - 1, 0)]
		var along := _at[mini(row + 1, ROWS - 1) * COLS + k] - _at[maxi(row - 1, 0) * COLS + k]
		normals.append(along.cross(across).normalized())
		uv.append(Vector2(float(k) / (COLS - 1), float(row) / (ROWS - 1)))
	for row in ROWS - 1:
		for k in COLS - 1:
			var i := row * COLS + k
			index.append_array([i, i + 1, i + COLS + 1, i, i + COLS + 1, i + COLS])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = index
	(mesh as ArrayMesh).clear_surfaces()
	(mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
