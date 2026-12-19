extends RefCounted
## Converte a gravidade medida pelo aparelho em direção de −1 a 1 (ADR-18).
##
## Ideia: projetar a gravidade no plano da TELA, levando em conta a rotação da
## tela (retrato ou paisagem), e medir o quanto ela se inclina para os lados.
## Isso independe de o jogador segurar o celular em pé ou deitado para trás.
## O sinal varia entre navegadores (iOS e Android usam convenções opostas);
## por isso existe `invert`, e a calibração define o "centro".


## Ângulo de rolagem em graus: quanto o aparelho está girado "como um volante".
## `gravity` em coordenadas do aparelho; `screen_angle_deg` = screen.orientation.angle.
static func roll_degrees(gravity: Vector3, screen_angle_deg: float) -> float:
	var a := deg_to_rad(screen_angle_deg)
	var screen_x := gravity.x * cos(a) + gravity.y * sin(a)
	var screen_y := -gravity.x * sin(a) + gravity.y * cos(a)
	var rest := sqrt(screen_y * screen_y + gravity.z * gravity.z)
	if is_zero_approx(screen_x) and is_zero_approx(rest):
		return 0.0
	return rad_to_deg(atan2(screen_x, rest))


## Direção normalizada de −1 a 1 a partir da rolagem, do centro calibrado e do curso máximo.
static func steer(roll_deg: float, center_deg: float, max_tilt_deg: float, dead_zone_deg: float, invert: bool) -> float:
	var delta := roll_deg - center_deg
	if invert:
		delta = -delta
	var magnitude := maxf(0.0, absf(delta) - dead_zone_deg)
	var span := maxf(0.001, max_tilt_deg - dead_zone_deg)
	return clampf(signf(delta) * magnitude / span, -1.0, 1.0)


## Curva de resposta: perto do centro a direção é fina, no fim do curso chega a 1.
## `exponent` 1 = linear; 2 = metade da inclinação dá um quarto da direção.
static func response_curve(steer_value: float, exponent: float) -> float:
	return signf(steer_value) * pow(absf(steer_value), exponent)


## Filtro passa-baixa exponencial para tirar o tremor do sensor (independe da taxa de quadros).
static func smooth(previous: float, target: float, rate: float, dt: float) -> float:
	return lerpf(previous, target, 1.0 - exp(-rate * dt))
