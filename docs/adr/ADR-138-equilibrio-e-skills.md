# ADR-138 — Equilíbrio das melhorias; Fantasma e Pulso refeitos

| Campo | Valor |
|---|---|
| **Status** | Aceito; Fantasma e Pulso ajustados pelo ADR-139 |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-73 (cartas), ADR-97 (Fantasma e Pulso), ADR-136 (defesa perfeita do escudo), ADR-137 (DISCO AFIADO), ADR-76 (rede: versão 12) |

## 1. Contexto
Uma análise dos números mostrou excesso nas somas de melhorias, sobretudo no online (vida 150), e não nas armas puras. O responsável aprovou os ajustes e pediu mais dois: o Fantasma deixa de atrasar os rivais e ganha outro benefício; o Pulso passa a prender a moto (cerca de 80%) sem atrasar os ataques.

## 2. Decisão
**Bônus de dano somam** em vez de multiplicar: CANHÃO, CONTRAGOLPE, ADRENALINA, FRENESI, TROCA RÁPIDA, EXECUTOR, PRIMEIRO SANGUE, CERCADO, CAÇA-CHEFES e os das skills. Quatro juntos davam quase 7×; agora, 3,25×.

| Carta | Antes → agora |
|---|---|
| PRIMEIRO SANGUE | +60% → +40% |
| CANHÃO DE VIDRO | +60% → +50% |
| QUEBRA-ELMO | ×2,8 → ×2,5 (o texto dizia ×3) |
| ÚLTIMA BALA | ×4 → ×3 |
| NOCAUTE | abaixo de 50% → 30% da vida |
| DISCO AFIADO | sem a velocidade a mais: com ela o dano medido subia 2,6×; fica +30% |
| PONTO FRACO | 7 s e +80% → 5 s e +50% |

**Escudo de choque:** a defesa perfeita só volta depois de 0,6 s fechado. Em toques rápidos ela cobria 60% dos golpes sem gastar a carga.

**Nuke não muda:** é rara, avisada e muito difícil de acertar no centro.

**Fantasma:** 3 s, +30% de velocidade, intocável e atravessando motos, como antes. Não atrasa mais ninguém. Dá +40% de dano, até 2 s depois de acabar, e solta quem está preso num Pulso. MUNDO PESADO vira EMBOSCADA (+60%, até 4 s depois); o id ficou, por causa das corridas salvas.

**Pulso:** por 3 s, a moto de quem ele pega anda a 20% do ritmo (chefes, 60%), sem guarda. Armas, golpes e recargas seguem no tempo normal. Saem os +40% de dano. O boost também solta.

A lentidão é `BikeSim.pace`, um ritmo do passo da moto: a trajetória é a mesma, só mais devagar, então saltos e a fita torcida seguem funcionando, e a velocidade volta no fim. O antigo `time_rate`, que atrasava também as armas, saiu.

## 3. Alternativa recusada
Um limite geral de 80% da vida por golpe no online. O responsável preferiu equilibrar carta por carta, sem regra global.

## 4. Consequências
- Ainda dá para derrubar num golpe com três cartas certas ou com a nuke no centro e um bônus.
- `PvpWire.VERSION` passou a 12.
- Machado e escopeta podem ter ficado fracos demais; esperar partidas reais.
