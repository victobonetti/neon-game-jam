# ADR-149 — A ordem das cartas não muda os números, e o drone evolui em silêncio

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-146 (níveis, etiqueta, números e sorteio do drone), ADR-141 (contas das cartas), ADR-76 (rede: versão 19) |

## 1. Contexto
O responsável quer a evolução do drone só no visual, sem aviso na tela e sem depender da ordem das cartas, e se preocupa com o balanceamento. Na revisão apareceu um defeito antigo: quando uma carta soma e outra multiplica o mesmo número, a ordem mudava o resultado. Acontecia em cinco pares, de pistola, rastro e drone.

## 2. Decisão

**Contas em ordem fixa, em toda arma:** trocas, depois somas, depois multiplicações. As mesmas cartas dão sempre os mesmos números.

**Evolução só visual.** O drone cresce com o número de cartas dele, quaisquer que sejam. Saem a etiqueta "EVOLUI", a linha NÍVEL e o bônus escondido de dano e resistência. O tamanho também não muda o quanto uma bala pega. O que a carta diz é tudo o que ela faz.

**Números do drone**

| | Antes | Agora |
|---|---|---|
| Dano de fábrica | 54, até +40% pelo nível | 60, fixo |
| BATERIA EXTRA (prata) | +4 s | +3 s |
| CALIBRE (ouro) | +40% | +50% |
| NÚCLEO DE GUERRA (prismática) | +30% e +3 s | +30% e +2 s |
| DUPLA (prismática) | dois drones inteiros | dois drones com 80% do dano |
| FOGO CERRADO com DUPLA | podiam juntar | não saem juntas |

A bateria de prata rendia mais que o calibre de ouro. Agora o dano total por lançamento sobe com a raridade: prata +38%, ouro +50%, prismática +60%.

**Sorteio.** Para quem tem o drone, metade das cartas de arma é dele e a outra metade sai do sorteio de sempre. Antes eram todas, e a primária e a secundária ficavam sem cartas.

## 3. Consequências
- Pistola, rastro e drone podem render um pouco mais ou menos que antes com os mesmos pares de cartas.
- Dois testes guardam a regra: ordem embaralhada em toda arma, e crescer sem mexer nos números.
