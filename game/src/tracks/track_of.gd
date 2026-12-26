class_name TrackOf
extends RefCounted
## A pista de cada mapa, num lugar só (ADR-173). A luta, a tela de carga (que monta o cenário) e o servidor
## pedem aqui: se cada um montar a sua, a moto anda numa parede que o cenário não desenhou.

static func map(id: StringName) -> RingTrack:
	match id:
		&"serra":
			return SerraTrack.new()
		&"brejo":
			return BrejoTrack.new()
		&"torcido":
			return TorcidoTrack.new()
		&"metro":
			return MetroTrack.new()
		&"anel":
			return RingTrack.with_walls()
	return RingTrack.new()
