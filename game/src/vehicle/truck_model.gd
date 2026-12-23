extends Node3D
## O BLINDADO (ADR-68): picape-cunha de aço escovado, toda em planos retos (cai bem no low-poly
## do PS1). Barra de luz branca na frente e vermelha atrás, quatro rodas grandes, ESPINHOS de
## aço nos flancos e no para-choque (ficam em brasa na sobrecarga) e uma TORRE com metralhadora
## de dois canos no teto, que gira para o alvo. A torre fica onde a zona do "capacete" cai depois
## de escalada (`truck_boss.gd`, `hit_scale`): acertar a torre é o crítico.
## Mesma interface que o RivalModel usa no rival_bike.gd (show_lance, knock, flash, set_damage...).
## Origem no chão, −Z à frente.

const INK := Color(0.12, 0.02, 0.02)  ## contorno visto de longe
const HALF_W := 1.05
## Perfil lateral (z, y), convexo, da frente para trás: nariz, topo da cunha, traseira.
const PROFILE := [Vector2(-2.8, 0.45), Vector2(-2.8, 0.95), Vector2(-0.6, 1.95), Vector2(2.8, 1.32), Vector2(2.8, 0.45)]
const TURRET_AT := Vector3(0.0, 1.87, -0.2)
const MUZZLE := Vector3(0.0, 0.28, -1.15)  ## no espaço da torre

var palette := {"white": Color(0.62, 0.64, 0.66), "blue": Color(0.9, 0.12, 0.1), "navy": Color(0.08, 0.08, 0.09), "gold": Color(1.0, 0.3, 0.2)}
var style: StringName = &"blindado"
var lance_pivot := Node3D.new()  ## a interface do rival espera uma; o blindado não tem lança
var turret: Node3D
var _body: Node3D
var _spike_mat: ShaderMaterial
var _flash_mat: ShaderMaterial
var _flash := 0.0
var _hop := 0.0  ## 0 a 1: passando por cima de alguém
var _knock := 0.0
var _muzzle_flash: MuzzleFlash
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _wheels: Array[Node3D] = []
var _time := 0.0
var _overdrive := false
var speed := 0.0  ## m/s, para girar as rodas


