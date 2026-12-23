# vehicle

Modelo de pilotagem da moto: motor, câmbio, freios, inclinação, slide, quedas.
Deve ser **um único modelo** compartilhado por jogador, rivais e trânsito (ADR-12).

Legado equivalente: `cambio.gd`, `freios.gd`, `arena.gd::dynamics`, `desafio.gd::go`.
Ver docs/legado/mapa-de-features.md §3.

## Arquivos (M1)

- `bike_intent.gd`: intent do controlador (`throttle`, `brake`, `steer`).
- `bike_stats.gd` + `bike_stats_default.tres`: números da moto (calibrar no playtest).
- `bike_sim.gd`: simulação **pura** em coordenadas do anel `(s, x)` (ADR-21). Testada em `tests/vehicle/`.
- `rider_outside.gd`: o jogador visto de fora, na terceira pessoa (ADR-95).
- `bike.gd`: nó da moto do jogador; câmera em primeira ou terceira pessoa e *view model* placeholder (ADR-24, ADR-20).
- `bike_cockpit_model.gd`: frente da moto vista pelo piloto.
