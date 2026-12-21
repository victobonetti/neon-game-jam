# ADR-61: Arena com o arsenal completo (pistola incluída)

| Campo | Valor |
|---|---|
| **Status** | Aceito (revisado pelo ADR-63) |
| **Data** | 2026-12-21 |
| **Relacionados** | ADR-46 (pistola), ADR-54 (arsenal), ADR-56 (botões de arma no celular) |

## 1. Contexto
Pergunta do responsável pelo projeto: "E por que não temos a pistola no mobile?"

A pistola não sumia só no celular. A arena dava 2 coldres, e eles estavam ocupados pela bazuca e pelo lança-chamas (ADR-54/55). A pistola só aparecia na campanha.

## 2. Decisão
- A arena é o modo livre e dá **o arsenal completo**: lança, **pistola**, bazuca e lança-chamas.
  - `Loadout` ganha `capacity`.
  - A moto abre quantos coldres forem preciso para as armas que recebe.
- **A campanha não muda:** 2 coldres, e a escolha quando o arsenal enche continua (ADR-54).
- **Tecla 4** seleciona a terceira arma do coldre. No PC: 1 lança, 2 pistola, 3 bazuca, 4 fogo.
- **No celular**, a coluna da direita mostra os quatro botões. Ficaram um pouco mais baixos (24 px) para caber abaixo do terço de cima da tela.

## 3. Consequências
- A pistola está disponível na arena, no PC e no celular.
- Teste: `tests/weapons/test_loadout.gd` (`test_arena_loadout_has_room_for_three`). O teste dos controles de toque confere que os quatro botões cabem.
