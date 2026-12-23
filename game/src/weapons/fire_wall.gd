class_name FireWall
extends Node3D
## O rastro de fogo como uma coisa só (ADR-100): cada chama do chão se liga à anterior do mesmo dono e o
## trecho entre as duas vira uma faixa em brasa no piso e uma fila de labaredas macias, próximas o
## bastante para se fundirem. O ruído é do mundo, não da peça, então não aparece emenda.
## O shader sabe a hora de nascer e a duração: as peças só são escritas uma vez.

const FLAME := preload("res://src/weapons/flame.gdshader")
const BED := preload("res://src/weapons/fire_bed.gdshader")
const MAX_BEDS := 640
const MAX_TONGUES := 2200
const TONGUE_EVERY := 0.7  ## m entre labaredas no mesmo trecho
const WIDTH := 2.6  ## m: o que se vê é o que queima (duas vezes `fire_radius`)
const HEIGHT := 2.6  ## m
const WRAP := 32.0  ## s: o dado por peça tem meia precisão; a hora dá a volta aqui
const SWEEP := 0.5  ## s entre limpezas das peças apagadas

static var _materials := {}

var time := 0.0
var _beds: MultiMesh
var _tongues: MultiMesh
var _free_beds: Array[int] = []
var _free_tongues: Array[int] = []
var _live: Array = []  ## [chama, hora em que apaga, faixa, labaredas]
var _seen := {}  ## chamas já desenhadas
var _sweep := 0.0
var _live_segments := {}  ## dono → [faixa, labareda]: o trecho entre a última chama e a moto


static func material(bed: bool) -> ShaderMaterial:
	if not _materials.has(bed):
		var m := ShaderMaterial.new()
		m.shader = BED if bed else FLAME
		m.set_shader_parameter("noise_tex", SceneLook.detail())
		_materials[bed] = m
	return _materials[bed]


func _ready() -> void:
	top_level = true
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_beds = _batch(plane, MAX_BEDS, true, _free_beds)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.center_offset = Vector3(0, 0.5, 0)
	_tongues = _batch(quad, MAX_TONGUES, false, _free_tongues)


func _batch(mesh: Mesh, count: int, bed: bool, free: Array[int]) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		_hide(mm, i)
		free.append(count - 1 - i)
	var node := MultiMeshInstance3D.new()
	node.name = "Bed" if bed else "Tongues"
	node.multimesh = mm
	node.material_override = material(bed)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)  # espalhadas pela pista toda
	add_child(node)
	return mm


static func _hide(mm: MultiMesh, i: int) -> void:
	mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -500, 0)))
	mm.set_instance_custom_data(i, Color(0, 0, 0.01, 0))


## Um passo: desenha as chamas novas, apaga as que acabaram.
func update(trails: FireTrails, clock: float) -> void:
	time = clock
	for bed: bool in [true, false]:
		material(bed).set_shader_parameter("clock", fposmod(clock, WRAP))
	# As novas estão sempre no fim da lista.
	var i := trails.flames.size() - 1
	while i >= 0 and not _seen.has(trails.flames[i]):
		_add(trails.flames[i])
		i -= 1
	if clock < _sweep and clock > _sweep - SWEEP * 2.0 and not (trails.flames.is_empty() and not _live.is_empty()):
		return
	_sweep = clock + SWEEP
	var keep: Array = []
	for entry: Array in _live:
		if clock < float(entry[1]) and not trails.flames.is_empty():
			keep.append(entry)
			continue
		_seen.erase(entry[0])
		_release(entry[2], entry[3])
	_live = keep


func pieces() -> int:
	return MAX_TONGUES - _free_tongues.size()


func _add(f: FireTrails.Flame) -> void:
	_seen[f] = true
	var from := f.from if f.linked else f.pos
	var beds: Array[int] = []
	var tongues: Array[int] = []
	var life := f.rules.fire_life
	if not _free_beds.is_empty():
		var b: int = _free_beds.pop_back()
		beds.append(b)
		_beds.set_instance_transform(b, bed_transform(from, f.pos, f.up))
		_beds.set_instance_custom_data(b, Color(fposmod(f.born, WRAP), life, 1.0 if f.linked else 0.0, 0.0))
	var count := maxi(1, ceili(from.distance_to(f.pos) / TONGUE_EVERY))
	for k in count:
		if _free_tongues.is_empty():
			break
		var t: int = _free_tongues.pop_back()
		tongues.append(t)
		_tongues.set_instance_transform(t, tongue_transform(from.lerp(f.pos, (k + 1.0) / count), f.pos - from, f.up, k + _seen.size()))
		_tongues.set_instance_custom_data(t, Color(fposmod(f.born, WRAP), life, randf(), 1.0))
	_live.append([f, f.born + life, beds, tongues])


func _release(beds: Array[int], tongues: Array[int]) -> void:
	for b in beds:
		_hide(_beds, b)
		_free_beds.append(b)
	for t in tongues:
		_hide(_tongues, t)
		_free_tongues.append(t)


## Faixa do piso de `from` a `to`, deitada na inclinação da pista. Sem trecho, um círculo.
static func bed_transform(from: Vector3, to: Vector3, up: Vector3) -> Transform3D:
	var along := to - from
	if along.length() < 0.05:
		along = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized() * WIDTH
		from = to - along * 0.5
	var side := along.cross(up).normalized() * WIDTH * 2.0  # o brilho vai além do fogo
	# Metade a mais no comprimento: as pontas se esfumam uma na outra, sem emenda nas curvas.
	return Transform3D(Basis(side, up, along * 1.5), from + along * 0.5 + up * 0.04)


static func tongue_transform(at: Vector3, along: Vector3, up: Vector3, turn: int) -> Transform3D:
	var side := along.cross(up).normalized() if along.length() > 0.05 else Vector3.ZERO
	var spread := [-0.85, 0.45, 0.0, 0.85, -0.45][turn % 5] as float
	var tall := HEIGHT * (0.82 + 0.36 * fposmod(turn * 0.618, 1.0))
	return Transform3D(Basis(Vector3.RIGHT * WIDTH, Vector3.UP * tall, Vector3.BACK * WIDTH), at + side * spread - up * 0.1)


## O fogo chega até a moto: liga a última chama do dono ao ponto de onde sai a próxima.
func connect_to(owner: int, last: FireTrails.Flame, at: Vector3, on: bool) -> void:
	if not on or last == null or last.pos.distance_to(at) > 8.0:
		if _live_segments.has(owner):
			_release([_live_segments[owner][0]] as Array[int], [_live_segments[owner][1]] as Array[int])
			_live_segments.erase(owner)
		return
	if not _live_segments.has(owner):
		if _free_beds.is_empty() or _free_tongues.is_empty():
			return
		_live_segments[owner] = [_free_beds.pop_back(), _free_tongues.pop_back()]
	var slot: Array = _live_segments[owner]
	var data := Color(fposmod(time - 0.2, WRAP), 5.0, 1.0, 1.0)
	_beds.set_instance_transform(slot[0], bed_transform(last.pos, at, last.up))
	_beds.set_instance_custom_data(slot[0], data)
	_tongues.set_instance_transform(slot[1], tongue_transform(last.pos.lerp(at, 0.6), at - last.pos, last.up, 2))
	_tongues.set_instance_custom_data(slot[1], data)
