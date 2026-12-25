# ADR-139 — Classes: cada skill com um estilo e um kit de armas

| Campo | Valor |
|---|---|
| **Status** | Aceito; o kit virou recomendação no ADR-140 |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-138 (Fantasma e Pulso), ADR-97 (parada de tempo), ADR-73 (começar só com o bastonete), ADR-136 (escudo no Fantasma), ADR-76 (rede: versão 13) |

## 1. Contexto
O responsável vê um estilo em cada skill: Fantasma com fogo ou escudo, Pulso no corpo a corpo, parada de tempo à distância. O código contrariava isso:
- no Fantasma a moto atravessava tudo, então a batida de escudo nunca acontecia;
- o Pulso facilitava mais a nuke (1,7 s de queda sobre um alvo a 20% do ritmo) que a espada;
- na parada de tempo da campanha as armas andam no tempo normal: cabiam 5 golpes de espada num alvo quase parado.

Ele pediu também um kit inicial, primária e secundária, para cada classe.

## 2. Decisão
| Classe | Kit | Mudança |
|---|---|---|
| **Parada de tempo** | bastonete + pistola | Na campanha, golpes de lâmina e bastão e o escudo só vão a 3× o ritmo do mundo: cabe 1 golpe de espada. Tiro, recarga e a estocada do bastonete seguem no tempo normal. No online nada muda |
| **Fantasma** | escudo + chamas | Com o escudo aberto, bate em vez de atravessar. +40% de dano só para fogo e escudo; +20% para o resto. EMBOSCADA soma 20% |
| **Pulso** | espada + escopeta | Raio de 30 → 20 m. O freio de quem usa dobra enquanto ele vale. Explosão, ou uma nuke chamada por quem é adversário, devolve o ritmo a quem estava preso; com uma nuke sua no ar, o Pulso não prende |

**O kit não conta como arma escolhida.** As cartas continuam mostrando um tipo de cada vez, como antes com o bastonete. Todas as armas seguem disponíveis para qualquer classe.

**Regras da sala.** O que o arsenal barra sai do kit. Com skills desligadas não há classe, e todos começam com o bastonete.

A tela passa a se chamar ESCOLHA SUA CLASSE.

## 3. Consequências
- A primeira luta fica mais fácil que antes, por haver duas armas. O tutorial continua com o bastonete.
- Corridas salvas seguem com as armas que tinham.
- Os kits foram equilibrados no papel; faltam partidas reais.
