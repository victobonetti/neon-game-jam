# ADR-68 — Visual próprio dos chefes: o Aríete e a Rainha deixam de parecer motoqueiros comuns

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-22 |
| **Relacionados** | ADR-45 (chefes e paletas), ADR-39 (pisca de golpe), ADR-67 (o Blindado) |

## 1. Contexto
Pedido do responsável pelo projeto: "vamos melhorar os visuais dos dois outros chefes. Pensemos em ideias para deixa-los mais distintos dos simples motoqueiros das fases comuns."

Até aqui um chefe era o mesmo `RivalModel` com outra paleta. De longe não dava para saber quem era o chefe.

## 2. Decisão
O `RivalModel` ganha `style` (vazio, `ariete` ou `rainha`). A sessão passa o estilo do chefe em `rival_styles`. Cada chefe tem peças próprias, uma luz própria e um visual de fase 2.

### O ARÍETE: um aríete de cerco sobre rodas
- 15% maior que uma moto comum.
- Cabeça de aríete de **bronze** na frente do garfo, com **chifres enrolados** dourados.
- **Placas pretas rebitadas** nos flancos (seis), **ombreiras enormes** e **chifres no capacete**.
- **Fornalha** acesa atrás, com grade de ferro e brasa que pulsa, e luz laranja própria.
- **Fase 2** ("AS PLACAS CAÍRAM!"): as seis placas **voam de verdade** para os lados e a fornalha ruge (mais quente e mais forte).

### A RAINHA: realeza de corrida
- **Coroa de neon magenta** flutuando sobre o capacete, girando devagar, e joia na testa.
- **Capa** em seis tiras que tremula atrás com a velocidade.
- **Asas** brancas com filete dourado na carenagem, e luz magenta própria.
- **Fase 2** (fúria): a coroa e a luz ficam **vermelhas** e a coroa gira rápido.

### O BLINDADO (ADR-67)
Já nasce distinto: é um caminhão. Na fase 2 os espinhos ficam em brasa.

### Outras ideias que ficaram para depois
- Entrada de chefe com câmera (cutscene curta) e trilha própria.
- Rastro de cor do chefe no asfalto.
- Lacaios do Aríete com a mesma armadura de bronze, em versão menor.

## 3. Consequências
- Bate o olho e sabe que é chefe, de longe e no escuro (a luz própria ajuda no Brejo).
- A fase 2 fica legível sem texto: placas caindo, coroa vermelha, espinhos em brasa.
- As peças a mais são poucas malhas low-poly por chefe, e há só um chefe por luta.
- Testes: `tests/characters/test_boss_looks.gd`.
