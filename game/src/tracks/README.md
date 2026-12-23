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
- `street_kit.gd`: as peças do Coliseu para qualquer pista: público, arquibancada, sobrado, arco, lanternas, letreiros, torres. Guarda também as luzes pintadas (ADR-87).
- `street_reflection.gdshaderinc`: reflexo falso de lanternas e neon no asfalto molhado, para pistas em estádio.
- `dusk_sky.gdshader`: céu pintado da Serra (pôr do sol) e do Brejo (noite).
- `serra_track.gd`: circuito em estádio da Serra, com duas retas e dois grampos, na mesma interface do anel (ADR-50).
- `serra_arena.gd`: cenário de `serra.webp` (barragem, platô de neve com a fenda, grampo norte com a vila, encosta com pinheiros, promontório, mar de nuvens, picos, birutas e neve), com vila, arquibancadas, túnel de neon e teleférico (ADR-87).
- `brejo_arena.gd`: o Brejo à noite, um bairro flutuante de sobrados, arcos e lanternas sobre a água (ADR-67, ADR-87).
- `torcido_track.gd`: a fita do Universo Torcido, que passa por cima dela mesma e vira a gravidade (ADR-103).
- `torcido_arena.gd`, `torcido_road.gdshader`: a cidade em volta dela e o asfalto molhado.
- `serra_weather.gd`: vento na barragem (aviso e depois rajada) e placas de gelo na encosta, em lógica pura.
- `serra_field.gd`: miolo livre da Serra, um platô de neve com relevo, a fenda de través e as cristas de salto das duas margens. Faz alturas, normais, chão firme e as muretas da borda de dentro (ADR-62). O `RingTrack.field` é `null` no anel.
- `lance_rack.gd`: escudeiro com lanças novas junto ao muro externo (ADR-27).
