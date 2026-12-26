class_name BrejoTrack
extends PathTrack
## Circuito do BREJO (ADR-67; traçado do ADR-166), o mapa do 3º ato: um aterro de asfalto velho que serpenteia
## entre lagoas, à noite, com curvas para os dois lados e uma passarela de tábuas cortando o meio (`BrejoField`).
## Poças d'água no asfalto (`puddles`) seguram a moto e tiram aderência (o asfalto molhado de noite é a
## regra do mapa).

## Poças: Rect2(s inicial, x inicial, comprimento, largura).
var puddles: Array[Rect2] = []

const PUDDLE_DRAG := 0.35  ## 1/s: quanto a água segura a moto
const PUDDLE_GRIP := 0.8
const HALF_WIDTH := 12.0
const CORNERS: PackedVector3Array = [Vector3(-124, -36, 36), Vector3(-72, -96, 36), Vector3(-14, -52, 36), Vector3(46, -100, 38), Vector3(124, -72, 38),
		Vector3(122, 6, 32), Vector3(48, 24, 30), Vector3(82, 100, 32), Vector3(0, 110, 36), Vector3(-40, 44, 34), Vector3(-112, 66, 36)]


func _init() -> void:
	super(CORNERS, 0, 8.0, HALF_WIDTH, 5.0, 1.8)
	field = BrejoField.new(self)
	puddles = [
		Rect2(22.0, -9.0, 16.0, 6.0),
		Rect2(150.0, 1.0, 20.0, 5.5),
		Rect2(262.0, -7.0, 15.0, 7.0),
		Rect2(410.0, -2.5, 18.0, 6.0),
		Rect2(545.0, -10.0, 15.0, 6.5),
		Rect2(690.0, 0.0, 18.0, 6.0),
	]


func in_puddle(s: float, x: float) -> bool:
	var u := wrap_s(s)
	for r in puddles:
		if u >= r.position.x and u <= r.end.x and x >= r.position.y and x <= r.end.y:
			return true
	return false


## Água no asfalto: freia um pouco e escorrega. Chamado a cada tick para cada moto na pista.
func apply_water(sim: BikeSim, delta: float) -> bool:
	if sim.is_off_track() or not in_puddle(sim.s, sim.x):
		return false
	sim.speed *= exp(-PUDDLE_DRAG * delta)
	sim.grip = minf(sim.grip, PUDDLE_GRIP)
	return true
