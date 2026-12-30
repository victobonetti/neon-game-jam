class_name BikeShowcase
extends WeaponShowcase
## A moto de verdade no palco da carta (ADR-189), com as cores do jogador. Apontada, liga o turbo e abre as peças.

const RivalModel := preload("res://src/characters/rival_model.gd")
const SHAPE := {"yaw": -0.62, "roll": 0.0, "pitch": 0.3, "zoom": 1.25, "box": AABB(Vector3(-0.55, 0.05, -1.75), Vector3(1.1, 1.25, 3.3))}

var lit := false
var _bike: MechBike


static func of(bike: StringName) -> BikeShowcase:
	var s := BikeShowcase.new()
	s.id = bike
	return s


func _shape() -> Dictionary:
	return SHAPE


func _tint() -> Color:
	return BikeCatalog.DATA[id].color


func _model() -> Node3D:
	_bike = RivalModel.build_bike(BikeCatalog.dress(RiderOutside.PALETTE, id))
	return _bike


func _process(delta: float) -> void:
	super(delta)
	if _bike == null:
		return
	var top := BikeStats.new().max_speed
	_bike.rig.step(clampf(delta / maxf(Engine.time_scale, 0.05), 0.0, 0.05), {"speed": top if lit else 6.0, "top": top, "gas": 1.0 if lit else 0.0, "turbo": lit})
	_bike.push()