func _ready() -> void:
	add_child(lance_pivot)
	_body = Node3D.new()
	add_child(_body)
	var steel := LowPoly.material(palette.white, 0.35, 0.0, LowPoly.Finish.PAINT)
	var dark := LowPoly.material(Color(0.07, 0.07, 0.08), 0.4)
	var glass := LowPoly.material(Color(0.05, 0.06, 0.09), 0.9)
	var rubber := LowPoly.material(Color(0.05, 0.05, 0.06))
	LowPoly.part(_body, _hull(), steel)
	# Vidro escuro na rampa da frente e janelas laterais.
	var a: Vector2 = PROFILE[1]
	var b: Vector2 = PROFILE[2]
	var s0 := a.lerp(b, 0.28)
	var s1 := a.lerp(b, 0.92)
	LowPoly.part(_body, _slab(Vector3(-HALF_W + 0.12, s0.y + 0.02, s0.x), Vector3(HALF_W - 0.12, s0.y + 0.02, s0.x),
			Vector3(HALF_W - 0.12, s1.y + 0.02, s1.x), Vector3(-HALF_W + 0.12, s1.y + 0.02, s1.x)), glass)
	for side: float in [-1.0, 1.0]:
		var x := side * (HALF_W + 0.01)
		LowPoly.part(_body, _slab(Vector3(x, 1.25, -1.5), Vector3(x, 1.25, 0.9), Vector3(x, 1.55, 0.6), Vector3(x, 1.72, -0.7)), glass)
	# Barras de luz: branca na frente, vermelha atrás.
	LowPoly.part(_body, LowPoly.box(Vector3(0, 0.95, -2.82), Vector3(2.0, 0.06, 0.04)), LowPoly.material(Color(1.0, 0.98, 0.9), 0.0, 4.0))
	LowPoly.part(_body, LowPoly.box(Vector3(0, 1.28, 2.82), Vector3(2.0, 0.07, 0.04)), LowPoly.material(Color(1.0, 0.1, 0.08), 0.0, 4.0))
	# Para-choque de ferro e caixas de roda.
	LowPoly.part(_body, LowPoly.box(Vector3(0, 0.45, -2.85), Vector3(2.2, 0.3, 0.2)), dark)
	for z: float in [-1.9, 1.9]:
		for side: float in [-1.0, 1.0]:
			LowPoly.part(_body, LowPoly.box(Vector3(side * (HALF_W - 0.05), 0.72, z), Vector3(0.14, 0.3, 1.15)), dark)
			var wheel := Node3D.new()
			wheel.position = Vector3(side * 0.95, 0.45, z)
			add_child(wheel)
			_wheel(wheel, side, rubber, dark)
			_wheels.append(wheel)
	# Espinhos: flancos e para-choque.
	_spike_mat = LowPoly.hot(Color(0.8, 0.82, 0.85), 0.95)
	for side: float in [-1.0, 1.0]:
		for k in 7:
			var z := -2.4 + 0.8 * k
			var base := Vector3(side * (HALF_W + 0.02), 0.82, z)
			LowPoly.part(_body, LowPoly.frustum(base, base + Vector3(side * 0.42, 0.0, 0.08), 0.08, 0.0, 4), _spike_mat)
	for k in 5:
		var base := Vector3(-0.9 + 0.45 * k, 0.48, -2.96)
		LowPoly.part(_body, LowPoly.frustum(base, base + Vector3(0, 0.05, -0.5), 0.09, 0.0, 4), _spike_mat)
	_armor(steel, dark, glass)
	# Torre com metralhadora de dois canos.
	turret = Node3D.new()
	turret.position = TURRET_AT
	turret.scale = Vector3.ONE * 1.3
	_body.add_child(turret)
	LowPoly.part(turret, LowPoly.frustum(Vector3.ZERO, Vector3(0, 0.12, 0), 0.5, 0.42, 8), dark)
	LowPoly.part(turret, LowPoly.box(Vector3(0, 0.28, -0.1), Vector3(0.62, 0.3, 0.7)), steel)
	LowPoly.part(turret, LowPoly.box(Vector3(0, 0.36, 0.28), Vector3(0.4, 0.05, 0.2)), LowPoly.material(palette.blue, 0.0, 2.0))
	for side: float in [-1.0, 1.0]:
		# Camisa perfurada, cano e freio de boca.
		LowPoly.part(turret, LowPoly.lathe(Vector3(side * 0.1, 0.28, -0.42), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.066), Vector2(0.05, 0.066), Vector2(0.055, 0.052), Vector2(0.4, 0.052), Vector2(0.405, 0.034), Vector2(0.6, 0.034),
				Vector2(0.605, 0.05), Vector2(0.7, 0.05), Vector2(0.7, 0.026), Vector2(0.64, 0.024)]), 14), dark)
		for k in 5:
			LowPoly.part(turret, LowPoly.lathe(Vector3(side * 0.1, 0.28, -0.52 - k * 0.06), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.05), Vector2(0.002, 0.058), Vector2(0.02, 0.058), Vector2(0.022, 0.05)]), 14), steel)
		LowPoly.part(turret, LowPoly.plate(PackedVector2Array([Vector2(-0.4, 0.14), Vector2(-0.52, 0.3), Vector2(-0.4, 0.46), Vector2(0.18, 0.46), Vector2(0.24, 0.3), Vector2(0.18, 0.14)]), 0.05, 0.015, Transform3D(LowPoly.SIDE, Vector3(side * 0.34, 0, 0))), steel)
		for at: Vector2 in [Vector2(-0.36, 0.18), Vector2(-0.36, 0.42), Vector2(0.14, 0.18), Vector2(0.14, 0.42)]:
			LowPoly.part(turret, LowPoly.bolt(Vector3(side * 0.366, at.y, at.x), Vector3(side, 0, 0), 0.02, 0.012), dark)
	_muzzle_flash = MuzzleFlash.new()
	_muzzle_flash.size = 0.45
	_muzzle_flash.position = MUZZLE + Vector3(0, 0, -0.12)
	turret.add_child(_muzzle_flash)
	_smoke = ImpactFx.smoke(self, Vector3(0, 1.2, -1.8))
	_sparks = ImpactFx.sparks(self, Vector3(0, 0.8, 1.5))
	LowPoly.fuse(_body, [], INK)
	LowPoly.fuse(turret, [], INK)
	_add_flash_overlay(self)
	GroundShadow.attach(self, Vector2(2.9, 7.0), Color(1.0, 0.25, 0.15))


