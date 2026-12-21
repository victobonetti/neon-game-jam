extends Node3D
## Rival visto de fora (M2): moto e piloto na paleta da Aoi (Legado/aoi.webp): branco e azul,
## sol dourado, faróis duplos amarelos, braço de armadura com a lança na mão esquerda.
## A lança segue o LanceState (ADR-27): erguida, baixando, cansada, quebrada. Aura ciano = escudo.
## Dano sem texto: placas de armadura caem com o dano no piloto; fumaça e faíscas na moto.
## O piloto fica num pivô no quadril: golpes o jogam para trás; derrotado, cai.
## Coordenadas da moto: origem no chão, −Z à frente.

const LanceModel := preload("res://src/joust/lance_model.gd")
const ShieldAura := preload("res://src/fx/shield_aura.gd")
const GunModel := preload("res://src/weapons/gun_model.gd")
const TorchModel := preload("res://src/weapons/torch_model.gd")

## Paletas das equipes (ADR-29): "white" = carenagem e capacete, "blue" = cor da equipe
## (faixa, roupa, lança), "navy" = calça, "gold" = emblema. A primeira é a da Aoi.
const PALETTES: Array[Dictionary] = [
	{"white": Color(0.88, 0.85, 0.76), "blue": Color(0.16, 0.18, 0.55), "navy": Color(0.08, 0.09, 0.2), "gold": Color(0.88, 0.7, 0.25)},
	{"white": Color(0.16, 0.17, 0.18), "blue": Color(0.14, 0.5, 0.26), "navy": Color(0.05, 0.07, 0.06), "gold": Color(0.75, 0.78, 0.8)},
	{"white": Color(0.85, 0.75, 0.3), "blue": Color(0.38, 0.14, 0.5), "navy": Color(0.12, 0.06, 0.16), "gold": Color(0.95, 0.95, 0.9)},
]
const RUBBER := Color(0.06, 0.06, 0.08)
const STEEL := Color(0.68, 0.7, 0.76)
const YELLOW := Color(1.0, 0.88, 0.35)
const GLASS := Color(0.25, 0.3, 0.75, 0.5)

const LANCE_GRIP := LanceState.HAND
const HIPS := Vector3(0, 1.05, 0.3)

var palette: Dictionary = PALETTES[0]
var lance_pivot: Node3D
var lance: Node3D
var aura: Node3D
var _gun_pivot: Node3D
var _gun: Node3D
var _torch_pivot: Node3D
var _torch: Node3D
var rider_pivot: Node3D  ## no quadril
var _rider_body: Node3D
var _plates: Array[Node3D] = []  ## placas de armadura, na ordem em que caem
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _knock := 0.0
var _hit_amp := 0.0
var _hit_side := 0.0
var _hit_t := 10.0
var _fall := 0.0
var _fallen := false


func _ready() -> void:
	var white := LowPoly.material(palette.white)
	var blue := LowPoly.material(palette.blue)
	var navy := LowPoly.material(palette.navy)
	var gold := LowPoly.material(palette.gold, 0.6)
	var rubber := LowPoly.material(RUBBER)
	var steel := LowPoly.material(STEEL, 0.85)
	_bike(white, blue, gold, rubber, steel)
	rider_pivot = Node3D.new()
	rider_pivot.position = HIPS
	add_child(rider_pivot)
	_rider_body = Node3D.new()
	_rider_body.position = -HIPS
	rider_pivot.add_child(_rider_body)
	_rider(white, blue, navy, steel, rubber)
	lance_pivot = Node3D.new()
	lance_pivot.position = LANCE_GRIP
	_rider_body.add_child(lance_pivot)
	lance = LanceModel.new()
	lance.set("primary", palette.blue)
	lance.set("secondary", palette.white)
	lance_pivot.add_child(lance)
	_gun_pivot = Node3D.new()
	_gun_pivot.position = LANCE_GRIP
	_gun_pivot.visible = false
	_rider_body.add_child(_gun_pivot)
	_gun = GunModel.new()
	_gun.set("accent", palette.gold)
	_gun.scale = Vector3.ONE * 1.4  # maior que na mão do jogador: precisa ser lida de longe
	_gun_pivot.add_child(_gun)
	# Lança-chamas do Incendiário (ADR-54): baixo, bico para o chão do lado esquerdo.
	_torch_pivot = Node3D.new()
	_torch_pivot.position = LANCE_GRIP + Vector3(-0.1, -0.15, 0.1)
	_torch_pivot.basis = Basis.looking_at(Vector3(-0.3, -0.62, -0.72).normalized(), Vector3.UP)
	_torch_pivot.visible = false
	_rider_body.add_child(_torch_pivot)
	_torch = TorchModel.new()
	_torch.scale = Vector3.ONE * 1.4
	_torch_pivot.add_child(_torch)
	aura = ShieldAura.new()
	add_child(aura)
	_smoke = ImpactFx.smoke(self, Vector3(0, 0.9, -0.6))
	_sparks = ImpactFx.sparks(self, Vector3(0, 0.6, 0.5))
	_add_flash_overlay(self)


