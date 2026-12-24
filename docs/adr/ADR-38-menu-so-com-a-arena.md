# ADR-38 — Menu só com a arena de vários rivais

| Campo | Valor |
|---|---|
| **Status** | Substituído pelo ADR-123 (a arena saiu do menu) |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-09 (cena de entrada com botões de teste por marco) |
| **Relacionados** | ADR-16, ADR-29 |

## 1. Contexto
O menu de entrada acumulou botões de cada marco: justa no coliseu (M2), pilotar no anel (M1) e teste de inclinação (M1). O responsável pelo projeto pediu para tirar do menu tudo que não seja o jogo na arena com vários oponentes.

## 2. Decisão
- O menu tem um único botão, **ARENA: 3 RIVAIS**, que abre a justa no coliseu (`core/joust_session.tscn`).
- Saem do menu "PILOTAR NO ANEL (M1)" e "TESTE DE INCLINAÇÃO (M1)". As cenas continuam no projeto: a sessão de pilotagem é a base da justa, e o teste de inclinação sai junto com `src/controls/spike/` quando o ADR-18 for fechado.

## 3. Consequências
- Quem abre o link cai direto no jogo de verdade.
- Para testar a pilotagem livre ou a inclinação é preciso abrir a cena no editor.

## 4. Como verificar
O build web mostra só o título, a versão e o botão da arena.
