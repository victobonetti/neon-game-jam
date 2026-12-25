class_name DroneModel
extends Node3D
## O drone caçador (ADR-142 a ADR-148): uma cunha de aço, vidro preto, quatro hélices e uma linha de luz na cor
## do dono. Nada além disso, em nível nenhum: a evolução (`DroneForm`) está na forma e no tamanho.
## 1 MICRO: hélices nuas; 2 VESPA: ganha aros finos; 3 CAÇADOR: casco longo e aros fundos; 4 PREDADOR: vira
## uma asa só, com as hélices embutidas; 5 COLOSSO: a asa cresce e as quatro hélices acendem. Só o cano conta uma carta: comprido (CALIBRE) ou
## duplo (FOGO CERRADO). O nariz aponta para −Z.

## Asa direita do COLOSSO (x, z) e os centros das hélices nela; a do PREDADOR é a mesma, menor.
const WING: Array[Vector2] = [Vector2(0.06, -0.39), Vector2(0.44, -0.33), Vector2(0.64, 0.12), Vector2(0.64, 0.33), Vector2(0.58, 0.39), Vector2(0.06, 0.33)]
const FANS: Array[Vector2] = [Vector2(0.325, -0.17), Vector2(0.455, 0.2)]
const FAN := 0.155
const WING_UP := 0.26  ## rad: as asas em V, para não sumirem vistas de lado
const WING_SIZE: Array[float] = [0.8, 1.0]
## Por nível: meia largura, altura e comprimento do casco (× o do CAÇADOR).
const HULL: Array[Vector3] = [Vector3(0.6, 0.72, 0.56), Vector3(0.74, 0.84, 0.76), Vector3(0.88, 0.92, 1.08), Vector3(0.88, 0.95, 1.3), Vector3(1.0, 1.05, 1.65)]
## Até o nível 3, x das hélices, z da frente e de trás, raio.
const REACH: Array[Vector4] = [Vector4(0.16, -0.1, 0.11, 0.075), Vector4(0.225, -0.14, 0.155, 0.1), Vector4(0.28, -0.17, 0.2, 0.125)]

var eye := Color(0.1, 0.85, 1.0)  ## de quem é: ciano = seu, vermelho = contra você
var spinning := true
var parts := 0:
	set(value):
		if value == parts:
			return
		parts = value
		if is_inside_tree():
			_build()
var _blades: Array[Node3D] = []


## De onde sai o tiro, no espaço do modelo.
static func muzzle(p: int) -> Vector3:
	var h := HULL[DroneForm.level(p) - 1]
	return Vector3(0.0, -0.05 * h.y, (-0.42 if DroneForm.has(p, &"bala_pesada") else -0.31) * h.z)


func _ready() -> void:
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_blades.clear()
	var level := DroneForm.level(parts)
	var h := HULL[level - 1]
	var steel := LowPoly.material(Color(0.7, 0.72, 0.76), 0.0, 0.0, LowPoly.Finish.PLAIN)
	var black := LowPoly.material(Color(0.015, 0.015, 0.022), 0.0, 0.0, LowPoly.Finish.PLAIN)
	_hull(h, steel, black)
	_gun(h, black)
	var light := [PackedVector3Array([Vector3(-0.1, -0.004, -0.312) * h, Vector3(0.1, -0.004, -0.312) * h]),
			PackedVector3Array([Vector3(-0.075, 0.022, 0.302) * h, Vector3(0.075, 0.022, 0.302) * h])]
	for side: float in [-1.0, 1.0]:
		if level >= 4:
			_wing(side, WING_SIZE[level - 4], level >= DroneForm.TOP, steel, black, light)
			continue
		var r := REACH[level - 1]
		for z: float in [r.y, r.z]:
			_rotor(Vector3(side * r.x, 0.02, z), h, r.w, level, steel, black)
	LowPoly.fuse(self, [], AkiraKit.INK)
	AkiraKit.neon_lines(self, light, 0.005, eye, 3.0)


