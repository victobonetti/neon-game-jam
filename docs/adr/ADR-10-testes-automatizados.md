# ADR-10 — Testes automatizados headless executados no CI

| Campo | Valor |
|---|---|
| **Status** | Proposto |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-08, ADR-12 |

## 1. Contexto
O legado já tinha testes headless (`testes/pilotagem.gd` e `testes/combate.gd`) baseados em `SceneTree`. Eles fixam regras precisas (janelas de troca, regras de confronto, risco de inclinação) e passam no Godot 4.8. É um ativo valioso: as regras de feel ficam documentadas como código.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Testar regras de jogo (pilotagem, combate) sem renderização | Must |
| R-02 | Não funcional | Rodar no CI a cada PR | Must |
| R-03 | Não funcional | Relatório legível e código de saída ≠ 0 em falha | Must |
| R-04 | Não funcional | Pouca fricção para escrever um teste novo | Should |

## 3. Opções consideradas
- **Runner próprio** (`extends SceneTree`, como no legado): zero dependências, mas sem asserts ricos nem descoberta automática.
- **GUT (Godot Unit Test):** maduro, roda via CLI, com asserts e doubles.
- **gdUnit4:** rico, com integração ao editor e relatórios JUnit.

## 4. Decisão (proposta)
1. Testes em `game/tests/`, executados com `godot --headless --path game`.
2. Lógica de jogo escrita de forma testável: simulação separada de nós visuais (ver ADR-12).
3. **O framework fica em aberto** até o primeiro sistema testável (provavelmente o modelo da moto). A decisão entre runner próprio, GUT e gdUnit4 será tomada aqui, mudando o status para *Aceito*.
4. Quando houver testes, um job `test` entra no workflow antes do export, e uma falha bloqueia o deploy.

## 5. Consequências
- Por enquanto não há testes nem job de teste. O workflow só exporta.

## 6. Como verificar
Quando aceito: o job `test` aparece no CI e falha se algum teste falhar.

## 7. Quando revisitar
Na implementação do primeiro sistema de gameplay.