## Pneu de lama com garras, aro fundo e porcas.
func _wheel(wheel: Node3D, side: float, rubber: Material, dark: Material) -> void:
	var tyre := LowPoly.material(Color(0.055, 0.055, 0.06), 0.0, 0.0, LowPoly.Finish.TYRE)
	var chrome := LowPoly.material(Color(0.6, 0.61, 0.66), 0.9)
	LowPoly.part(wheel, LowPoly.lathe(Vector3.ZERO, Vector3.RIGHT, PackedVector2Array([Vector2(-0.15, 0.27), Vector2(-0.17, 0.34), Vector2(-0.16, 0.41), Vector2(-0.12, 0.445), Vector2(0.12, 0.445), Vector2(0.16, 0.41), Vector2(0.17, 0.34), Vector2(0.15, 0.27)]), 28), tyre)
	for k in 14:
		var b := Basis(Vector3.RIGHT, TAU * k / 14.0)
		LowPoly.part(wheel, LowPoly.box(b * Vector3(side * 0.07, 0.45, 0), Vector3(0.17, 0.03, 0.09), b * Basis(Vector3.UP, 0.35 * side)), rubber)
	LowPoly.part(wheel, LowPoly.lathe(Vector3.ZERO, Vector3(side, 0, 0), PackedVector2Array([Vector2(0.15, 0.28), Vector2(0.162, 0.275), Vector2(0.162, 0.25), Vector2(0.09, 0.22), Vector2(0.08, 0.11), Vector2(0.13, 0.1), Vector2(0.14, 0.085), Vector2(0.14, 0)]), 24), dark)
	for k in 6:
		var a := TAU * k / 6.0
		LowPoly.part(wheel, LowPoly.bolt(Vector3(side * 0.13, sin(a) * 0.07, cos(a) * 0.07), Vector3(side, 0, 0), 0.018, 0.03), chrome)
		LowPoly.part(wheel, LowPoly.box(Vector3(side * 0.12, sin(a) * 0.17, cos(a) * 0.17), Vector3(0.05, 0.05, 0.16), Basis(Vector3.RIGHT, -a)), chrome)
	LowPoly.fuse(wheel, [], INK)


## Blindagem por cima do casco (ADR-85): emendas das portas, chapas rebitadas, faróis, escapes.
func _armor(steel: Material, dark: Material, glass: Material) -> void:
	var x := HALF_W + 0.004
	for side: float in [-1.0, 1.0]:
		for z: float in [-1.15, 0.05, 1.15]:
			LowPoly.part(_body, LowPoly.box(Vector3(side * x, 0.9, z), Vector3(0.016, 0.62, 0.014)), dark)
		LowPoly.part(_body, LowPoly.box(Vector3(side * x, 0.6, 0.0), Vector3(0.016, 0.014, 2.3)), dark)
		for z: float in [-0.35, 0.75]:
			LowPoly.part(_body, LowPoly.box(Vector3(side * (x + 0.012), 1.1, z), Vector3(0.03, 0.035, 0.2)), dark)
		# Chapa extra sobre a porta e o estribo.
		LowPoly.part(_body, LowPoly.plate(PackedVector2Array([Vector2(-1.05, 0.64), Vector2(-0.95, 0.76), Vector2(0.95, 0.76), Vector2(1.05, 0.64), Vector2(0.95, 0.5), Vector2(-0.95, 0.5)]), 0.06, 0.018, Transform3D(LowPoly.SIDE, Vector3(side * (x + 0.02), 0, 0))), steel)
		for k in 8:
			LowPoly.part(_body, LowPoly.bolt(Vector3(side * (x + 0.05), 0.72 if k % 2 else 0.55, -0.9 + k * 0.257), Vector3(side, 0, 0), 0.018, 0.012), dark)
		LowPoly.part(_body, LowPoly.box(Vector3(side * (x + 0.05), 0.4, 0.0), Vector3(0.2, 0.05, 2.3)), dark)
		LowPoly.part(_body, LowPoly.lathe(Vector3(side * 0.86, 0.95, 2.45), Vector3.UP, PackedVector2Array([Vector2(0, 0.06), Vector2(0.7, 0.06), Vector2(0.705, 0.075), Vector2(0.9, 0.075), Vector2(0.9, 0.05), Vector2(0.8, 0.045)]), 14), dark)
		for k in 2:
			LowPoly.part(_body, LowPoly.lathe(Vector3(side * (0.62 + k * 0.22), 0.72, -2.83), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.095), Vector2(0.05, 0.095), Vector2(0.05, 0.075), Vector2(0.02, 0.07), Vector2(0.02, 0)]), 16), dark if k == 0 else glass)
	for k in 7:  # grade
		LowPoly.part(_body, LowPoly.box(Vector3(0, 0.62 + k * 0.035, -2.84), Vector3(0.9, 0.012, 0.05)), dark)
	for k in 9:
		LowPoly.part(_body, LowPoly.bolt(Vector3(-1.0 + k * 0.25, 0.56, -2.953), Vector3.FORWARD, 0.022, 0.014), steel)