## Pisca de golpe (ADR-39): uma camada sem luz por cima de toda a malha (menos a aura).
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
var _flash_mat: ShaderMaterial
var _flash := 0.0


func _add_flash_overlay(node: Node) -> void:
	if _flash_mat == null:
		var shader := Shader.new()
		shader.code = FLASH_SHADER
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = shader
	for child in node.get_children():
		if child == aura:
			continue
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_overlay = _flash_mat
		_add_flash_overlay(child)


## Golpe recebido: pisca na cor (vermelho no piloto, branco na moto, ciano na aparada).
func flash(color: Color, strength: float = 1.0) -> void:
	if _flash_mat == null:
		return
	_flash_mat.set_shader_parameter("tint", color)
	_flash = maxf(_flash, strength)


## Lança e aura a partir do estado físico (o mesmo que o árbitro usa para o golpe).
func show_lance(state: LanceState, rules: JoustRules, speed_ratio: float) -> void:
	if rider_pivot == null:
		return
	lance_pivot.basis = state.basis(rules, speed_ratio) * state.parry_basis()  # golpe de aparar (ADR-43)
	lance.call("set_broken", state.broken)
	lance.call("set_glow", Color(1.0, 0.15, 0.1, 0.45 * state.lowered) if state.lowered > 0.3 and not state.broken else Color(0, 0, 0, 0))
	aura.call("set_active", state.shielding)


## Pistola na mão da lança (ADR-46): `dir` no espaço da moto, para onde ela aponta.
func show_gun(drawn: bool, dir: Vector3) -> void:
	if _gun_pivot == null:
		return
	_gun_pivot.visible = drawn and not _fallen
	lance_pivot.visible = not drawn
	if drawn and dir.length() > 0.01:
		_gun_pivot.basis = Basis.looking_at(dir.normalized(), Vector3.UP)


## Lança-chamas na mão no lugar da lança (ADR-54); `firing` acende a labareda do bico.
func show_torch(held: bool, firing: bool) -> void:
	if _torch_pivot == null:
		return
	_torch_pivot.visible = held and not _fallen
	if held:
		lance_pivot.visible = false
	_torch.set("firing", firing and held and not _fallen)


## Bico do lança-chamas no mundo (de onde sai a labareda).
func torch_nozzle() -> Vector3:
	if _torch != null and _torch.is_inside_tree():
		return _torch.to_global(TorchModel.NOZZLE)
	return global_position + Vector3.UP


func gun_kick() -> void:
	if _gun != null:
		_gun.call("kick")


## Golpe recebido: o piloto é jogado para trás (0 a 1) e torce para o lado do golpe
## (`side`: +1 golpe vindo da direita dele, −1 da esquerda), balançando como mola (ADR-39).
func knock(amount: float, side: float = 0.0) -> void:
	_knock = maxf(_knock, amount)
	_hit_amp = maxf(amount, 0.25)
	_hit_side = side
	_hit_t = 0.0


## Dano acumulado (0 a 1) no piloto e na moto.
func set_damage(rider_loss: float, bike_loss: float) -> void:
	var lost := clampi(floori(rider_loss * (_plates.size() + 1)), 0, _plates.size())
	for i in _plates.size():
		# O corpo pode já ter voado da moto e sumido (ADR-35).
		if is_instance_valid(_plates[i]):
			_plates[i].visible = i >= lost
	_smoke.emitting = bike_loss > 0.3
	_sparks.emitting = bike_loss > 0.6


## Derrota: o piloto tomba para trás e a moto deita.
func fall() -> void:
	_fallen = true


