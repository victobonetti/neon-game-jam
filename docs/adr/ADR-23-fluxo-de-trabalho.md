# ADR-23 — Fluxo de trabalho: branch + PR por entrega, merge na main = build de playtest

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-01, ADR-08, ADR-10, plano de implementação |

## 1. Contexto
O deploy publica a `main` no GitHub Pages (ADR-08). O plano valida cada marco com playtest, inclusive no celular. É preciso um fluxo simples que mantenha a `main` sempre jogável e as decisões rastreáveis.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Não funcional | `main` sempre exporta e passa nos testes | Must |
| R-02 | Funcional | Todo merge na `main` vira um build de playtest acessível por link | Must |
| R-03 | Não funcional | Decisões e playtests registrados no repositório | Must |
| R-04 | Não funcional | Processo leve para um time pequeno | Must |

## 3. Opções consideradas
- **Trunk-based com PRs curtos** (escolhido): simples, encaixa no deploy contínuo.
- **Git flow com `develop`/`release`:** pesado para o tamanho do time.

## 4. Decisão
- Trabalho em **branches curtas** (`feature/…`, `fix/…`, `docs/…`; branches de agente seguem o nome designado), sempre com **PR** para a `main`.
- O PR só entra com o CI verde (etapa de testes + export web, ADR-10 e ADR-08) e com ADRs citados ou criados (ADR-01).
- **Merge na `main` = build de playtest** em `https://victobonetti.github.io/neon-game-jam/`.
- **Playtests** registrados em `docs/playtests/AAAA-MM-DD-marco.md`, a partir de `docs/playtests/modelo.md`.
- **Versão:** `application/config/version` com `0.MARCO.PATCH` durante a pré-produção (M1 → 0.1.x, M2 → 0.2.x…). Tag git `v0.X.0` ao concluir cada marco.

## 5. Consequências
- **Positivas:** link de playtest sempre atualizado; histórico claro.
- **Negativas:** quem quiser testar um PR antes do merge precisa rodar localmente (o PR gera o artefato, mas não o publica).

## 6. Como verificar
A `main` nunca fica vermelha; cada marco concluído tem tag e pelo menos um registro de playtest.

## 7. Quando revisitar
Se houver necessidade de builds de preview por PR, ou de releases desktop.
