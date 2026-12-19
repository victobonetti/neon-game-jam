# ADR-10 — Testes automatizados headless executados no CI

| Campo | Valor |
|---|---|
| **Status** | Aceito |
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

## 4. Decisão
Aceita em 2026-12-19, no início do M0 (plano de implementação).
1. **Runner próprio mínimo**, sem dependências: `game/tests/run_all.gd` (`extends SceneTree`) descobre todos os `game/tests/**/test_*.gd`, executa os métodos `test_*` e sai com código 1 se algum falhar.
2. Os testes herdam de `res://tests/test_case.gd`, que oferece `assert_true`, `assert_false`, `assert_eq` e `assert_almost_eq`.
3. Lógica de jogo escrita de forma testável: simulação separada de nós visuais (ADR-12).
4. A etapa **Testes** roda no workflow (job "Testar e exportar build web") **antes** do export, reaproveitando o Godot já baixado. Uma falha interrompe o job e bloqueia o export e o deploy.
5. Os critérios "Como verificar" dos ADRs viram testes sempre que possível (por exemplo, o InputMap só com as ações do ADR-17 e do ADR-18).
6. `tests/*` fica fora do export (`exclude_filter` do preset).

Comando:
```bash
godot --headless --path game --script res://tests/run_all.gd
```

## 5. Consequências
- **Positivas:** zero dependências, roda no Godot 4.8 (mesmo padrão dos testes do legado), controle total do formato.
- **Negativas:** sem doubles/mocks nem relatório JUnit. **Revisitar** se a suíte passar de cerca de 200 testes ou se precisarmos de mocks.

## 6. Como verificar
A etapa **Testes** aparece no CI e falha se algum teste falhar. O caminho de falha foi verificado localmente com um teste propositalmente quebrado.

## 7. Quando revisitar
Na implementação do primeiro sistema de gameplay.
