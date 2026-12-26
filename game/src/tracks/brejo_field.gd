class_name BrejoField
extends NetField
## A PASSARELA do Brejo (ADR-166): um atalho de tábuas de 7 m de largura, sem guarda-corpo, de uma volta da
## estrada à outra. O resto do miolo é água: quem sai das tábuas cai e volta à pista com dano.

const HALF := 3.5
const ENDS := [Vector3(-14, 0, -52), Vector3(-40, 0, 44)]  ## as duas curvas que se aproximam, uma de frente para a outra
const RISE := 0.55  ## m: o meio da passarela é mais alto


func _init(p_track: RingTrack) -> void:
	super(p_track)
	half = HALF
	flare = 3.0
	flare_run = 8.0
	fall_y = -2.4
	var edge := []
	for p: Vector3 in ENDS:
		var at := p_track.to_world(p_track.project(p).x, inner)
		edge.append([Vector2(at.x, at.z), 0.0])
	_link(edge, [Vector2i(0, 1)])


func solid(x: float, z: float) -> bool:
	return is_open(x, z, 0.0)


func height(x: float, z: float) -> float:
	var k := clampf((Vector2(x, z) - _from[0]).dot(_way[0]) / _long[0], 0.0, 1.0)
	return RISE * 4.0 * k * (1.0 - k)
