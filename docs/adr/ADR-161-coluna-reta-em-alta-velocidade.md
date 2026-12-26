# ADR-161 — Coluna reta em alta velocidade

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-26 |
| **Revisa** | ADR-110 (tronco que vai com o braço), ADR-112 (postura na moto) |

## 1. Contexto
O responsável mandou uma foto do piloto a toda, com a coluna em S. Havia duas causas em `RiderBody`:
- mirando para o lado, cada junta girava em volta da vertical; com o corpo deitado no tanque, isso jogava a junta de cima para o lado;
- quando uma mão não alcançava o guidão ou a arma, só o peito era empurrado, e ele se soltava da cintura.

A mira livre no celular (ADR-160) deixou o defeito mais comum, porque o olhar passou a ir longe para os lados.

## 2. Decisão
O giro do tronco é em volta da própria coluna. Para alcançar com a mão, o tronco inteiro se inclina a partir da bacia, um pouco em cada junta; o que faltar, o quadril desliza no banco.

## 3. Consequências
- Vale para o jogador, os rivais, os chefes montados e os outros jogadores.
- Só visual: mira, alcance e zonas de acerto não mudam.
- Um teste mede o desvio lateral da coluna mirando para quatro lados, em reta e em curva.