func _hull(h: Vector3, steel: Material, black: Material) -> void:
	# Pares esquerda/direita: 0 nariz, 2 flanco, 4 cume, 6 cauda, 8 cauda baixa, 10 barriga.
	var points := PackedVector3Array()
	for v: Vector3 in [Vector3(0.1, 0.0, -0.31), Vector3(0.14, 0.0, 0.05), Vector3(0.06, 0.082, 0.0), Vector3(0.075, 0.045, 0.3), Vector3(0.075, 0.0, 0.3), Vector3(0.07, -0.042, 0.06)]:
		points.append(Vector3(-v.x, v.y, v.z) * h)
		points.append(v * h)
	AkiraKit.facets(self, points, [[0, 1, 5, 4]], black)
	var faces := [[4, 5, 7, 6], [6, 7, 9, 8], [0, 1, 11, 10], [10, 11, 9, 8]]
	for s in 2:
		faces.append_array([[0 + s, 2 + s, 4 + s], [2 + s, 6 + s, 4 + s], [2 + s, 8 + s, 6 + s], [0 + s, 10 + s, 2 + s], [10 + s, 8 + s, 2 + s]])
	AkiraKit.facets(self, points, faces, steel)


func _gun(h: Vector3, black: Material) -> void:
	var twin := DroneForm.has(parts, &"fogo_cerrado")
	var tip := muzzle(parts)
	for x: float in ([-0.03, 0.03] if twin else [0.0]):
		LowPoly.part(self, LowPoly.box(Vector3(x * h.x, tip.y, tip.z * 0.5), Vector3(0.018, 0.018, -tip.z)), black)


func _rotor(at: Vector3, h: Vector3, rim: float, level: int, steel: Material, black: Material) -> void:
	var arm := at - Vector3(signf(at.x) * 0.08 * h.x, 0.006, at.z * 0.4)  # um braço reto até o casco
	LowPoly.part(self, LowPoly.box(at - arm * 0.5 + Vector3(0, -0.012, 0), Vector3(0.02, 0.01, arm.length()), Basis.looking_at(arm.normalized(), Vector3.UP)), steel)
	if level >= 2:
		var deep := 0.014 if level == 2 else 0.036
		LowPoly.part(self, LowPoly.lathe(at + Vector3(0, -deep * 0.5, 0), Vector3.UP, PackedVector2Array([Vector2(0, rim - 0.006), Vector2(0, rim), Vector2(deep, rim), Vector2(deep, rim - 0.006), Vector2(0, rim - 0.006)]), 20), black if level == 2 else steel)
	_blade(at + Vector3(0, 0.004, 0), rim, black, 0.0)


## A asa de um lado: uma chapa com dois poços pretos, e uma hélice em cada.
func _wing(side: float, size: float, lit: bool, steel: Material, black: Material, light: Array) -> void:
	var tilt := Basis(Vector3.BACK, side * WING_UP)
	var root := Vector3(0, -0.026 * size, 0)  # abaixo do vidro
	var outline := PackedVector2Array()
	for p in WING:
		outline.append(Vector2(side * p.x, -p.y) * size)
	LowPoly.part(self, LowPoly.plate(outline, 0.022, 0.006, Transform3D(tilt * Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), root)), steel)
	for p in FANS:
		var at := root + tilt * Vector3(side * p.x, 0.0, p.y) * size
		var r := FAN * size
		LowPoly.part(self, LowPoly.lathe(at - tilt.y * 0.0125, tilt.y, PackedVector2Array([Vector2(0, 0), Vector2(0, r), Vector2(0.025, r), Vector2(0.025, 0)]), 24), black)
		_blade(at, r, steel, 0.015, tilt)
		if lit:
			light.append(AkiraKit.ring(at + tilt.y * 0.0135, tilt.x * r, tilt.z * r, 28))


## Uma pá só atravessando o cubo; `gap` > 0: uma em cada face da asa.
func _blade(at: Vector3, rim: float, mat: Material, gap: float, tilt := Basis.IDENTITY) -> void:
	var mount := Node3D.new()
	mount.transform = Transform3D(tilt, at)
	add_child(mount)
	var hub := Node3D.new()
	mount.add_child(hub)
	for y: float in ([-gap, gap] if gap > 0.0 else [0.0]):
		LowPoly.part(hub, LowPoly.box(Vector3(0, y, 0), Vector3(rim * 1.75, 0.003, rim * 0.13)), mat)
	LowPoly.fuse(hub)
	_blades.append(hub)


func _process(delta: float) -> void:
	if spinning:
		for k in _blades.size():
			_blades[k].rotation.y += delta * (38.0 if k % 2 == 0 else -38.0)
