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
	{"white": Color(0.88, 0.85, 0.76), "blue": Color(0.05, 0.22, 0.9), "navy": Color(0.08, 0.12, 0.34), "gold": Color(0.88, 0.7, 0.25)},
	{"white": Color(0.16, 0.17, 0.18), "blue": Color(0.03, 0.66, 0.24), "navy": Color(0.06, 0.16, 0.1), "gold": Color(0.75, 0.78, 0.8)},
	{"white": Color(0.85, 0.75, 0.3), "blue": Color(0.5, 0.08, 0.78), "navy": Color(0.2, 0.07, 0.3), "gold": Color(0.95, 0.95, 0.9)},
]
const RUBBER := Color(0.06, 0.06, 0.08)
const STEEL := Color(0.68, 0.7, 0.76)
const YELLOW := Color(1.0, 0.88, 0.35)
const GLASS := Color(0.25, 0.3, 0.75, 0.5)

const LANCE_GRIP := LanceState.HAND
const HIPS := Vector3(0, 1.05, 0.3)

const FRONT_AXLE := Vector3(0, 0.32, -0.72)
const REAR_AXLE := Vector3(0, 0.32, 0.72)
const LIVERY_SUN := preload("res://src/vehicle/livery/side_sun.png")
const LIVERY_BOLT := preload("res://src/vehicle/livery/side_bolt.png")
const LIVERY_MOON := preload("res://src/vehicle/livery/side_moon.png")
const LIVERY_FLAME := preload("res://src/vehicle/livery/side_flame.png")
const SPIN_MAX := 26.0  ## rad/s: acima disso os raios pareceriam parados na tela

var _wheels: Array = []  ## as duas rodas: giram com o quanto a moto andou
var _last_at := Vector3.INF

var palette: Dictionary = PALETTES[0]
## Visual de chefe (ADR-69): &"ariete" ou &"rainha" acrescentam peças próprias; vazio = rival comum.
var style: StringName = &""
var _boss_plates: Array[Node3D] = []  ## placas do Aríete que caem na fase 2
var _crown: Node3D  ## coroa de neon da Rainha (gira sobre o capacete)
var _crown_mat: StandardMaterial3D
var _cape: Array[MeshInstance3D] = []  ## segmentos da capa da Rainha
var _furnace_mat: StandardMaterial3D  ## brasa da fornalha do Aríete
var _boss_light: OmniLight3D
var _phase := 1
var _time := 0.0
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
	var navy := LowPoly.material(palette.navy, 0.0, 0.0, LowPoly.Finish.CLOTH)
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
	if style == &"sahur":
		_rider_sahur(rubber)
	else:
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
	match style:
		&"ariete":
			_build_ariete(gold, steel, rubber)
		&"rainha":
			_build_rainha(white, blue, gold)
	LowPoly.fuse(self, [], ink_color(), livery())
	LowPoly.fuse(_rider_body, _plates + _cape, ink_color())
	_add_flash_overlay(self)
	GroundShadow.attach(self, Vector2(1.5, 2.9), team_glow(palette.blue))


## Contorno de nanquim: preto de perto, na cor da equipe (escura) de longe (ADR-85).
func ink_color() -> Color:
	return (palette.blue as Color).lerp(Color.BLACK, 0.45)


## Pintura da equipe (ADR-85): cada paleta tem o seu emblema e o seu número.
func livery() -> Dictionary:
	var hue := (palette.blue as Color).h
	var tex := LIVERY_SUN
	if hue > 0.25 and hue < 0.5:
		tex = LIVERY_BOLT
	elif hue > 0.7 and hue < 0.92:
		tex = LIVERY_MOON
	elif hue < 0.15:
		tex = LIVERY_FLAME
	return {"livery": 1, "livery_tex": tex, "emblem": palette.gold, "team": palette.blue, "pale": palette.white}


