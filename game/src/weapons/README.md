# weapons

Armas além da lança (ADR-46).

- `gun_model.gd`: pistola low-poly, com clarão de disparo e coice. Serve para o jogador e para os rivais.
- `bullet_fx.gd`: rastros das balas (âmbar; ciano quando devolvidas) e laser vermelho de aviso dos rivais pistoleiros.

A lógica (munição, balas, dano) fica em `src/joust/` (`gun_state.gd`, `joust_referee.gd`).
- `falling_part.gd`: peça solta que cai e some (pente vazio da recarga, ADR-48).
- `fire_fx.gd` + `flame.gdshader`: chamas do rastro de fogo num único MultiMesh, fogo no escapamento e em quem queima, moldura laranja, barra FOGO e sons (ADR-51).
