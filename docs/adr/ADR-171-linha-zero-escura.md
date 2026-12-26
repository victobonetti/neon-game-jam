# ADR-171 — LINHA ZERO mais escura e mais degradada

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-26 |
| **Estende** | ADR-164 (LINHA ZERO), ADR-166 (traçado) |

## 1. Contexto
O responsável pediu iluminação mais baixa e um metrô mais degradado.

## 2. Decisão
- **Luz.** Metade dos tubos do teto está morta, e parte deles pende de uma ponta só. Dos vivos, um terço falha: acende, engasga e apaga. O que sobra são poças de luz com escuro entre elas.
- **Emergência.** Lâmpadas de sódio, laranja, no muro. O vermelho continua reservado ao aviso do trem.
- **Ruína.** Buracos no teto com vergalhões, mais placas arrancadas e enferrujadas, entulho no pé do muro, cabos soltos, vagões encardidos e máquinas apagadas. O chão está mais molhado.
- **Leitura.** Há um mínimo de luz em todo lugar (`DIM`), para o caminho aparecer também na tela do celular. As motos têm farol e o anel colorido no chão, e as portas do trem não escurecem.

## 3. Consequências
- A luz do cenário continua assada nas malhas. As lâmpadas que falham são um desenho só por quadro, com o pisca no shader.
- Vale para todos os modos que usam o mapa: roguelike, online e sandbox.
