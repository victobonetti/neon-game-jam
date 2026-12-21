# joust

Regras da justa: lança, mira, ataque, aparar, resolução de contato, dano (piloto × moto), habilidades especiais.

Legado equivalente: `arena.gd` (`resolve`, `parry`, `redirect`, `intimidate`, `assist`) e `desafio.gd`.

- `lance_model.gd`: modelo da lança (ADR-17, ADR-20), com toco lascado e brilho.
- `lance_state.gd`: postura física da lança: baixar, fadiga, tremor, quebra, correção leve do braço (ADR-27); mira de altura e ímã na reta final (ADR-31); mira livre pelo olhar e estocada no modo mouse (ADR-34).
- `hit_zones.gd`: zonas de acerto do conjunto piloto + moto (ADR-27).
- `encounter_resolver.gd`, `joust_rules.gd`: efeito de cada golpe por zona, escudo, choque; números (ADR-17, ADR-27).
- `joust_referee.gd`: varre as lanças contra as zonas, choque, escudeiros, câmera lenta do jogador com energia (ADR-29), previsão do losango de alvo do jogador (ADR-31), hit-stop, vida dupla e fim; aceita vários pilotos, todos contra todos.
- `gun_state.gd`: pente, cadência e recarga da pistola (ADR-46). O árbitro também move as balas, testa cada uma contra as zonas de acerto e aplica a aparada que desvia ou devolve o tiro.
- `fire_trails.gd`: chamas do rastro de fogo na pista, com grade de busca, vida, atraso de armar e `blocking_x` para a IA desviar (ADR-51). O árbitro controla o tanque, o contato, a queimadura e o que apaga o fogo. Também aplica o dano dos pousos e da água do salto (ADR-52).
- `mobile_assist.gd`: ajuda do celular (ADR-57, ADR-58): zonas do rival maiores para os golpes e tiros do jogador (`HitZones.first_hit(..., grow)`). O jogador leva menos dano e causa mais, a aparada perfeita fica mais larga e a câmera lenta rende mais; os rivais demoram mais para atirar e mirar. Tudo em campos próprios (`assist_*`), somados aos da campanha.
