class_name MobilityBike
extends Node3D
## A moto desenhada no campo de provas (ADR-179, ADR-181): com rodas ou sem, conforme a direção do ajuste. Serve
## para a sua e para as dos outros no PvP; as dos outros andam atrás das fotos que chegam pela rede.

const RivalModel := preload("res://src/characters/rival_model.gd")
const HoverModel := preload("res://src/mobility/hover_model.gd")
const DELAY := 0.1  ## s de atraso das motos dos outros: sempre há duas fotos para ligar
const GUESS := 0.12  ## s para seguir em frente quando falta foto

var model: Node3D
var hover := false
var seat := 0
var name_tag := Label3D.new()
var _dummy: BikeSim  ## só leva velocidade e inclinação para o desenho
var _seen: Array = []  ## [hora, números]


static func colors(i: int) -> Dictionary:
	return RiderOutside.PALETTE if i <= 0 else RivalModel.PALETTES[(i - 1) % RivalModel.PALETTES.size()]


func _init() -> void:
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.pixel_size = 0.012
	name_tag.font_size = 32
	name_tag.outline_size = 10
	name_tag.modulate = TitleLogo.CREAM
	name_tag.position.y = 2.5
	name_tag.visible = false
	add_child(name_tag)


func build(p_hover: bool, p_seat: int) -> void:
	if model != null and hover == p_hover and seat == p_seat:
		return
	hover = p_hover
	seat = p_seat
	if model != null:
		remove_child(model)
		model.queue_free()
	if _dummy == null:
		_dummy = BikeSim.new(BikeStats.new(), RingTrack.new())
	model = HoverModel.new() if hover else RivalModel.new()
	model.set("palette", colors(seat))
	model.set("sim", _dummy)
	add_child(model)


func place(at: Vector2, yaw: float, lean: float, pitch: float, speed: float, slide: float) -> void:
	var tilt := Basis(Vector3.UP, -yaw) * Basis(Vector3.FORWARD, lean)
	var rear := Vector3(0.0, 0.0, 0.0 if hover else 0.72)  # com rodas, empina no eixo de trás
	var lift := Basis(Vector3.RIGHT, pitch)
	transform = Transform3D(tilt, Vector3(at.x, 0.0, at.y)) * Transform3D(lift, rear - lift * rear)
	_dummy.speed = speed
	_dummy.lean = lean
	_dummy.slide = 0.0 if hover else slide


func aim(at: Vector3) -> void:
	model.call("show_gun", true, global_basis.inverse() * (at - global_position - Vector3.UP * 1.2))
	model.call("look_toward", at)


func muzzle() -> Vector3:
	return global_transform * Vector3(-0.45, 1.25 + (0.24 if hover else 0.0), -0.7)


func center() -> Vector3:
	return global_position + Vector3.UP * 1.05


# --- As dos outros ---------------------------------------------------------------------------------

func forget() -> void:
	_seen.clear()


func see(v: PackedFloat32Array, now: float) -> void:
	_seen.append([now, v])
	if _seen.size() > 30:
		_seen.pop_front()


## Falso enquanto não chegou nenhuma foto.
func follow(now: float) -> bool:
	if _seen.is_empty():
		return false
	var t := now - DELAY
	while _seen.size() > 2 and float(_seen[1][0]) <= t:
		_seen.pop_front()
	var a: PackedFloat32Array = _seen[0][1]
	var b: PackedFloat32Array = _seen[mini(1, _seen.size() - 1)][1]
	var from: float = _seen[0][0]
	var to: float = _seen[mini(1, _seen.size() - 1)][0]
	var k := clampf((t - from) / maxf(to - from, 0.001), 0.0, 1.0)
	var at := Vector2(a[0], a[1]).lerp(Vector2(b[0], b[1]), k) + Vector2(b[5], b[6]) * clampf(t - to, 0.0, GUESS)
	place(at, lerp_angle(a[2], b[2], k), lerpf(a[3], b[3], k), lerpf(a[4], b[4], k), Vector2(b[5], b[6]).length(), 0.0)
	var way := Basis.from_euler(Vector3(lerpf(a[8], b[8], k), -lerp_angle(a[7], b[7], k), 0.0)) * Vector3.FORWARD
	aim(global_position + Vector3.UP * 1.4 + way * 60.0)
	return true
