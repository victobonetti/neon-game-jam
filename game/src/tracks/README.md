# tracks

Pistas e arenas: geometria, spline de traçado, cenário, pontos de largada.

Legado equivalente: `pista.gd` (Represa), `vespera.gd` (Véspera).

## Arquivos (M1)

- `ring_track.gd`: anel paramétrico com parede inclinada e conversão `(s, x) → mundo` (ADR-16, ADR-21). Testado em `tests/tracks/`.
- `ring_arena.gd`: coliseu da concept art `arena.webp` gerado a partir do `RingTrack` (ADR-30): arcos, teto de painéis, ponte do relógio, estandartes, letreiros, público, fachada, cidade.
- `scenery_batch.gd`: junta a geometria estática numa malha e pinta a luz nas faces.
- `arena_light.gd`: luz pintada (ambiente, teto, cidade e luzes pontuais).
- `arena_textures.gd`: texturas desenhadas em código (leão, sol, katakana, relógio, vitrines, janelas, alambrado).
- `wet_asphalt.gdshader`: asfalto molhado com pintura da pista e reflexo do teto e da fachada.
- `crowd.gdshader`: público em `MultiMesh`, pulando.
- `lance_rack.gd`: escudeiro com lanças novas junto ao muro externo (ADR-27).
