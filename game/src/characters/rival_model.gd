extends Node3D
## Rival visto de fora (M2): moto e piloto na paleta da Aoi (Legado/aoi.webp): branco e azul,
## sol dourado, faróis duplos amarelos, braço de armadura com a lança na mão esquerda.
## Mostra a postura do encontro (ADR-17, ADR-19): lança baixada e vermelha = ataque;
## aura ciano = escudo; lança erguida = nada. Barras de vida acima da cabeça.
## Coordenadas da moto: origem no chão, −Z à frente.

const LanceModel := preload("res://src/joust/lance_model.gd")
const ShieldAura := preload("res://src/fx/shield_aura.gd")

const WHITE := Color(0.88, 0.85, 0.76)
const BLUE := Color(0.16, 0.18, 0.55)
const NAVY := Color(0.08, 0.09, 0.2)
const GOLD := Color(0.88, 0.7, 0.25)
const RUBBER := Color(0.06, 0.06, 0.08)
const STEEL := Color(0.68, 0.7, 0.76)
const YELLOW := Color(1.0, 0.88, 0.35)
const GLASS := Color(0.25, 0.3, 0.75, 0.5)

const LANCE_GRIP := Vector3(-0.42, 1.05, -0.35)
const LANCE_RAISED := deg_to_rad(28.0)  ## lança erguida fora do ataque

var lance_pivot: Node3D
var lance: Node3D
var aura: Node3D
var _bar_holder: Node3D
var _rider_bar: MeshInstance3D
var _bike_bar: MeshInstance3D
var _lance_pitch := LANCE_RAISED
var _lance_target_pitch := LANCE_RAISED
var _lance_yaw := 0.0


func _ready() -> void:
	var white := LowPoly.material(WHITE)
	var blue := LowPoly.material(BLUE)
	var navy := LowPoly.material(NAVY)
	var gold := LowPoly.material(GOLD, 0.6)
	var rubber := LowPoly.material(RUBBER)
	var steel := LowPoly.material(STEEL, 0.85)
	_bike(white, blue, gold, rubber, steel)
	_rider(white, blue, navy, steel, rubber)
	lance_pivot = Node3D.new()
	lance_pivot.position = LANCE_GRIP
	add_child(lance_pivot)
	lance = LanceModel.new()
	lance.set("primary", BLUE)
	lance.set("secondary", WHITE)
	lance_pivot.add_child(lance)
	aura = ShieldAura.new()
	add_child(aura)
	_health_bars()


## Postura visível: `stance` do EncounterResolver; `aim_local` = alvo no espaço deste nó (ou null).
func show_stance(stance: int, aim_local: Variant, dt: float) -> void:
	var attacking := stance == EncounterResolver.Stance.ATTACK
	aura.call("set_active", stance == EncounterResolver.Stance.SHIELD)
	lance.call("set_attacking", attacking)
	_lance_target_pitch = 0.0 if attacking else LANCE_RAISED
	var target_yaw := 0.0
	if attacking and aim_local is Vector3:
		var to: Vector3 = (aim_local as Vector3) - LANCE_GRIP
		target_yaw = clampf(atan2(-to.x, -to.z), -0.35, 0.35)
		_lance_target_pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.2, 0.2)
	var k := 1.0 - exp(-8.0 * dt)
	_lance_pitch = lerpf(_lance_pitch, _lance_target_pitch, k)
	_lance_yaw = lerpf(_lance_yaw, target_yaw, k)
	lance_pivot.basis = Basis.from_euler(Vector3(_lance_pitch, _lance_yaw, 0.0))


func set_health(rider_ratio: float, bike_ratio: float) -> void:
	_rider_bar.scale.x = maxf(0.001, rider_ratio)
	_bike_bar.scale.x = maxf(0.001, bike_ratio)


func _bike(white: Material, blue: Material, gold: Material, rubber: Material, steel: Material) -> void:
	for z: float in [-0.72, 0.72]:
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(-0.07, 0.32, z), Vector3(0.07, 0.32, z)]),
				PackedVector2Array([Vector2(0.32, 0.32), Vector2(0.32, 0.32)]), 12, 2.0, Vector3.FORWARD), rubber)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(-0.075, 0.32, z), Vector3(0.075, 0.32, z)]),
				PackedVector2Array([Vector2(0.19, 0.19), Vector2(0.19, 0.19)]), 8, 2.0, Vector3.FORWARD), white)
	# Garfo e balança.
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.frustum(Vector3(side * 0.1, 0.32, -0.72), Vector3(side * 0.12, 0.98, -0.55), 0.03, 0.03, 6), steel)
		LowPoly.part(self, LowPoly.frustum(Vector3(side * 0.1, 0.32, 0.72), Vector3(side * 0.1, 0.5, 0.1), 0.035, 0.035, 6), steel)
	# Corpo: carenagem branca com faixa azul embaixo.
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0.8, 0.95), Vector3(0, 0.78, 0.4), Vector3(0, 0.82, -0.2),
			Vector3(0, 0.86, -0.7), Vector3(0, 0.78, -1.02)]), PackedVector2Array([Vector2(0.14, 0.1), Vector2(0.2, 0.2),
			Vector2(0.24, 0.22), Vector2(0.26, 0.2), Vector2(0.14, 0.1)]), 10, 2.6), white)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0.55, 0.3), Vector3(0, 0.52, -0.3), Vector3(0, 0.6, -0.85)]),
			PackedVector2Array([Vector2(0.2, 0.14), Vector2(0.25, 0.16), Vector2(0.2, 0.12)]), 10, 2.6), blue)
	# Sol dourado nas laterais e número.
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(side * 0.245, 0.62, -0.32), Vector3(side * 0.26, 0.62, -0.32)]),
				PackedVector2Array([Vector2(0.12, 0.12), Vector2(0.12, 0.12)]), 10, 2.0, Vector3.UP), gold)
	# Faróis duplos amarelos e para-brisa azul.
	var lamp := LowPoly.material(YELLOW, 0.0, 2.2)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.frustum(Vector3(side * 0.07, 0.82, -1.0), Vector3(side * 0.07, 0.82, -1.05), 0.06, 0.055, 10), lamp)
	LowPoly.part(self, LowPoly.curved_panel(Vector3(0, 0.98, -0.72), Vector3(0, 1.12, -0.92), 0.2, 0.13, 0.05, 6), LowPoly.material(GLASS))
	# Assento e escapamentos duplos.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.98, 0.35), Vector3(0.26, 0.06, 0.45)), rubber)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.frustum(Vector3(side * 0.08, 0.86, 0.8), Vector3(side * 0.08, 0.88, 1.05), 0.04, 0.045, 6), steel)


