class_name BikeStats
extends Resource
## Números de balanceamento da moto (ADR-12: nada de números mágicos no código).
## Valores iniciais de calibração do M1 (ADR-21: 200 a 250 km/h).

@export_group("Velocidade")
@export var max_speed: float = 58.0  ## m/s (~209 km/h; ADR-98: era 62, o encontro dura um pouco mais)
@export var acceleration: float = 15.0  ## m/s² a partir do zero (ADR-125: era 21, chegava cedo demais à máxima)
@export var brake_deceleration: float = 47.5  ## m/s² com freio total (ADR-113: era 38)
@export var coast_drag: float = 0.12  ## desaceleração ao soltar, por m/s de velocidade
@export var overspeed_decay: float = 0.8  ## quanto o excesso acima da máxima se dissipa por segundo

@export_group("Direção")
## Curvas herdadas do legado (freios.gd: control, bank_max, yaw_rate), em m/s e com
## `pace` = velocidade / máxima. Ver ADR-21, seção de revisões.
@export var steer_response_slow: float = 5.0  ## por segundo: guidão devagar (ADR-84: era 9,8)
@export var steer_response_fast: float = 2.9  ## por segundo: na máxima, mais pesado (era 2,65)
@export var steer_soft: float = 0.45  ## fração da curva no começo do curso do guidão (1 = linear)
@export var slide_rate: float = 3.5  ## por segundo: quanto a derrapada leva para entrar (era 7)
@export var steer_release: float = 6.0  ## por segundo: volta do guidão ao soltar
@export var counter_response: float = 15.0  ## por segundo: guidão ao virar para o lado oposto, na pilotagem nova (ADR-120)
@export var counter_lean: float = 13.0  ## 1/s: a moto deita para o outro lado junto
@export var turn_rate_slow: float = 1.81  ## rad/s de mudança de rumo em baixa (ADR-113: +25% em todas as curvas)
@export var turn_rate_fast: float = 0.475  ## rad/s de mudança de rumo na máxima
@export var wheelbase: float = 2.12  ## m: limita a curva em velocidade muito baixa
@export var max_steer_angle: float = 0.611  ## rad (35°): ângulo máximo do guidão parado
@export var max_heading_slow: float = 0.95  ## (ADR-113: era 0,6; a curva mais fechada passava dele e a moto não se endireitava) rad: o quanto o piloto pode apontar para os lados em baixa
@export var max_heading_fast: float = 0.36  ## rad na máxima (~13 m/s de deriva lateral)
@export var heading_return_slow: float = 3.0  ## 1/s: volta exponencial ao rumo da pista em baixa
@export var heading_return_fast: float = 1.5  ## 1/s na máxima

@export_group("Direção de quem joga (ADR-125)")
## O guidão persegue o comando: sai na hora e assenta macio, em vez de andar num ritmo fixo.
@export var flow_response: Vector2 = Vector2(8.0, 9.0)  ## 1/s: devagar, na máxima
@export var flow_release: float = 18.0  ## 1/s ao soltar
@export var flow_soft: Vector2 = Vector2(0.45, 0.65)  ## fração da curva no começo do curso: devagar, na máxima
@export var flow_turn_fast: float = 0.8  ## rad/s de mudança de rumo na máxima
@export var flow_pivot_end: float = 38.0  ## m/s: o giro fácil de baixa some mais devagar, sem degrau
@export var flow_counter: float = 22.0  ## 1/s: virar para o lado oposto
@export var flow_return: Vector2 = Vector2(4.6, 4.6)  ## 1/s: volta ao rumo da pista ao soltar
@export var flow_heading_fast: float = 0.5  ## rad: até aqui, na máxima, ela se alinha sozinha ao soltar
@export var flow_lean: float = 11.0  ## 1/s: a moto deita junto com o comando, em qualquer velocidade
@export var carve_nose: float = 0.11  ## rad: quanto o nariz entra na curva, só no desenho

@export_group("Inclinação")
@export var max_lean: float = 0.7  ## rad (40°) com direção toda na máxima
@export var min_lean: float = 0.05  ## rad: o pouco que a moto inclina devagar
@export var lean_speed_curve: float = 0.68  ## expoente: a inclinação cresce rápido no começo
@export var lean_rate_slow: float = 12.5  ## 1/s: acompanhamento da inclinação em baixa
@export var lean_rate_fast: float = 6.0  ## 1/s na máxima (a moto pesa)
@export var lean_rate_release: float = 9.0  ## 1/s ao soltar a direção

@export_group("Curva livre (ADR-72)")
@export var drift_turn_slow: float = 4.6  ## rad/s: freio + direção toda devagar (cavalo de pau, ADR-74)
@export var drift_turn_fast: float = 2.1  ## rad/s: o mesmo na máxima
@export var min_turn_speed: float = 4.0  ## m/s: abaixo disso a curva não fecha mais (manobra quase parada)

@export_group("Virar rápido (ADR-74)")
@export var pivot_turn: float = 3.5  ## rad/s só com a direção, devagar (0 = desligado)
@export var pivot_full_speed: float = 18.0  ## m/s: até aqui a moto gira no máximo
@export var pivot_end_speed: float = 28.0  ## m/s: daqui para cima, a curva é a normal
@export var slide_speed: float = 10.0  ## m/s: derrapando, o freio não tira mais que isso (não para a moto)
@export var drift_ease: float = 0.8  ## pilotagem nova (ADR-122): a volta derrapando é × isso, mais aberta que a clássica
@export var drift_keep: float = 0.045  ## e a moto guarda esta fração da velocidade de entrada por m/s de `slide_speed`
@export var drift_scrub: float = 0.6  ## atravessada na pista o pneu patina: anda até esta fração a menos
@export var drift_nose: float = 0.8  ## rad: quanto a traseira sai, só no desenho
@export var flip_time: float = 0.5  ## s: acelerar no meio da derrapada completa a meia-volta
@export var slide_lean: float = 0.42  ## rad de inclinação na derrapada
@export var regrip_turn: float = 1.2  ## rad girados na derrapada que soltam o pneu por completo (ADR-82)
@export var regrip_accel: float = 0.4  ## fração da aceleração logo ao sair dela
@export var regrip_time: float = 1.15  ## s até a aceleração inteira, com a moto já reta
@export var regrip_turning: float = 0.2  ## fração desse ritmo enquanto ainda se acerta a direção
@export var align_rate: float = 5.0  ## 1/s: solto depois de inverter o sentido, alinha com a pista
@export var align_time: float = 1.2  ## s que essa ajuda dura

@export_group("Parede inclinada")
@export var gravity: float = 9.8
@export var descent_bonus: float = 2.0  ## descer devolve mais energia do que subir custou (ADR-16); calibrar no playtest

@export_group("Muros")
@export var wall_margin: float = 0.6  ## m
@export var wall_scrape_deceleration: float = 10.0  ## m/s² raspando no muro
@export var head_height: float = 1.6  ## m: do chão ao topo do capacete (olho a 1,42; ADR-27)
@export var head_margin: float = 0.3  ## m: o capacete nunca chega mais perto que isso do muro
