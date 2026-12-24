extends Node3D
## Lança de justa (ADR-17, ADR-20) na paleta da Ren: coto atrás da mão (passa sob o braço),
## empunhadura em couro, vamplate de aço com aro dourado, haste afunilada em faixas
## vermelhas e brancas e ponta de aço. Origem = mão; a lança aponta para −Z.

const INK := Color(0.02, 0.015, 0.03)  ## contorno
const LENGTH := 4.55  ## da mão à ponta (alcance do ADR-17)
const BREAK_AT := 1.2  ## m: onde a lança parte (LanceState.BROKEN_LENGTH)
## Cores da equipe: faixas da haste e vamplate (padrão: Ren).
var primary := Color(0.6, 0.1, 0.12)
var secondary := Color(0.9, 0.85, 0.75)
var shaft_end := 4.15  ## m: onde a haste acaba e começa a ponta; menor só na tela de início (ADR-96)
## Brilho ao longo da haste (ADR-27): vermelho baixando, dourado com o capacete na mira.
var _attack_glow: MeshInstance3D
var _glow_mat: StandardMaterial3D
## Parte além do toco: some quando a lança quebra (sobra um toco lascado).
var _far: Node3D
var _stub: Node3D
const SLIDE := 0.7  ## m que a mão leva a lança na estocada; o resto a haste estica (ADR-119)


## Haste telescópica: a parte da frente se estica `m` metros além do comprimento normal.
func extend(m: float) -> void:
	if _far == null:
		return
	var k := (LENGTH - BREAK_AT + maxf(0.0, m)) / (LENGTH - BREAK_AT)
	_far.scale.z = k
	_far.position.z = BREAK_AT * (k - 1.0)


const LEATHER := Color(0.2, 0.12, 0.08)
const STEEL := Color(0.7, 0.72, 0.78)
const GOLD := Color(0.86, 0.68, 0.28)


func _ready() -> void:
	var red := LowPoly.material(primary)
	var white := LowPoly.material(secondary)
	var leather := LowPoly.material(LEATHER, 0.0, 0.0, LowPoly.Finish.RUBBER)
	var steel := LowPoly.material(STEEL, 0.85)
	var gold := LowPoly.material(GOLD, 0.7)
	# Coto traseiro com anéis e contrapeso torneado.
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0, 0.74), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.034), Vector2(0.3, 0.037), Vector2(0.304, 0.042), Vector2(0.318, 0.042), Vector2(0.322, 0.037), Vector2(0.62, 0.04)]), 20), red)
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0, 0.73), Vector3.BACK, PackedVector2Array([Vector2(0, 0.036), Vector2(0.004, 0.046), Vector2(0.018, 0.048), Vector2(0.022, 0.04), Vector2(0.03, 0.04), Vector2(0.036, 0.05), Vector2(0.056, 0.05), Vector2(0.076, 0.03), Vector2(0.082, 0)]), 20), steel)
	for z: float in [0.6, 0.16]:
		LowPoly.part(self, _ring(z, 0.0415, 0.012), gold)
	# Empunhadura: tira de couro enrolada entre dois anéis de aço.
	var wrap := PackedVector2Array([Vector2(-0.1, 0.038)])
	for i in 9:
		var z := -0.1 + i * 0.0222
		wrap.append(Vector2(z + 0.003, 0.0445))
		wrap.append(Vector2(z + 0.018, 0.0435))
		wrap.append(Vector2(z + 0.0222, 0.0405))
	LowPoly.part(self, LowPoly.lathe(Vector3.ZERO, Vector3.FORWARD, wrap, 20), leather)
	for z: float in [0.106, -0.106]:
		LowPoly.part(self, _ring(z, 0.0475, 0.012), steel)
	# Vamplate: sino que protege a mão, com aba virada de aço, friso dourado e rebites.
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0, -0.116), Vector3.FORWARD, PackedVector2Array([Vector2(0.01, 0.112), Vector2(0.0, 0.122), Vector2(0.006, 0.122), Vector2(0.03, 0.108), Vector2(0.07, 0.092), Vector2(0.12, 0.075), Vector2(0.17, 0.06), Vector2(0.22, 0.052), Vector2(0.27, 0.05)]), 28), red, "Vamplate")
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0, -0.112), Vector3.FORWARD, PackedVector2Array([Vector2(0.004, 0.11), Vector2(-0.002, 0.123), Vector2(0.004, 0.129), Vector2(0.012, 0.127), Vector2(0.016, 0.118)]), 28), steel)
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0, -0.112), Vector3.FORWARD, PackedVector2Array([Vector2(0.03, 0.118), Vector2(0.0, 0.05), Vector2(0.0, 0.04)]), 20), steel)  # forro
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0, -0.17), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.098), Vector2(0.002, 0.1005), Vector2(0.01, 0.097), Vector2(0.012, 0.092)]), 28), gold)
	LowPoly.part(self, _ring(-0.312, 0.063, 0.016), gold)
	for k in 10:
		var out := Vector3(cos(k * TAU / 10.0), sin(k * TAU / 10.0), 0.0)
		LowPoly.part(self, LowPoly.bolt(Vector3(0, 0, -0.142) + out * 0.1095, (out + Vector3(0, 0, -0.55)).normalized(), 0.0055, 0.004), gold)
	_far = Node3D.new()
	_far.name = "Far"
	add_child(_far)
	# Haste afunilada em faixas alternadas (lembram a espiral das lanças de torneio), com caneluras e
	# um filete dourado em cada emenda.
	var start := 0.38
	var end := shaft_end
	var bands := clampi(roundi((end - start) * 2.65), 4, 10)
	for i in bands:
		var z0 := -lerpf(start, end, float(i) / bands)
		var z1 := -lerpf(start, end, float(i + 1) / bands)
		var r0 := lerpf(0.05, 0.022, float(i) / bands)
		var r1 := lerpf(0.05, 0.022, float(i + 1) / bands)
		var holder: Node3D = self if z1 > -BREAK_AT else _far
		LowPoly.part(holder, _fluted(z0, z1, r0, r1, float(i)), red if i % 2 == 0 else white)
		LowPoly.part(holder, _ring(z0, r0 + 0.002, 0.01), gold)
	# Colar e ponta de aço: soquete parafusado e a coroa de três garras das lanças de torneio.
	LowPoly.part(_far, LowPoly.lathe(Vector3(0, 0, -end + 0.03), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.024), Vector2(0.003, 0.03), Vector2(0.03, 0.03), Vector2(0.034, 0.026), Vector2(0.06, 0.026), Vector2(0.064, 0.032), Vector2(0.08, 0.032), Vector2(0.084, 0.022)]), 16), gold)
	LowPoly.part(_far, LowPoly.lathe(Vector3(0, 0, -end - 0.05), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.028), Vector2(0.03, 0.03), Vector2(0.06, 0.022), Vector2(0.2, 0.013), Vector2(0.35, 0.0)]), 12), steel, "Tip")
	for k in 3:
		var b := Basis(Vector3.FORWARD, TAU * k / 3.0)
		LowPoly.part(_far, LowPoly.plate(PackedVector2Array([Vector2(-end - 0.05, 0.02), Vector2(-end - 0.06, 0.044), Vector2(-end - 0.11, 0.05), Vector2(-end - 0.19, 0.03), Vector2(-end - 0.12, 0.034), Vector2(-end - 0.09, 0.02)]), 0.012, 0.003,
				Transform3D(b * LowPoly.SIDE, Vector3.ZERO)), steel)
	# Toco lascado: farpas claras saindo do corte.
	_stub = Node3D.new()
	add_child(_stub)
	var wood := LowPoly.material(Color(0.85, 0.72, 0.5), 0.0, 0.0, LowPoly.Finish.WOOD)
	for k in 9:
		var a := TAU * k / 9.0 + 0.4
		var out := Vector3(cos(a), sin(a), 0.0)
		var base := out * (0.012 + 0.014 * (k % 3) / 2.0) + Vector3(0, 0, -1.1)
		LowPoly.part(_stub, LowPoly.frustum(base, base + out * 0.03 * ((k * 7) % 5) / 4.0 + Vector3(0, 0, -0.1 - 0.05 * ((k * 5) % 4)), 0.014, 0.001, 4), wood)
	LowPoly.fuse(self, [], INK)
	LowPoly.fuse(_far, [], INK)
	LowPoly.fuse(_stub)
	_stub.visible = false
	# Brilho: envoltório aceso ao longo da haste.
	_glow_mat = LowPoly.material(Color(1.0, 0.15, 0.1, 0.45), 0.0, 2.5)
	_attack_glow = LowPoly.part(_far, LowPoly.frustum(Vector3(0, 0, -0.38), Vector3(0, 0, -LENGTH), 0.075, 0.03, 8),
			_glow_mat, "AttackGlow")
	_attack_glow.visible = false


