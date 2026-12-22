class_name BrejoTrack
extends SerraTrack
## Circuito do BREJO (ADR-67), o mapa do 3º ato: um aterro de asfalto velho cortando um bosque
## alagado, à noite, sob a aurora. Mesmo "estádio" da Serra (duas retas e dois grampos), mais
## curto e com grampos mais abertos; sem platô. Poças d'água no asfalto (`puddles`) seguram a
## moto e tiram aderência (o asfalto molhado de noite é a regra do mapa).

## Poças: Rect2(s inicial, x inicial, comprimento, largura).
var puddles: Array[Rect2] = []

const PUDDLE_DRAG := 0.35  ## 1/s: quanto a água segura a moto
const PUDDLE_GRIP := 0.8


func _init(p_straight: float = 150.0, p_turn_radius: float = 52.0, p_half_width: float = 12.0,
		p_bank_start: float = 5.0, p_bank_height: float = 1.8) -> void:
	super(p_straight, p_turn_radius, p_half_width, p_bank_start, p_bank_height)
	field = null
	var st := section_starts()
	puddles = [
		Rect2(st[0] + 30.0, -9.0, 16.0, 6.0),
		Rect2(st[0] + 95.0, 1.0, 20.0, 5.5),
		Rect2(st[1] + arc_length() * 0.4, -7.0, 14.0, 7.0),
		Rect2(st[2] + 20.0, -2.5, 18.0, 6.0),
		Rect2(st[2] + 110.0, -10.0, 15.0, 6.5),
		Rect2(st[3] + arc_length() * 0.55, 0.0, 16.0, 6.0),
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
