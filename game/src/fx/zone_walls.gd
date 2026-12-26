class_name ZoneWalls
extends Node3D
## As duas cortinas da zona (ADR-124), uma em cada borda, atravessadas na pista. Só dois retângulos.

const TALL := 20.0
const SINK := 5.0  ## m enterrados: a pista é inclinada nas bordas

var zone: ArenaZone
var track: RingTrack
var clock: Callable
var _walls: Array[MeshInstance3D] = []
var _mat := ShaderMaterial.new()


func _ready() -> void:
	_mat.shader = preload("res://src/fx/zone_wall.gdshader")
	var inner := track.half_width + (4.0 if track.closed_middle() else 30.0)  # na Serra dá para cortar pelo platô
	var outer := track.half_width + 6.0
	var quad := QuadMesh.new()
	quad.size = Vector2(inner + outer, TALL + SINK)
	quad.center_offset = Vector3((outer - inner) * 0.5, TALL * 0.5 - SINK * 0.5, 0.0)
	for i in 2:
		var wall := MeshInstance3D.new()
		wall.mesh = quad
		wall.material_override = _mat
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall.visible = false
		add_child(wall)
		_walls.append(wall)


func _process(_delta: float) -> void:
	var t: float = clock.call()
	var half := zone.half(t)
	# Inteira, as duas bordas são o mesmo lugar: a cortina aparece no aviso, ainda parada.
	var shown := zone.warned(t) and half > 0.5
	_mat.set_shader_parameter("strength", 1.0 if t >= zone.begins else 0.45)
	for i in 2:
		_walls[i].visible = shown and (i == 0 or half < zone.length * 0.499)
		if shown:
			_walls[i].transform = place(track, zone.center + half * (1.0 if i == 0 else -1.0))


## Em pé na linha central, de um lado ao outro da pista.
static func place(track: RingTrack, s: float) -> Transform3D:
	var at := track.wrap_s(s)
	var up := track.up_at(at)
	var side := track.outward(at)
	return Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), track.to_world(at, 0.0))
