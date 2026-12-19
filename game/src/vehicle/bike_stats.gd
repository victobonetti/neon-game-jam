class_name BikeStats
extends Resource
## Números de balanceamento da moto (ADR-12: nada de números mágicos no código).
## Valores iniciais de calibração do M1 (ADR-21: 200 a 250 km/h).

@export_group("Velocidade")
@export var max_speed: float = 62.0  ## m/s (~223 km/h)
@export var acceleration: float = 16.0  ## m/s² a partir do zero
@export var brake_deceleration: float = 32.0  ## m/s² com freio total
@export var coast_drag: float = 0.12  ## desaceleração ao soltar, por m/s de velocidade
@export var overspeed_decay: float = 0.8  ## quanto o excesso acima da máxima se dissipa por segundo

@export_group("Direção")
@export var turn_rate_low: float = 2.4  ## rad/s de mudança de rumo em baixa
@export var turn_rate_high: float = 1.1  ## rad/s de mudança de rumo na velocidade máxima
@export var max_heading: float = 0.6  ## rad: o quanto o piloto pode apontar para os lados
@export var heading_return: float = 1.6  ## rad/s de volta ao rumo da pista sem direção

@export_group("Meia-volta")
@export var u_turn_duration: float = 0.55  ## s
@export var u_turn_speed_keep: float = 0.55  ## fração da velocidade mantida

@export_group("Parede inclinada")
@export var gravity: float = 9.8
@export var descent_bonus: float = 2.0  ## descer devolve mais energia do que subir custou (ADR-16); calibrar no playtest

@export_group("Muros")
@export var wall_margin: float = 0.6  ## m
@export var wall_scrape_deceleration: float = 18.0  ## m/s² raspando no muro
