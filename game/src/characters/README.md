# characters

Pilotos e motos: dados (Resources), cenas visuais, animação, ragdoll.

Legado equivalente: `oficina.gd::bike`, `detalhe.gd`, `impacto.gd`.

- `rival_model.gd`: Aoi vista de fora, com telegraph de postura e barras de vida; três paletas (Aoi, verde, roxa) para os rivais (ADR-29).
- `rider_tumble.gd`: piloto arrancado da moto (ADR-35): voo, giro, quique, arrasto e deitar de costas sobre o anel; também leva a câmera do jogador derrubado.
- `rider_arms_model.gd`: corpo do protagonista em primeira pessoa (ADR-49): tronco em mola, pernas, braços com IK, mãos com dedos articulados; a lança e a pistola ficam presas à mão.
- `character_skin.gd`, `models/`: personagem esculpido com esqueleto, na pintura da equipe (ADR-86). Os modelos saem de `tools/personagens`.
- `rider_body.gd`: corpo de quem é visto de fora: tronco em mola, braço na arma, perna na curva, membros soltos na queda.
- `held_arms.gd`: as armas na mão de quem é visto de fora: os outros jogadores e o próprio, na terceira pessoa (ADR-95).
- `weapon_motion.gd`: atraso, coice e troca da arma em primeira pessoa. `spring3.gd` e `limb_ik.gd` são as contas comuns.