## Arrancado da moto (ADR-35): entrega o corpo (com a lança) para voar sozinho; a moto fica.
func detach_rider() -> Node3D:
	var body := rider_pivot
	rider_pivot = null
	if aura != null:
		aura.call("set_active", false)
	return body


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 4.0)
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("amount", _flash * 0.85)
	if rider_pivot == null:
		return
	_knock = maxf(0.0, _knock - delta * 1.8)
	_hit_t += delta
	if _fallen:
		_fall = minf(1.0, _fall + delta * 1.5)
	var back := _knock * 0.9 + _fall * 1.3
	# Mola amortecida: o tronco torce e volta, balançando algumas vezes.
	var spring := _hit_amp * exp(-5.0 * _hit_t) * cos(17.0 * _hit_t)
	var twist := -_hit_side * spring * 0.6
	var roll := -_hit_side * spring * 0.45
	rider_pivot.rotation = Vector3(back + absf(spring) * 0.15, twist, roll - _fall * 0.4)
	position.y = absf(spring) * 0.06
	rotation.z = _fall * 1.2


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
	LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([hips, chest]), PackedVector2Array([Vector2(0.17, 0.12), Vector2(0.2, 0.14)]), 8, 2.4), blue)
	# Peitoral de aço em lâminas e ombreira esquerda (caem com o dano).
	_plates.append(LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([hips.lerp(chest, 0.35) + Vector3(0, 0, -0.03), chest + Vector3(0, 0.02, -0.04)]),
			PackedVector2Array([Vector2(0.18, 0.13), Vector2(0.21, 0.15)]), 8, 2.6), steel))
	_plates.push_front(LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([Vector3(-0.2, 1.5, 0.05), Vector3(-0.27, 1.46, 0.0), Vector3(-0.3, 1.36, -0.02)]),
			PackedVector2Array([Vector2(0.08, 0.08), Vector2(0.12, 0.11), Vector2(0.09, 0.08)]), 8, 2.0), steel))
	# Ombreira direita e placa do braço (as primeiras a cair).
	_plates.push_front(LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([Vector3(0.2, 1.48, 0.05), Vector3(0.26, 1.44, 0.0), Vector3(0.28, 1.36, -0.02)]),
			PackedVector2Array([Vector2(0.07, 0.07), Vector2(0.1, 0.1), Vector2(0.08, 0.07)]), 8, 2.0), steel))
	# Capacete branco com viseira azul.
	var head := Vector3(0, 1.55, -0.08)
	LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([head + Vector3(0, 0, 0.15), head, head + Vector3(0, -0.02, -0.15)]),
			PackedVector2Array([Vector2(0.06, 0.06), Vector2(0.14, 0.15), Vector2(0.07, 0.07)]), 10, 2.0), white)
	LowPoly.part(_rider_body, LowPoly.box(head + Vector3(0, 0.0, -0.12), Vector3(0.2, 0.07, 0.04)), LowPoly.material(GLASS, 0.0, 0.4))
	# Braço direito no guidão, esquerdo de armadura segurando a lança.
	LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([Vector3(0.2, 1.45, 0.02), Vector3(0.3, 1.2, -0.25), Vector3(0.3, 1.0, -0.55)]),
			PackedVector2Array([Vector2(0.06, 0.06), Vector2(0.055, 0.05), Vector2(0.045, 0.04)]), 6, 2.0), blue)
	LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([Vector3(-0.27, 1.38, 0.0), Vector3(-0.45, 1.1, -0.05), LANCE_GRIP]),
			PackedVector2Array([Vector2(0.075, 0.07), Vector2(0.07, 0.065), Vector2(0.06, 0.055)]), 8, 2.4), steel)
	# Pernas: calça azul-marinho e botas brancas.
	for side: float in [-1.0, 1.0]:
		var knee := Vector3(side * 0.22, 0.88, -0.2)
		var foot := Vector3(side * 0.2, 0.5, 0.15)
		LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([hips + Vector3(side * 0.1, 0, 0), knee]),
				PackedVector2Array([Vector2(0.09, 0.09), Vector2(0.07, 0.07)]), 6, 2.0), navy)
		LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([knee, foot]), PackedVector2Array([Vector2(0.07, 0.07), Vector2(0.06, 0.06)]), 6, 2.0), white)
		LowPoly.part(_rider_body, LowPoly.box(foot + Vector3(0, -0.03, -0.05), Vector3(0.08, 0.06, 0.16)), rubber)


