class_name SerraTrack
extends RingTrack
## Circuito da Serra (ADR-50): um "estádio" fechado — duas retas longas ligadas por dois
## grampos de 180° — em vez do anel. Mesma interface do RingTrack (s ao longo, x lateral,
## + = lado de fora da curva), então a simulação, os rivais e o árbitro não mudam.
##
## Trechos, com `direction = +1`:
## - [0, straight): RETA DA BARRAGEM, em x = +radius, andando para −z (vento lateral).
## - grampo NORTE (centro em z = −straight/2), dentro do túnel de pedra e da galeria vermelha.
## - RETA DA ENCOSTA, em x = −radius, andando para +z (placas de gelo).
## - grampo SUL (centro em z = +straight/2), aberto, com a vista do mar de nuvens.

var straight: float


func _init(p_straight: float = 170.0, p_turn_radius: float = 44.0, p_half_width: float = 12.0,
		p_bank_start: float = 5.0, p_bank_height: float = 2.5) -> void:
	super(p_turn_radius, p_half_width, p_bank_start, p_bank_height)
	straight = p_straight
	field = SerraField.new(self)


func length() -> float:
	return 2.0 * straight + TAU * radius


func arc_length() -> float:
	return PI * radius


## Início de cada trecho em s: [barragem, grampo norte, encosta, grampo sul].
func section_starts() -> PackedFloat32Array:
	return PackedFloat32Array([0.0, straight, straight + arc_length(), 2.0 * straight + arc_length()])


## 0 = barragem, 1 = grampo norte (túnel), 2 = encosta, 3 = grampo sul.
func section_at(s: float) -> int:
	var u := wrap_s(s)
	var starts := section_starts()
	for i in range(3, -1, -1):
		if u >= starts[i]:
			return i
	return 0


func on_dam(s: float) -> bool:
	return section_at(s) == 0


func in_tunnel(s: float) -> bool:
	return section_at(s) == 1


## Ponto da linha central (y = 0) e direção de s crescente.
func _center(s: float) -> Array:
	var u := wrap_s(s)
	var half := straight * 0.5
	var starts := section_starts()
	match section_at(u):
		0:
			return [Vector3(radius, 0.0, half - u), Vector3(0.0, 0.0, -1.0)]
		1:
			var t := -(u - starts[1]) / radius
			return [Vector3(cos(t) * radius, 0.0, -half + sin(t) * radius), Vector3(sin(t), 0.0, -cos(t))]
		2:
			return [Vector3(-radius, 0.0, -half + (u - starts[2])), Vector3(0.0, 0.0, 1.0)]
		_:
			var t := -PI - (u - starts[3]) / radius
			return [Vector3(cos(t) * radius, 0.0, half + sin(t) * radius), Vector3(sin(t), 0.0, -cos(t))]


func angle_at(s: float) -> float:
	var t: Vector3 = _center(s)[1]
	return atan2(t.x, -t.z)


func to_world(s: float, x: float) -> Vector3:
	var c: Array = _center(s)
	var t: Vector3 = c[1]
	return (c[0] as Vector3) + Vector3(-t.z, 0.0, t.x) * x + Vector3.UP * height(x)


func tangent(s: float) -> Vector3:
	return _center(s)[1]


func outward(s: float) -> Vector3:
	var t: Vector3 = _center(s)[1]
	return Vector3(-t.z, 0.0, t.x)


func project(p: Vector3) -> Vector2:
	var half := straight * 0.5
	var starts := section_starts()
	if absf(p.z) <= half:
		if p.x >= 0.0:
			return Vector2(half - p.z, p.x - radius)
		return Vector2(starts[2] + p.z + half, -p.x - radius)
	if p.z < -half:
		var v := Vector2(p.x, p.z + half)
		var t := atan2(v.y, v.x)  # (−π, 0]
		if t > 0.0:
			t = 0.0 if v.x > 0.0 else -PI
		return Vector2(starts[1] - t * radius, v.length() - radius)
	var w := Vector2(p.x, p.z - half)
	var a := atan2(w.y, w.x)  # [0, π)
	if a < 0.0:
		a = 0.0 if w.x > 0.0 else PI
	return Vector2(wrap_s(starts[3] + (PI - a) * radius), w.length() - radius)