static func _ring(z: float, r: float, width: float) -> ArrayMesh:
	return LowPoly.lathe(Vector3(0, 0, z + width * 0.5), Vector3.FORWARD, PackedVector2Array([Vector2(0, r - 0.008), Vector2(width * 0.2, r), Vector2(width * 0.8, r), Vector2(width, r - 0.008)]), 20)


## Trecho da haste com caneluras que giram, como nas lanças de torneio.
static func _fluted(z0: float, z1: float, r0: float, r1: float, phase: float) -> ArrayMesh:
	var key := [&"fluted", z0, z1, r0, r1, phase]
	if LowPoly._made.has(key):
		return LowPoly._made[key]
	var b := LowPoly.Build.new()
	var around := 18
	var along := 3
	for i in along + 1:
		var t := float(i) / along
		for k in around + 1:
			var a := TAU * k / around
			var wave := cos((a + (phase + t) * 0.6) * 6.0)
			var r := lerpf(r0, r1, t) * (0.965 + 0.045 * wave)
			var out := Vector3(cos(a), sin(a), 0.0)
			var side := Vector3(-sin(a), cos(a), 0.0)
			b.point(out * r + Vector3(0, 0, lerpf(z0, z1, t)), (out + side * 0.32 * sin((a + (phase + t) * 0.6) * 6.0)).normalized())
			if i > 0 and k < around:
				var c := b.verts.size() - 1
				var up := c - around - 1
				b.index.append_array([up, up + 1, c + 1, up, c + 1, c])
	LowPoly._made[key] = b.commit()
	return LowPoly._made[key]


## Cor do brilho; alfa 0 apaga.
func set_glow(color: Color) -> void:
	if _attack_glow == null:
		return
	_attack_glow.visible = color.a > 0.0
	if _attack_glow.visible:
		_glow_mat.albedo_color = color
		_glow_mat.emission = Color(color, 1.0)


func set_broken(on: bool) -> void:
	if _far != null:
		_far.visible = not on
		_stub.visible = on
