class_name SerraWeather
extends RefCounted
## As duas manhas da Serra (ADR-50), em lógica pura (testável, sem nós):
## - VENTO NA BARRAGEM: a cada `GUST_PERIOD` s uma rajada empurra quem está na reta da
##   barragem para o lado do abismo (+x). Antes dela, `WARN` s de aviso: a biruta vira, a neve
##   corre de lado e o vento assobia. Quem segura o guidão contra o vento passa; quem não, raspa
##   no parapeito.
## - GELO NA ENCOSTA: placas de gelo pintadas no chão da reta da encosta. Em cima delas a moto
##   quase não vira nem freia (`ICE_GRIP`); dá para usar de propósito, para atravessar reto.

const GUST_PERIOD := 11.0  ## s entre o início de uma rajada e o da próxima
const WARN := 1.6  ## s de aviso antes do empurrão
const GUST := 2.8  ## s de empurrão
const PUSH := 7.0  ## m/s² de aceleração lateral no pico (deriva final ≈ PUSH / 3 m/s)
const FIRST_GUST := 8.0  ## s de luta até a primeira rajada
const ICE_GRIP := 0.3
## Placas de gelo na reta da encosta: (fração da reta, x do centro, meio comprimento, meia largura).
const ICE := [Vector4(0.2, -5.0, 8.0, 3.2), Vector4(0.48, 3.0, 9.0, 3.6), Vector4(0.76, -1.5, 7.0, 3.0)]

var track: SerraTrack


func _init(p_track: SerraTrack) -> void:
	track = p_track


## Fase do ciclo de vento em `clock` (s de luta): < 0 antes da primeira rajada.
func _phase(clock: float) -> float:
	var t := clock - FIRST_GUST + WARN
	if t < 0.0:
		return -1.0
	return fposmod(t, GUST_PERIOD)


## Aviso de rajada (biruta, som, neve de lado) acontecendo agora.
func warning(clock: float) -> bool:
	var ph := _phase(clock)
	return ph >= 0.0 and ph < WARN


## Força da rajada agora, 0 a 1 (sobe e desce em seno; 0 no aviso e entre rajadas).
func gust(clock: float) -> float:
	var ph := _phase(clock) - WARN
	if ph < 0.0 or ph > GUST:
		return 0.0
	return sin(PI * ph / GUST)


## Visual da biruta e da neve: 0 parado, sobe já no aviso e acompanha a rajada.
func wind_visual(clock: float) -> float:
	var ph := _phase(clock)
	if ph < 0.0:
		return 0.0
	if ph < WARN:
		return 0.5 * ph / WARN
	return maxf(0.5 * (1.0 - (ph - WARN) / GUST), gust(clock))


## Aceleração lateral (+x da pista) em quem está em `s`.
func push_at(s: float, clock: float) -> float:
	return PUSH * gust(clock) if track.on_dam(s) else 0.0


## Placas de gelo em coordenadas da pista: Rect2(s0, x0, comprimento, largura).
func ice_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var start: float = track.section_starts()[2]
	for p: Vector4 in ICE:
		var s := start + track.straight * p.x
		out.append(Rect2(s - p.z, p.y - p.w, p.z * 2.0, p.w * 2.0))
	return out


func grip_at(s: float, x: float) -> float:
	var u := track.wrap_s(s)
	for r in ice_rects():
		if r.has_point(Vector2(u, x)):
			return ICE_GRIP
	return 1.0


## Aplica vento e gelo a uma moto neste tick.
func apply(sim: BikeSim, clock: float, dt: float) -> void:
	sim.lateral_velocity += push_at(sim.s, clock) * dt
	sim.grip = grip_at(sim.s, sim.x)
