# ADR-166 — Traçados livres: LINHA ZERO e Brejo deixam de ser círculo e estádio

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-26 |
| **Substitui** | o formato da pista no ADR-67 (Brejo) e no ADR-164 (LINHA ZERO); o resto deles continua |

## 1. Contexto
O responsável achou os dois mapas lineares e parecidos com os que já existiam. Recebeu o desenho dos traçados novos e aprovou.

## 2. Decisão

| | LINHA ZERO | O Brejo |
|---|---|---|
| Formato | mapa de metrô, com cantos de 45° e 90° | estrada sinuosa entre lagoas, 11 curvas para os dois lados |
| Volta | ~474 m, 12 m de largura | ~763 m, 24 m de largura |
| Por dentro | estação fora do centro, cruzamento, sala de máquinas e cotovelo, ligados por 9 túneis e 6 bocas | a PASSARELA: 7 m de tábuas, sem guarda-corpo, entre as duas curvas que mais se aproximam |
| Risco | o trem em duas linhas | cair na água: volta à pista com o dano da queda da Serra |

- **`PathTrack`**: um polígono de cantos arredondados. O traçado é uma lista de cantos (x, z, raio); a conta de ida e volta entre mundo e pista erra menos de 1 cm.
- **`NetField`**: salas e corredores por dentro da pista. A LINHA ZERO e a passarela usam o mesmo código, com e sem parede.
- **Curva de verdade.** Por dentro da curva o caminho é mais curto, e a moto é puxada um pouco para fora. A câmera e o guidão seguem ajudando.
- **A parede que se vê é a parede em que se bate**: o cenário da LINHA ZERO é traçado a partir da mesma conta que segura a moto.
- Explosão que joga alguém para dentro no Brejo devolve à pista. A água é só para quem entra na passarela.
- **Bots** acham o caminho pela rede de túneis, usam a passarela e só esperam o trem quando não dá tempo de passar.
- O protocolo online passa para a versão 26.

## 3. Medições (simulação, 3 bots na arena)

| Mapa | Rounds terminados | Quedas por minuto, por bot | Paradas de 5 s ou mais |
|---|---|---|---|
| LINHA ZERO | 60 de 60 | 0 | 3 em 60 rounds |
| O Brejo | 22 de 23 em 100 s | 0,05 | 0 |

## 4. Consequências
- Um mapa novo de traçado livre precisa de uma lista de cantos e do cenário.
- Prédios de fora só entram onde a curva deixa espaço (`BrejoArena._fits`).