func _rider(white: Material, blue: Material, navy: Material, steel: Material, rubber: Material) -> void:
	var hips := Vector3(0, 1.05, 0.3)
	var chest := Vector3(0, 1.42, 0.0)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([hips, chest]), PackedVector2Array([Vector2(0.17, 0.12), Vector2(0.2, 0.14)]), 8, 2.4), blue)
	# Peitoral de aço em lâminas e ombreira esquerda.
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([hips.lerp(chest, 0.35) + Vector3(0, 0, -0.03), chest + Vector3(0, 0.02, -0.04)]),
			PackedVector2Array([Vector2(0.18, 0.13), Vector2(0.21, 0.15)]), 8, 2.6), steel)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(-0.2, 1.5, 0.05), Vector3(-0.27, 1.46, 0.0), Vector3(-0.3, 1.36, -0.02)]),
			PackedVector2Array([Vector2(0.08, 0.08), Vector2(0.12, 0.11), Vector2(0.09, 0.08)]), 8, 2.0), steel)
	# Capacete branco com viseira azul.
	var head := Vector3(0, 1.62, -0.12)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([head + Vector3(0, 0, 0.15), head, head + Vector3(0, -0.02, -0.15)]),
			PackedVector2Array([Vector2(0.06, 0.06), Vector2(0.14, 0.15), Vector2(0.07, 0.07)]), 10, 2.0), white)
	LowPoly.part(self, LowPoly.box(head + Vector3(0, 0.0, -0.12), Vector3(0.2, 0.07, 0.04)), LowPoly.material(GLASS, 0.0, 0.4))
	# Braço direito no guidão, esquerdo de armadura segurando a lança.
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0.2, 1.45, 0.02), Vector3(0.3, 1.2, -0.25), Vector3(0.3, 1.0, -0.55)]),
			PackedVector2Array([Vector2(0.06, 0.06), Vector2(0.055, 0.05), Vector2(0.045, 0.04)]), 6, 2.0), blue)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(-0.27, 1.38, 0.0), Vector3(-0.42, 1.12, 0.05), LANCE_GRIP]),
			PackedVector2Array([Vector2(0.075, 0.07), Vector2(0.07, 0.065), Vector2(0.06, 0.055)]), 8, 2.4), steel)
	# Pernas: calça azul-marinho e botas brancas.
	for side: float in [-1.0, 1.0]:
		var knee := Vector3(side * 0.22, 0.88, -0.2)
		var foot := Vector3(side * 0.2, 0.5, 0.15)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([hips + Vector3(side * 0.1, 0, 0), knee]),
				PackedVector2Array([Vector2(0.09, 0.09), Vector2(0.07, 0.07)]), 6, 2.0), navy)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([knee, foot]), PackedVector2Array([Vector2(0.07, 0.07), Vector2(0.06, 0.06)]), 6, 2.0), white)
		LowPoly.part(self, LowPoly.box(foot + Vector3(0, -0.03, -0.05), Vector3(0.08, 0.06, 0.16)), rubber)


## Barras grandes sobre o rival (ADR-17: vida dupla piloto × moto), sempre voltadas para a câmera.
func _health_bars() -> void:
	_bar_holder = Node3D.new()
	_bar_holder.position = Vector3(0, 2.15, 0)
	add_child(_bar_holder)
	_bar(Color(0, 0, 0, 0.65), Vector2(1.34, 0.3), Vector2(-0.67, -0.07), 1)
	_rider_bar = _bar(Color(1.0, 0.35, 0.3), Vector2(1.2, 0.1), Vector2(-0.6, 0.0), 2)
	_bike_bar = _bar(Color(1.0, 0.7, 0.25), Vector2(1.2, 0.07), Vector2(-0.6, -0.13), 2)


## Barra ancorada na borda esquerda (escala em x esvazia para a direita).
func _bar(color: Color, size: Vector2, left_center: Vector2, priority: int) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	quad.center_offset = Vector3(size.x * 0.5, 0, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mat.render_priority = priority
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = mat
	node.position = Vector3(left_center.x, left_center.y, 0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar_holder.add_child(node)
	return node


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null or _bar_holder == null:
		return
	var to_camera := camera.global_position - _bar_holder.global_position
	to_camera.y = 0.0
	if to_camera.length_squared() > 0.01:
		_bar_holder.global_basis = Basis.looking_at(-to_camera.normalized(), Vector3.UP)
