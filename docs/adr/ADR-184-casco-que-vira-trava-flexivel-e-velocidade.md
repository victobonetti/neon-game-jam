# ADR-184 — Moto que vira com o piloto, trava flexível, esquiva seca e sensação de velocidade

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-28 |
| **Substitui** | ADR-183 |
| **Altera** | ADR-182 (trava, esquiva e aceleração), ADR-98 (ímã das balas) |

## 1. Contexto
Pedido do responsável, em seis pontos: mais vida; sensibilidade do mouse; a moto virar para onde anda e voltar para a mira ao atacar, sem distorcer o personagem; trava que não acerte sozinha nem impeça o tiro na cabeça; esquiva bem mais rápida, com borrão e vento; aceleração melhor, com efeitos.

## 2. Decisão
**Virada.** O ADR-182 girava só o casco e torcia pernas e tronco do piloto para compensar, e era isso que ficava estranho. Agora moto e piloto giram como uma peça só, em `BikeSim.nose`, por uma mola sem balanço. Atacar, aparar ou mirar chama `square_up()`: a moto volta para a mira em cerca de 0,15 s e fica assim 0,7 s. De ré ela só recua. Sem apertar nada, mantém o rumo, até 100° da mira. Quem ataca usa `pose()` (mira); quem é atingido, `hull_pose()` (o que se vê). Em primeira pessoa o painel não gira. Antípoda e Avesso sempre encaram.

**Trava.** Virou uma coleira. Ao travar, a mira vai até o peito em 0,35 s; depois só é puxada quando o alvo sai de uma folga.

| Arma | Segue o alvo | Folga dos lados | Folga na altura |
|---|---|---|---|
| De tiro | 72% do movimento | 2,4 m | 1,5 m |
| De perto | 100% | 0,45 m | 1 m |

O ímã da bala passa a corrigir só para os lados, na altura em que se mirou (do banco ao capacete), e cai para 35% com a trava ligada.

**Esquiva.** 11 m em 0,14 s (eram 8 m em 0,24 s). A invencibilidade segue em 0,3 s e a recarga em 3 s. Para a frente dá +16 m/s na hora e máxima 24% maior, que some em 1,4 s.

**Aceleração.** Saindo do zero a resposta é 1,7 vez a de antes. Segurar em frente embala até +14% em 2,2 s.

**Efeitos.** `rush_overlay.gd` borra as beiras com 7 leituras da tela e desenha riscos, só acima de 84% da máxima ou na esquiva; na qualidade MÍNIMA ficam só os riscos. `dash_fx.gd` ganhou lâminas de vento no mundo, em malha pronta e reaproveitada.

**Vida.** 100 → 120 na campanha e 150 → 180 no online, bots inclusive. Rivais pilotos ×1,2; chefes iguais.

**Sensibilidade.** 20% a 300%, para o mouse e para o toque, guardada no aparelho.

## 3. Consequências
- Protocolo online 34: a foto da moto leva o ângulo do casco e se a mira está travada. É preciso recarregar a página.
- A folga de distância do servidor cresceu com a esquiva.
- As lutas duram um pouco mais.
