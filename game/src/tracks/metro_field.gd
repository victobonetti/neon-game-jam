class_name MetroField
extends NetField
## O miolo da LINHA ZERO (ADR-164, traçado do ADR-166): a estação, o cruzamento e a sala de máquinas, ligados à
## linha por seis bocas. O chão é liso e as paredes seguram. Duas linhas retas são do trem.

const HALF := 4.0  ## m: meia largura do túnel
const STATION := 15.0  ## m: raio da estação
const PILLAR_R := 0.8
const PILLAR_AT := 10.0  ## m do centro
## Nós: 0 estação, 1 cruzamento, 2 máquinas, 3 cotovelo; bocas 4 oeste, 5 leste, 6 norte, 7 sul, 8 vale, 9 baixada.
const S := Vector2(-30, -4)
const NODES := [[S, STATION], [Vector2(28, -4), 8.0], [Vector2(50, 22), 9.0], [Vector2(32, 36), 5.0],
		[Vector2(-68, -4), 0.0], [Vector2(86, -4), 0.0], [Vector2(-30, -40), 0.0], [Vector2(-30, 28), 0.0], [Vector2(28, -20), 0.0], [Vector2(32, 50), 0.0]]
const LINKS := [Vector2i(4, 0), Vector2i(0, 1), Vector2i(1, 5), Vector2i(6, 0), Vector2i(0, 7), Vector2i(8, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 9)]
## Linhas do trem: [boca de um lado, boca do outro], e os corredores de cada uma.
const LINES := [[4, 5], [6, 7]]
const LINE_LINKS := [[0, 1, 2], [3, 4]]


func _init(p_track: RingTrack) -> void:
	super(p_track)
	half = HALF
	flare = 5.0
	flare_run = 11.0
	pillar_r = PILLAR_R
	for k in 4:
		pillars.append(S + Vector2.from_angle(PI * 0.25 + PI * 0.5 * k) * PILLAR_AT)
	_link(NODES, LINKS)
