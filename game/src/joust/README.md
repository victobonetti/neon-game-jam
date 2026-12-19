# joust

Regras da justa: lança, mira, ataque, aparar, resolução de contato, dano (piloto × moto), habilidades especiais.

Legado equivalente: `arena.gd` (`resolve`, `parry`, `redirect`, `intimidate`, `assist`) e `desafio.gd`.

- `lance_model.gd`: modelo da lança (ADR-17, ADR-20).
- `encounter_resolver.gd`, `joust_rules.gd`: regras do encontro (ADR-17).
- `joust_referee.gd`: detecta cruzamentos, aplica vida dupla, fim da luta.