## Pisca de golpe (ADR-39): uma camada sem luz por cima de toda a malha (menos a aura).
## Parada, ela é só o contorno de luz na cor da equipe (ADR-83), mais forte de longe.
const FLASH_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 team : source_color = vec4(1.0);
uniform float amount = 0.0;
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float far = smoothstep(6.0, 45.0, -VERTEX.z);
	float rim = clamp(edge * mix(0.6, 1.0, far) + far * 0.18, 0.0, 0.85);
	ALBEDO = mix(team.rgb, tint.rgb, clamp(amount * 1.5, 0.0, 1.0));
	ALPHA = max(rim, amount);
}
"""
var _flash_mat: ShaderMaterial
var _flash := 0.0


## A cor da equipe acesa: mesmo tom, clara e viva, para o contorno e o brilho no chão.
static func team_glow(color: Color) -> Color:
	return Color.from_hsv(color.h, clampf(color.s, 0.0, 0.8), 1.0)


func _add_flash_overlay(node: Node) -> void:
	if _flash_mat == null:
		var shader := ShaderCache.from_code(FLASH_SHADER)
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = shader
		_flash_mat.set_shader_parameter("team", team_glow(palette.blue))
	for child in node.get_children():
		if child == aura or child is MuzzleFlash or child.has_meta(&"ink"):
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
	_time += delta
	_animate_boss(delta)
	_spin_wheels(delta)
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


func _spin_wheels(delta: float) -> void:
	if delta <= 0.0:
		return
	var here := global_transform if is_inside_tree() else transform
	var at := here.origin
	if _last_at != Vector3.INF:
		var speed := (at - _last_at).dot(-here.basis.z.normalized()) / delta
		var turn := clampf(speed / BikeParts.WHEEL_R, -SPIN_MAX, SPIN_MAX) * delta
		for w: Node3D in _wheels:
			w.rotation.x -= turn
	_last_at = at


func _bike(white: Material, blue: Material, gold: Material, rubber: Material, steel: Material) -> void:
	var dark := LowPoly.material(Color(0.13, 0.13, 0.155), 0.55)
	var chrome := LowPoly.material(Color(0.8, 0.81, 0.85), 0.95)
	var plastic := LowPoly.material(Color(0.035, 0.035, 0.045))
	var ink := ink_color()
	_wheels = [BikeParts.wheel(self, FRONT_AXLE, 0.062, white, steel, dark, blue, ink), BikeParts.wheel(self, REAR_AXLE, 0.08, white, steel, dark, blue, ink)]
	BikeParts.fork(self, FRONT_AXLE, Vector3(0, 0.98, -0.55), chrome, steel, dark)
	for side: float in [-1.0, 1.0]:
		BikeParts.caliper(self, FRONT_AXLE + Vector3(side * 0.062, 0, 0), side, -0.45, gold, steel, Vector3(side * 0.1, 0.8, -0.58), rubber)
	BikeParts.caliper(self, REAR_AXLE + Vector3(0.082, 0, 0), 1.0, 2.6, gold, steel, Vector3(0.1, 0.55, 0.3), rubber)
	BikeParts.fender(self, FRONT_AXLE, 0.345, 0.085, 0.35, 2.75, white, steel)
	BikeParts.engine(self, steel, dark, gold)
	BikeParts.rear(self, REAR_AXLE, steel, dark, gold, rubber)
	BikeParts.radiator(self, Vector3(0, 0.52, -0.33), Vector2(0.3, 0.26), steel, plastic, 0.25)
	_fairing(white, blue, gold, plastic, steel)
	_tail(white, blue, plastic, steel, dark)
	_lights(plastic, steel)
	_controls(blue, plastic, rubber, steel)


## Carenagem da arte original: bico alto, lateral recortada em volta da roda, tanque largo. O sol, o
## número, as faixas e as linhas de painel vêm da pintura (`livery`).
func _fairing(white: Material, blue: Material, gold: Material, plastic: Material, steel: Material) -> void:
	LowPoly.painted(LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0.89, -0.5), Vector3(0, 0.9, -0.72), Vector3(0, 0.87, -0.9), Vector3(0, 0.835, -1.0), Vector3(0, 0.825, -1.03)]),
			PackedVector2Array([Vector2(0.2, 0.1), Vector2(0.25, 0.125), Vector2(0.225, 0.115), Vector2(0.185, 0.095), Vector2(0.165, 0.08)]), 10, 4.0), white))
	LowPoly.painted(LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0.88, -0.55), Vector3(0, 0.93, -0.36), Vector3(0, 0.94, -0.12), Vector3(0, 0.9, 0.06), Vector3(0, 0.87, 0.14)]),
			PackedVector2Array([Vector2(0.15, 0.09), Vector2(0.2, 0.125), Vector2(0.19, 0.125), Vector2(0.14, 0.09), Vector2(0.09, 0.05)]), 10, 2.7), white))
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 1.055, -0.24), Vector3.UP, PackedVector2Array([Vector2(0, 0.052), Vector2(0.008, 0.052), Vector2(0.012, 0.046), Vector2(0.012, 0.034), Vector2(0.018, 0.032), Vector2(0.018, 0)]), 16), steel)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0.36, 0.26), Vector3(0, 0.27, 0.0), Vector3(0, 0.28, -0.28), Vector3(0, 0.36, -0.4)]),
			PackedVector2Array([Vector2(0.14, 0.05), Vector2(0.19, 0.07), Vector2(0.18, 0.06), Vector2(0.14, 0.03)]), 10, 3.0), blue)
	var side_line := PackedVector2Array([Vector2(-0.98, 0.79), Vector2(-0.8, 0.94), Vector2(-0.56, 0.985), Vector2(-0.16, 0.89), Vector2(0.12, 0.74), Vector2(0.26, 0.62), Vector2(0.33, 0.34), Vector2(0.25, 0.225), Vector2(-0.24, 0.215),
			Vector2(-0.35, 0.29), Vector2(-0.39, 0.45), Vector2(-0.46, 0.57), Vector2(-0.58, 0.67), Vector2(-0.74, 0.715), Vector2(-0.93, 0.7)])
	for side: float in [-1.0, 1.0]:
		var lean := Basis(Vector3.BACK, side * 0.07)
		LowPoly.painted(LowPoly.part(self, LowPoly.plate(side_line, 0.034, 0.011, Transform3D(lean * LowPoly.SIDE, Vector3(side * 0.232 - side * 0.04, 0, 0))), blue))
		# Entrada de ar com grade, no alto da lateral, e o defletor embaixo.
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(-0.72, 0.82), Vector2(-0.6, 0.86), Vector2(-0.42, 0.83), Vector2(-0.5, 0.77), Vector2(-0.68, 0.76)]), 0.012, 0.003, Transform3D(LowPoly.SIDE, Vector3(side * 0.243, 0, 0))), plastic)
		for k in 3:
			LowPoly.part(self, LowPoly.box(Vector3(side * 0.249, 0.835 - 0.02 * k, -0.57 + 0.012 * k), Vector3(0.006, 0.006, 0.19 - 0.02 * k), Basis(Vector3.RIGHT, 0.05)), steel)
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.28, 0.21), Vector2(-0.26, 0.2), Vector2(-0.33, 0.27), Vector2(-0.24, 0.235), Vector2(0.2, 0.245)]), 0.03, 0.006, Transform3D(LowPoly.SIDE, Vector3(side * 0.226, 0, 0))), plastic)
		for at: Vector2 in [Vector2(-0.3, 0.32), Vector2(0.27, 0.36), Vector2(0.2, 0.62), Vector2(-0.14, 0.84), Vector2(-0.86, 0.8)]:
			LowPoly.part(self, LowPoly.bolt(Vector3(side * (0.212 + (at.y * 0.07 - 0.0) * -1.0 + 0.044), at.y, at.x), Vector3(side, 0, 0), 0.009, 0.005), gold)


## Banco de couro costurado, rabeta alta com número e os dois escapes quadrados embaixo dela.
func _tail(white: Material, blue: Material, plastic: Material, steel: Material, dark: Material) -> void:
	for k in 6:
		var z := 0.1 + 0.066 * k
		LowPoly.part(self, LowPoly.box(Vector3(0, 0.945 + 0.006 * k, z), Vector3(0.25 - 0.006 * absf(k - 2.0), 0.075, 0.062)), plastic)
	LowPoly.part(self, LowPoly.box(Vector3(0, 1.045, 0.5), Vector3(0.21, 0.13, 0.05), Basis(Vector3.RIGHT, 0.35)), plastic)
	LowPoly.painted(LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0.88, 0.05), Vector3(0, 0.88, 0.35), Vector3(0, 0.95, 0.58), Vector3(0, 0.985, 0.82), Vector3(0, 1.0, 1.02), Vector3(0, 1.0, 1.06)]),
			PackedVector2Array([Vector2(0.13, 0.05), Vector2(0.15, 0.07), Vector2(0.145, 0.11), Vector2(0.125, 0.095), Vector2(0.1, 0.06), Vector2(0.08, 0.045)]), 10, 3.4), white))
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.81, 0.62), Vector3(0.12, 0.05, 0.4), Basis(Vector3.RIGHT, -0.16)), dark)
	for side: float in [-1.0, 1.0]:
		# Coletor que sai do motor, sobe e entra no escape quadrado.
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(side * 0.1, 0.62, -0.16), Vector3(side * 0.15, 0.42, -0.24), Vector3(side * 0.16, 0.3, -0.05), Vector3(side * 0.165, 0.38, 0.26), Vector3(side * 0.17, 0.66, 0.42), Vector3(side * 0.165, 0.76, 0.58)]),
				PackedVector2Array([Vector2.ONE * 0.026, Vector2.ONE * 0.027, Vector2.ONE * 0.028, Vector2.ONE * 0.03, Vector2.ONE * 0.034, Vector2.ONE * 0.04]), 8), steel)
		var xf := Transform3D(Basis(Vector3.RIGHT, 0.09), Vector3(side * 0.16, 0.79, 0.84))
		LowPoly.part(self, LowPoly.box(xf.origin, Vector3(0.105, 0.09, 0.42), xf.basis), steel)
		for z: float in [-0.16, 0.12, 0.2]:
			LowPoly.part(self, LowPoly.box(xf * Vector3(0, 0, z), Vector3(0.112, 0.097, 0.014), xf.basis), dark)
		LowPoly.part(self, LowPoly.box(xf * Vector3(0, 0, 0.2095), Vector3(0.078, 0.062, 0.006), xf.basis), LowPoly.material(Color(0.008, 0.008, 0.01)))
		LowPoly.part(self, LowPoly.box(xf * Vector3(side * 0.054, 0, -0.02), Vector3(0.004, 0.05, 0.2), xf.basis), dark)
		LowPoly.part(self, LowPoly.bolt(Vector3(side * 0.135, 0.93, 0.66), Vector3(side, 0, 0), 0.009, 0.005), steel)
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.98, 0.9), Vector2(1.1, 0.68), Vector2(1.09, 0.66), Vector2(0.94, 0.86)]), 0.13, 0.004, Transform3D(LowPoly.SIDE, Vector3.ZERO)), plastic)


## Faróis duplos com aro, piscas, lanterna, filetes acesos e o para-brisa com friso.
func _lights(plastic: Material, steel: Material) -> void:
	var lamp := LowPoly.material(YELLOW, 0.0, 2.2)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 0.08, 0.83, -1.04)
		LowPoly.part(self, LowPoly.lathe(at, Vector3(0, -0.05, -1), PackedVector2Array([Vector2(-0.05, 0.072), Vector2(0.034, 0.075), Vector2(0.04, 0.071), Vector2(0.04, 0.062), Vector2(0.024, 0.06)]), 20), plastic)
		LowPoly.part(self, LowPoly.lathe(at, Vector3(0, -0.05, -1), PackedVector2Array([Vector2(0.022, 0.061), Vector2(0.032, 0.045), Vector2(0.037, 0.02), Vector2(0.038, 0)]), 18), lamp)
		LowPoly.part(self, LowPoly.box(at + Vector3(0, 0, -0.04), Vector3(0.115, 0.004, 0.004)), steel)
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.262, 0.78, -0.66), Vector3(0.018, 0.03, 0.075)), LowPoly.material(Color(1.0, 0.5, 0.1), 0.0, 1.2))
	# Queixo da carenagem com entrada de ar, e o friso claro que separa os faróis.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.83, -1.045), Vector3(0.012, 0.1, 0.03)), steel)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.745, -0.96), Vector3(0.26, 0.05, 0.12), Basis(Vector3.RIGHT, -0.35)), plastic)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.99, 1.065), Vector3(0.14, 0.034, 0.012)), LowPoly.material(Color(1.0, 0.12, 0.1), 0.0, 2.4))
	var neon := LowPoly.material(team_glow(palette.blue), 0.0, 1.6)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.243, 0.222, 0.0), Vector3(0.008, 0.01, 0.46)), neon)
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.118, 1.02, 0.9), Vector3(0.008, 0.008, 0.26), Basis(Vector3.RIGHT, -0.05)), neon)
	LowPoly.part(self, LowPoly.curved_panel(Vector3(0, 0.985, -0.88), Vector3(0, 1.2, -0.62), 0.2, 0.13, 0.12, 8), LowPoly.material(GLASS))
	var rim := PackedVector3Array()
	var rim_r := PackedVector2Array()
	for i in 9:
		var u := i / 8.0 * 2.0 - 1.0
		rim.append(Vector3(u * 0.13, 1.2, -0.62 - 0.12 * (1.0 - u * u)))
		rim_r.append(Vector2.ONE * 0.0055)
	LowPoly.part(self, LowPoly.tube(rim, rim_r, 6), plastic)


## Guidão, manetes, reservatórios, cabos e retrovisores.
func _controls(blue: Material, plastic: Material, rubber: Material, steel: Material) -> void:
	for side: float in [-1.0, 1.0]:
		var root := Vector3(side * 0.12, 1.0, -0.56)
		var tip := Vector3(side * 0.4, 0.98, -0.52)
		var dir := (tip - root).normalized()
		LowPoly.part(self, LowPoly.lathe(root, dir, PackedVector2Array([Vector2(0, 0.013), Vector2(0.14, 0.013), Vector2(0.142, 0.021), Vector2(0.158, 0.021), Vector2(0.16, 0.019), Vector2(0.26, 0.019), Vector2(0.262, 0.022), Vector2(0.282, 0.022), Vector2(0.284, 0)]), 12), rubber)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([root + dir * 0.13 + Vector3(0, 0.01, -0.025), root + dir * 0.17 + Vector3(0, 0.008, -0.055), root + dir * 0.28 + Vector3(0, 0.0, -0.05)]), PackedVector2Array([Vector2(0.007, 0.004), Vector2(0.006, 0.004), Vector2(0.004, 0.003)]), 6), steel)
		LowPoly.part(self, LowPoly.lathe(root + dir * 0.09 + Vector3(0, 0.02, -0.02), Vector3.UP, PackedVector2Array([Vector2(0, 0.0), Vector2(0, 0.017), Vector2(0.03, 0.017), Vector2(0.032, 0.02), Vector2(0.038, 0.02), Vector2(0.038, 0)]), 12), plastic)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([root + dir * 0.12 + Vector3(0, 0.01, -0.03), Vector3(side * 0.16, 1.03, -0.72), Vector3(side * 0.08, 0.9, -0.7)]), PackedVector2Array([Vector2.ONE * 0.006, Vector2.ONE * 0.006, Vector2.ONE * 0.006]), 6), plastic)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(side * 0.21, 0.97, -0.76), Vector3(side * 0.29, 1.05, -0.74), Vector3(side * 0.33, 1.08, -0.72)]), PackedVector2Array([Vector2(0.012, 0.009), Vector2(0.009, 0.008), Vector2(0.008, 0.008)]), 6), plastic)
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(-0.07, -0.022), Vector2(-0.05, 0.034), Vector2(0.05, 0.034), Vector2(0.068, 0.0), Vector2(0.04, -0.034), Vector2(-0.045, -0.034)]), 0.035, 0.011, Transform3D(Basis.IDENTITY, Vector3(side * 0.36, 1.1, -0.72))), blue)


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
	# Capacete branco, viseira escura com filete aceso, queixeira e crista na cor da equipe.
	var head := Vector3(0, 1.57, -0.08)
	LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([head + Vector3(0, 0, 0.17), head + Vector3(0, 0.01, 0.12), head + Vector3(0, 0.01, 0.03),
			head + Vector3(0, 0, -0.07), head + Vector3(0, -0.015, -0.14), head + Vector3(0, -0.03, -0.17)]),
			PackedVector2Array([Vector2(0.05, 0.06), Vector2(0.11, 0.125), Vector2(0.14, 0.155), Vector2(0.135, 0.145), Vector2(0.095, 0.1), Vector2(0.05, 0.05)]), 10, 2.2), white)
	# Viseira larga e saltada, presa por dois pivôs dourados, e gola de couro.
	LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([head + Vector3(0, 0.025, 0.0), head + Vector3(0, 0.022, -0.09), head + Vector3(0, 0.014, -0.15), head + Vector3(0, 0.008, -0.182)]),
			PackedVector2Array([Vector2(0.1445, 0.05), Vector2(0.139, 0.055), Vector2(0.112, 0.052), Vector2(0.075, 0.042)]), 10, 3.2), LowPoly.material(Color(0.07, 0.08, 0.16), 0.9))
	for side: float in [-1.0, 1.0]:  # respiros da queixeira
		LowPoly.part(_rider_body, LowPoly.box(head + Vector3(side * 0.05, -0.062, -0.148), Vector3(0.045, 0.012, 0.014), Basis(Vector3.UP, side * -0.6) * Basis(Vector3.BACK, side * 0.35)), rubber)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_rider_body, LowPoly.lathe(head + Vector3(side * 0.138, 0.02, -0.015), Vector3(side, 0, 0), PackedVector2Array([Vector2(0, 0.032), Vector2(0.01, 0.03), Vector2(0.013, 0.022), Vector2(0.013, 0)]), 14), LowPoly.material(palette.gold, 0.8))
		LowPoly.part(_rider_body, LowPoly.box(head + Vector3(side * 0.07, 0.125, -0.02), Vector3(0.03, 0.02, 0.09), Basis(Vector3.RIGHT, -0.25) * Basis(Vector3.BACK, side * -0.5)), rubber)
	LowPoly.part(_rider_body, LowPoly.lathe(Vector3(0, 1.43, -0.01), Vector3(0, 1, -0.3), PackedVector2Array([Vector2(0, 0.12), Vector2(0.015, 0.128), Vector2(0.035, 0.126), Vector2(0.05, 0.11)]), 16), rubber)
	LowPoly.part(_rider_body, LowPoly.box(head + Vector3(0, 0.07, -0.158), Vector3(0.12, 0.01, 0.012)), LowPoly.material(team_glow(palette.blue), 0.0, 1.6))
	LowPoly.part(_rider_body, LowPoly.box(head + Vector3(0, 0.15, 0.03), Vector3(0.03, 0.045, 0.22)), blue)
	LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([hips + Vector3(0, -0.02, 0), hips + Vector3(0, 0.05, -0.03)]),
			PackedVector2Array([Vector2(0.18, 0.13), Vector2(0.18, 0.13)]), 8, 2.4), rubber)  # cinto
	LowPoly.part(_rider_body, LowPoly.box(Vector3(0.3, 0.99, -0.57), Vector3(0.09, 0.08, 0.11)), rubber)
	# Costas do casaco: faixas claras, fivelas do cinto e luva de punho largo.
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_rider_body, LowPoly.box(Vector3(side * 0.075, 1.27, 0.29), Vector3(0.03, 0.34, 0.012), Basis(Vector3.RIGHT, -0.68)), white)
		LowPoly.part(_rider_body, LowPoly.box(Vector3(side * 0.12, 1.07, 0.16), Vector3(0.045, 0.05, 0.02)), steel)
		LowPoly.part(_rider_body, LowPoly.lathe(Vector3(side * 0.22, 0.88, -0.225), Vector3(side * 0.1, 0.15, -1), PackedVector2Array([Vector2(0, 0.075), Vector2(0.03, 0.072), Vector2(0.05, 0.045), Vector2(0.055, 0)]), 14), steel)
	LowPoly.part(_rider_body, LowPoly.lathe(Vector3(0.3, 1.055, -0.47), Vector3(0, -0.6, -1), PackedVector2Array([Vector2(0, 0.062), Vector2(0.012, 0.066), Vector2(0.07, 0.05), Vector2(0.075, 0.03)]), 14), rubber)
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




# --- Visual dos chefes (ADR-69) -----------------------------------------------------------------

## O ARÍETE: um aríete de cerco sobre rodas. Cabeça de carneiro de bronze com chifres enrolados
## na frente, placas pretas rebitadas nos flancos (caem na fase 2), fornalha acesa atrás,
## capacete com chifres e ombreiras enormes. Tudo 15% maior que uma moto comum.
func _build_ariete(gold: Material, steel: Material, rubber: Material) -> void:
	scale = Vector3.ONE * 1.15
	var bronze := LowPoly.material(palette.blue.lightened(0.15), 0.7)
	var iron := LowPoly.material(Color(0.1, 0.1, 0.11), 0.6)
	# Cabeça do aríete: cunha de bronze à frente do garfo, com testa reforçada.
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0.78, -0.95), Vector3(0, 0.74, -1.35), Vector3(0, 0.66, -1.62)]),
			PackedVector2Array([Vector2(0.24, 0.26), Vector2(0.22, 0.22), Vector2(0.12, 0.14)]), 8, 1.4), bronze)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.66, -1.66), Vector3(0.3, 0.22, 0.08)), iron)
	# Chifres enrolados para os lados e para trás.
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		var radii := PackedVector2Array()
		for k in 9:
			var t := k / 8.0
			var a := t * 4.2
			pts.append(Vector3(side * (0.18 + 0.16 * sin(a) + 0.12 * t), 0.86 + 0.18 * cos(a) - 0.1 * t, -1.3 + 0.2 * t - 0.12 * sin(a)))
			radii.append(Vector2.ONE * lerpf(0.075, 0.02, t))
		LowPoly.part(self, LowPoly.tube(pts, radii, 6, 2.0), gold)
	# Placas pretas rebitadas nos flancos: caem na fase 2.
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var plate := Node3D.new()
			plate.position = Vector3(side * 0.31, 0.72, -0.55 + 0.45 * k)
			add_child(plate)
			LowPoly.part(plate, LowPoly.box(Vector3.ZERO, Vector3(0.05, 0.36, 0.42), Basis(Vector3.FORWARD, side * 0.12)), iron)
			for r in 2:
				LowPoly.part(plate, LowPoly.box(Vector3(side * 0.03, 0.1 - 0.2 * r, 0.0), Vector3(0.03, 0.04, 0.04)), gold)
			_boss_plates.append(plate)
	# Fornalha atrás: grade de ferro e brasa.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.75, 1.0), Vector3(0.34, 0.3, 0.22)), iron)
	_furnace_mat = LowPoly.material(Color(1.0, 0.45, 0.1), 0.0, 3.0)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.75, 1.115), Vector3(0.24, 0.18, 0.02)), _furnace_mat)
	for k in 3:
		LowPoly.part(self, LowPoly.box(Vector3(-0.08 + 0.08 * k, 0.75, 1.125), Vector3(0.02, 0.22, 0.02)), iron)
	# Chifres no capacete e ombreiras grandes.
	var head := Vector3(0, 1.55, -0.08)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([head + Vector3(side * 0.12, 0.06, 0.0), head + Vector3(side * 0.28, 0.14, 0.02),
				head + Vector3(side * 0.34, 0.3, -0.06)]), PackedVector2Array([Vector2(0.045, 0.045), Vector2(0.035, 0.035), Vector2(0.01, 0.01)]), 6, 2.0), gold)
		LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([Vector3(side * 0.18, 1.5, 0.06), Vector3(side * 0.32, 1.47, 0.02), Vector3(side * 0.38, 1.33, 0.0)]),
				PackedVector2Array([Vector2(0.1, 0.1), Vector2(0.16, 0.15), Vector2(0.12, 0.1)]), 8, 2.0), iron)
	_boss_light = _make_boss_light(Color(1.0, 0.55, 0.2), Vector3(0, 1.1, 1.3))


## A RAINHA: realeza de corrida. Coroa de neon magenta flutuando sobre o capacete (gira),
## capa longa que tremula atrás, asas brancas com filete dourado na carenagem e um brilho magenta.
func _build_rainha(white: Material, blue: Material, gold: Material) -> void:
	_crown_mat = LowPoly.material(Color(1.0, 0.3, 0.75), 0.0, 1.4)
	_crown = Node3D.new()
	_crown.position = Vector3(0, 1.86, -0.08)
	_rider_body.add_child(_crown)
	for k in 7:
		var a := TAU * k / 7.0
		var base := Vector3(cos(a) * 0.17, 0.0, sin(a) * 0.17)
		LowPoly.part(_crown, LowPoly.frustum(base, base + Vector3(0, 0.12 + 0.06 * (k % 2), 0), 0.03, 0.005, 4), _crown_mat)
	LowPoly.part(_crown, LowPoly.tube(PackedVector3Array([Vector3(0, -0.02, 0), Vector3(0, 0.02, 0)]),
			PackedVector2Array([Vector2(0.19, 0.19), Vector2(0.19, 0.19)]), 14, 2.0, Vector3.FORWARD), _crown_mat)
	# Capa: tiras do ombro até depois da garupa, animadas no _process.
	var cape_mat := LowPoly.material(palette.blue, 0.0, 0.0, LowPoly.Finish.CLOTH)
	for k in 6:
		var seg := LowPoly.part(_rider_body, LowPoly.box(Vector3(0, -0.12, 0), Vector3(0.46 - 0.03 * k, 0.26, 0.025)), cape_mat)
		seg.position = Vector3(0, 1.48 - 0.12 * k, 0.12 + 0.22 * k)
		_cape.append(seg)
	# Asas na carenagem.
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.42, 0.86, -0.25), Vector3(0.36, 0.03, 0.7),
				Basis(Vector3.FORWARD, side * 0.35) * Basis(Vector3.UP, side * 0.35)), white)
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.56, 0.93, -0.38), Vector3(0.12, 0.035, 0.6),
				Basis(Vector3.FORWARD, side * 0.35) * Basis(Vector3.UP, side * 0.35)), gold)
	# Joia no capacete.
	LowPoly.part(_rider_body, LowPoly.box(Vector3(0, 1.66, -0.2), Vector3(0.05, 0.05, 0.05), Basis(Vector3.FORWARD, PI / 4)), _crown_mat)
	_boss_light = _make_boss_light(Color(1.0, 0.3, 0.75), Vector3(0, 1.9, 0.0))


## TUNG TUNG TUNG SAHUR (ADR-71): o tronco de madeira com cara, braços e pernas de graveto. O
## bastão é a "espada" dele (BatModel, preso à moto pelo rival_bike).
func _rider_sahur(rubber: Material) -> void:
	var wood := LowPoly.material(Color(0.82, 0.6, 0.36))
	var grain := LowPoly.material(Color(0.6, 0.4, 0.22))
	var dark := LowPoly.material(Color(0.08, 0.06, 0.05))
	var eye := LowPoly.material(Color(0.97, 0.96, 0.92))
	var hips := Vector3(0, 0.98, 0.3)
	var top := Vector3(0, 1.92, 0.02)
	# O tronco, um pouco inclinado para a frente, e o topo com os anéis da madeira.
	LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([hips, hips.lerp(top, 0.5), top]),
			PackedVector2Array([Vector2.ONE * 0.2, Vector2.ONE * 0.22, Vector2.ONE * 0.21]), 10, 2.0), wood)
	var up := (top - hips).normalized()
	LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([top, top + up * 0.012]),
			PackedVector2Array([Vector2.ONE * 0.17, Vector2.ONE * 0.17]), 10, 2.0, Vector3.FORWARD), grain)
	LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([top + up * 0.012, top + up * 0.02]),
			PackedVector2Array([Vector2.ONE * 0.09, Vector2.ONE * 0.09]), 10, 2.0, Vector3.FORWARD), wood)
	for y: float in [1.2, 1.75]:  # veios em volta
		var c := hips.lerp(top, (y - hips.y) / (top.y - hips.y))
		LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([c - up * 0.01, c + up * 0.01]),
				PackedVector2Array([Vector2.ONE * 0.225, Vector2.ONE * 0.225]), 10, 2.0), grain)
	# A cara: olhos grandes arregalados, pupilas, sobrancelhas grossas e a boca reta.
	var face_z := -0.13
	for side: float in [-1.0, 1.0]:
		var e := Vector3(side * 0.085, 1.63, face_z)
		LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([e + Vector3(0, 0, 0.03), e]),
				PackedVector2Array([Vector2.ONE * 0.06, Vector2.ONE * 0.06]), 10, 2.0, Vector3.UP), eye)
		LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([e, e - Vector3(0, 0, 0.012)]),
				PackedVector2Array([Vector2.ONE * 0.028, Vector2.ONE * 0.028]), 8, 2.0, Vector3.UP), dark)
		LowPoly.part(_rider_body, LowPoly.box(e + Vector3(side * 0.01, 0.085, -0.005), Vector3(0.1, 0.022, 0.02),
				Basis(Vector3.BACK, side * 0.25)), dark)
	LowPoly.part(_rider_body, LowPoly.box(Vector3(0, 1.53, face_z - 0.005), Vector3(0.035, 0.05, 0.03)), grain)  # nariz
	LowPoly.part(_rider_body, LowPoly.box(Vector3(0, 1.45, face_z + 0.01), Vector3(0.15, 0.02, 0.02)), dark)  # boca
	# Braços de graveto: o direito no guidão, o esquerdo na mão do bastão.
	LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([Vector3(0.2, 1.45, 0.08), Vector3(0.32, 1.2, -0.25), Vector3(0.3, 1.0, -0.55)]),
			PackedVector2Array([Vector2.ONE * 0.03, Vector2.ONE * 0.028, Vector2.ONE * 0.025]), 5), wood)
	LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([Vector3(-0.2, 1.45, 0.08), Vector3(-0.38, 1.15, -0.1), Vector3(-0.45, 0.88, -0.38)]),
			PackedVector2Array([Vector2.ONE * 0.03, Vector2.ONE * 0.028, Vector2.ONE * 0.025]), 5), wood)
	# Pernas de graveto e pezinhos.
	for side: float in [-1.0, 1.0]:
		var knee := Vector3(side * 0.22, 0.88, -0.2)
		var foot := Vector3(side * 0.2, 0.5, 0.15)
		LowPoly.part(_rider_body, LowPoly.tube(PackedVector3Array([hips + Vector3(side * 0.1, 0.02, 0), knee, foot]),
				PackedVector2Array([Vector2.ONE * 0.035, Vector2.ONE * 0.03, Vector2.ONE * 0.03]), 5), wood)
		LowPoly.part(_rider_body, LowPoly.box(foot + Vector3(0, -0.03, -0.05), Vector3(0.07, 0.05, 0.14)), rubber)


func _make_boss_light(color: Color, at: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 1.4
	l.omni_range = 6.0
	l.position = at
	l.shadow_enabled = false
	add_child(l)
	return l


## Fase 2 (ADR-69): o Aríete perde as placas (voam para os lados) e a fornalha ruge; a coroa
## da Rainha fica vermelha e gira mais rápido.
func set_phase(phase: int) -> void:
	if phase == _phase:
		return
	_phase = phase
	if style == &"ariete" and phase >= 2:
		var falling := preload("res://src/weapons/falling_part.gd")
		for plate in _boss_plates:
			if not is_instance_valid(plate) or not plate.is_inside_tree():
				continue
			var xf := plate.global_transform
			var part: Node3D = falling.new()
			plate.get_parent().remove_child(plate)
			for child in plate.get_children():
				child.owner = null
			part.add_child(plate)
			plate.transform = Transform3D.IDENTITY
			get_tree().current_scene.add_child(part)
			part.global_transform = xf
			part.set("velocity", global_transform.basis.x * signf(plate.position.x) * 4.0 + Vector3.UP * 4.0)
			part.set("life", 2.5)
		_boss_plates.clear()
		if _furnace_mat != null:
			_furnace_mat.albedo_color = Color(1.0, 0.25, 0.05)
			_furnace_mat.emission_energy_multiplier = 6.0
		if _boss_light != null:
			_boss_light.light_energy = 2.5
	elif style == &"rainha" and phase >= 2:
		if _crown_mat != null:
			_crown_mat.albedo_color = Color(1.0, 0.12, 0.12)
			_crown_mat.emission = Color(1.0, 0.12, 0.12)
		if _boss_light != null:
			_boss_light.light_color = Color(1.0, 0.15, 0.2)
			_boss_light.light_energy = 2.2


func _animate_boss(_delta: float) -> void:
	# A coroa e a capa vão com o corpo quando a Rainha cai.
	if is_instance_valid(_crown):
		_crown.rotation.y = _time * (1.2 if _phase == 1 else 4.0)
		_crown.position.y = 1.86 + sin(_time * 2.5) * 0.02
	for k in _cape.size():
		if not is_instance_valid(_cape[k]):
			break
		_cape[k].rotation.x = 0.5 + 0.12 * k + sin(_time * 9.0 - k * 0.9) * 0.12 * (k + 1) / _cape.size()
	if _furnace_mat != null:
		_furnace_mat.emission_energy_multiplier = (3.0 if _phase == 1 else 6.0) * (0.75 + 0.25 * sin(_time * 13.0))
