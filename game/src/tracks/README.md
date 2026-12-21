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
- `serra_track.gd`: circuito em estádio da Serra, com duas retas e dois grampos, na mesma interface do anel (ADR-50).
- `serra_arena.gd`: cenário de `serra.webp` (barragem, represa congelada, galeria vermelha, túnel de pedra, encosta com pinheiros, promontório, mar de nuvens, picos, birutas e neve) e o céu do pôr do sol.
- `serra_weather.gd`: vento na barragem (aviso e depois rajada) e placas de gelo na encosta, em lógica pura.
- `serra_ramp.gd`: estrada elevada que atravessa a represa, com bifurcação na faixa interna, rampa, vão de água e pouso. Faz a geometria, `project` e entrada/saída da pista (ADR-52). O `RingTrack.ramp` é `null` no anel.
- `lance_rack.gd`: escudeiro com lanças novas junto ao muro externo (ADR-27).
