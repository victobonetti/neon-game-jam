# ADR-131 — O Antípoda caça, e o Blindado bate mais

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-115 (Antípoda), ADR-116 e ADR-72 (números do Blindado) |

## 1. Contexto
O responsável achou o robô "burrinho": anda na direção da parede, mal ataca e dá pouco dano. Medido em 2 minutos simulados: cerca de 45% do tempo abaixo de 12 m/s, de 3 a 7 machadadas na 1ª fase e nenhuma onda de pouso acertando. Ele usava o cérebro dos rivais, que dá meia-volta a cada encontro, com uma moto que quase não vira. E caía a 60 m ou mais, com onda de 12 m.

## 2. Decisão
### Antípoda (`robot_brain.gd`)
- De frente, vem com tudo, a 2,6 m de lado: dentro do machado.
- Quem foge é perseguido: ele emparelha, dá 2 machadadas (3 furioso) e **salta por cima**, caindo à frente. O limite existe porque sem ele a perseguição não acabava.
- Quem cola atrás dele o vê frear e virar.
- Gira no lugar como as outras motos, e arranca forte depois de se soltar.
- **Pousos em cima de você** entram no rodízio: freie, acelere ou apare. A onda vai a 16 m (era 12).
- Na metade da vida, cada machadada racha o chão num raio de 13 m.
- Vida 250 → 290; machado 34 → 38 no peito e mais rápido entre golpes; onda 18/20 → 20/22; preso 1,9 → 1,8 s.

### Blindado
- Vida 300 → 350, dano ×1,1, atropelo 12/16 → 15/20, bala da torre 0,09 → 0,14, pausa entre rajadas 3,4 → 2,6 s.
- Atropela e persegue mais, alcança mais rápido e fica zonzo 1,5 s (era 1,8). Os avisos e o jeito de escapar são os mesmos.

## 3. Números (2 min, piloto automático que não apara)
| | Antes | Agora |
|---|---|---|
| Antípoda: tempo quase parado | 40 a 50% | 5 a 7% |
| Antípoda, 1ª fase: dano no piloto / moto | 92–174 / 70–138 | 218–302 / 143–273 |
| Blindado, piloto que segue reto | 236–258 / 231–275 | 331–398 / 365–375 |
| Blindado, piloto que lê os avisos | 43–159 / 29–127 | 104–289 / 54–97 |

## 4. Consequências
- Os números novos do Blindado valem também na Caçada online. O Antípoda continua só na campanha.
- O equilíbrio é de simulação: falta gente jogando.
