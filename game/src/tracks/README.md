# tracks

Pistas e arenas: geometria, spline de traçado, cenário, pontos de largada.

Legado equivalente: `pista.gd` (Represa), `vespera.gd` (Véspera).

## Arquivos (M1)

- `ring_track.gd`: anel paramétrico com parede inclinada e conversão `(s, x) → mundo` (ADR-16, ADR-21). Testado em `tests/tracks/`.
- `ring_arena.gd`: greybox gerado a partir do `RingTrack`.
- `lance_rack.gd`: escudeiro com lanças novas junto ao muro externo (ADR-27).
