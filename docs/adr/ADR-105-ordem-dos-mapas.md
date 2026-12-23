# ADR-105 — Ordem dos mapas na sala online

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-104 (regras da sala) |

## 1. Contexto
Com o ADR-104 o dono da sala escolhe quais mapas entram, mas a ordem ainda é sorteada. O responsável pelo projeto pediu para escolher a ordem também.

## 2. Decisão
- **ORDEM: SORTEADA ou ESCOLHIDA**, no duelo, na arena e na caçada (uma por etapa).
- Na ordem escolhida aparece uma casa por round. Tocar num mapa preenche a casa marcada e passa para a seguinte; tocar numa casa volta a ela. O mesmo mapa pode repetir.
- Os rounds a mais, de empates, recomeçam a lista.
- Os convidados veem a ordem antes de começar.

## 3. Consequências
- Precisa de um deploy do Render. Com um servidor sem esta regra, a linha da ordem não aparece.
