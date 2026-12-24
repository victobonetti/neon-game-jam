# ADR-111: piloto de fato em pé na tela de início

Status: aceito. Completa as ADR-96 e 110. Só visual.

## Contexto

A escultura nasce curvada sobre o tanque, e a ADR-110 a deitou mais. Em pé, a coluna desdobrava pouco e a bacia quase
nada: o tronco caía para a frente e o quadril apontava para trás. A lança ficava perto demais do ombro e o punho
dobrava 85° para segurá-la, o que entortava o braço de metal.

## Decisão

- Quem mais desdobra em `RiderBody.stand` é a bacia (0,64 rad); a coluna completa o resto. A nuca fica em cima da bacia.
- O braço solto cai a prumo, seja qual for a inclinação do peito.
- A lança fica mais atrás e a mão a pega na diagonal da palma (`TitleStage._grip`), pelo lado em que o punho dobra
  menos: uns 30°.

## Consequências

- `test_standing_pose_is_upright` mede tronco, braço, punho e a mão no cabo: se a escultura mudar, ele avisa.
