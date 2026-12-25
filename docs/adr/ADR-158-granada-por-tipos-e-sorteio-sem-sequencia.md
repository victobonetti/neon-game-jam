# ADR-158 — Granada que muda de tipo e sorteio sem sequência

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-142 e ADR-143 (estouro da granada), ADR-149 e ADR-151 (forma pelo número de cartas), ADR-152 (requisito da antimatéria), ADR-154 (raridade por round e giro das armas) |
| **Relacionados** | ADR-157 (notas de versão) |

## 1. Contexto
Com até 2 cartas por arma no online, o drone e a granada paravam na 3ª das 5 formas, e a antimatéria quase não saía. O
responsável não quer a evolução presa ao tamanho da partida. Propôs que cada carta mude o tipo da granada e some
atributos, para que a antimatéria tirada cedo seja mais fraca, e que a granada quique antes de estourar.

## 2. Decisão
**Tipos** (`FlashKind`). Cada carta muda o tipo, a cor e as linhas da granada, e soma um atributo que fica.

| Raridade | Tipo | Atributo que fica |
|---|---|---|
| – | LUZ | – |
| Prata | RÁPIDA | +1 granada, volta 20% mais rápido |
| Prata | DRENO | cura 8 por rival cego |
| Ouro | MAGNÉSIO | cega 35% mais tempo e 30% mais longe |
| Ouro | ALVO | rival cego leva +60% de dano |
| Ouro | ESTRONDO | +20 de dano, a até 9 m |
| Ouro | GRAVIDADE | puxa rivais a até 26 m |
| Prismática | CURTO | o rival cego perde velocidade |
| Prismática | ANTIMATÉRIA | a 1ª de cada luta abre o buraco negro |

- Vale o tipo da carta mais rara; no empate, o da última escolhida.
- ESTRONDO cega metade do tempo só enquanto for o tipo dela. RÁPIDA junta CINTO CHEIO e FÁBRICA DE LUZ.
- **Antimatéria** não pede carta antes. Sozinha fere 60 no piloto e na moto, a até 11 m. Com mais uma prata, 90 e 13,5 m.
  Com mais um ouro, uma prismática ou duas pratas, destrói, a 16 m.

**Quique.** Ela nunca estoura na batida: quica e estoura 0,15 s depois da primeira. No rival, a volta é na conta da
velocidade dele, para ficar perto. Sem bater em nada, estoura em 3 s.

**Sorteio online.** 40% prata, 42% ouro e 18% prismática em todo round; o que pode decidir segue 65% e 35%. A carta de arma
traz sempre uma de cada arma que se tem. A escolha da pesada continua no meio. O roguelike não muda.

**Drone.** A forma vem da raridade: prata 2, ouro 3, mais um com outra carta, prismática 5. Só visual.

## 3. Consequências
- A ordem das cartas só conta no empate de raridade da granada.
- Um buraco negro que destrói gasta as duas cartas da granada no online.
- A caçada usa a mesma raridade do online, então fica mais generosa nas primeiras etapas.
- Os números não foram testados em partidas com gente. `PvpWire.VERSION` = 23.