## Casco: prisma do perfil lateral entre x = ±HALF_W (o teto um pouco mais estreito).
func _hull() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	st.set_smooth_group(-1)  # chapa dobrada: cada face com o seu brilho
	var n := PROFILE.size()
	var l: Array[Vector3] = []
	var r: Array[Vector3] = []
	for p: Vector2 in PROFILE:
		var w := HALF_W if p.y < 1.0 else HALF_W - 0.12
		l.append(Vector3(-w, p.y, p.x))
		r.append(Vector3(w, p.y, p.x))
	for i in range(1, n - 1):
		_tri(st, l[0], l[i], l[i + 1])
		_tri(st, r[0], r[i + 1], r[i])
	for i in n:
		var j := (i + 1) % n
		_tri(st, l[i], r[j], l[j])
		_tri(st, l[i], r[i], r[j])
	st.generate_normals()
	return st.commit()


func _slab(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	st.set_smooth_group(-1)  # chapa dobrada: cada face com o seu brilho
	_tri(st, a, b, c)
	_tri(st, a, c, d)
	st.generate_normals()
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


const FLASH_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform vec4 tint : source_color = vec4(1.0);
uniform float amount = 0.0;
void fragment() {
	ALBEDO = tint.rgb * amount;
	ALPHA = amount;
}
"""


func _add_flash_overlay(node: Node) -> void:
	if _flash_mat == null:
		var shader := ShaderCache.from_code(FLASH_SHADER)
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = shader
	for child in node.get_children():
		if child is MuzzleFlash or child.has_meta(&"ink"):
			continue
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_overlay = _flash_mat
		_add_flash_overlay(child)


## Gira a torre para `dir` (espaço do caminhão).
func aim_turret(dir: Vector3) -> void:
	if turret == null or dir.length() < 0.01:
		return
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 0.01:
		return
	turret.rotation.y = atan2(-flat.x, -flat.z)


## Disparo: clarão na boca. Devolve a boca no mundo.
func muzzle_world() -> Vector3:
	var local := TURRET_AT + MUZZLE
	if turret != null and _body != null:
		local = _body.transform * (turret.transform * MUZZLE)
	if is_inside_tree():
		return global_transform * local
	var parent := get_parent() as Node3D
	return (parent.transform if parent != null else Transform3D.IDENTITY) * transform * local


func gun_kick() -> void:
	if is_instance_valid(_muzzle_flash):
		_muzzle_flash.fire(0.05)


func run_over() -> void:
	_hop = 1.0


func set_overdrive(on: bool) -> void:
	_overdrive = on


# --- Interface do rival (rival_bike.gd) ---------------------------------------------------------

func show_lance(_state: LanceState, _rules: JoustRules, _ratio: float) -> void:
	pass


func show_gun(_drawn: bool, _dir: Vector3) -> void:
	pass


func show_torch(_held: bool, _firing: bool) -> void:
	pass


func torch_nozzle() -> Vector3:
	return global_position + Vector3.UP


func knock(amount: float, _side: float = 0.0) -> void:
	_knock = maxf(_knock, amount * 0.5)


func flash(color: Color, strength: float = 1.0) -> void:
	if _flash_mat == null:
		return
	_flash_mat.set_shader_parameter("tint", color)
	_flash = maxf(_flash, strength)


func set_damage(_rider_loss: float, bike_loss: float) -> void:
	if _smoke == null or not is_inside_tree():
		return
	var loss := maxf(_rider_loss, bike_loss)
	_smoke.emitting = loss > 0.35
	_sparks.emitting = loss > 0.65


func detach_rider() -> Node3D:
	return null


## Destruído: a torre é arrancada e voa; fumaça e faíscas de vez.
func wreck() -> void:
	if _smoke != null:
		_smoke.emitting = true
		_sparks.emitting = true
	if turret == null or not turret.is_inside_tree():
		return
	var xf := turret.global_transform
	var part: Node3D = preload("res://src/weapons/falling_part.gd").new()
	turret.get_parent().remove_child(turret)
	part.add_child(turret)
	turret.transform = Transform3D.IDENTITY
	get_tree().current_scene.add_child(part)
	part.global_transform = xf
	part.set("velocity", Vector3.UP * 9.0 + global_transform.basis.x * 2.0)
	part.set("spin", Vector3(3.0, 5.0, 2.0))
	part.set("life", 3.0)
	turret = null


func _process(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta * 4.0)
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("amount", _flash * 0.85)
	if _body == null:
		return
	_hop = maxf(0.0, _hop - delta * 2.2)
	_knock = maxf(0.0, _knock - delta * 2.0)
	# Passando por cima: a frente sobe, a traseira acompanha e bate de volta.
	var h := sin(_hop * PI)
	_body.position.y = h * 0.6
	_body.rotation.x = h * 0.18 * (1.0 if _hop > 0.5 else -0.6) + _knock * 0.05
	for w in _wheels:
		w.rotation.x -= speed * delta / 0.45
	if _spike_mat != null:
		var hot := 0.6 + 0.4 * sin(_time * 10.0) if _overdrive else 0.0
		LowPoly.glow(_spike_mat, hot)
