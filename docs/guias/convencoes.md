# Convenções (resumo)

Fonte: [ADR-06](../adr/ADR-06-estrutura-e-convencoes.md), [ADR-07](../adr/ADR-07-entrada-e-controles.md) e [ADR-12](../adr/ADR-12-arquitetura.md).

- **Código em inglês, comentários e documentação em português.**
- GDScript **tipado** (`var speed: float = 0.0`, `func f(x: int) -> void`).
- `snake_case` em arquivos, pastas, variáveis e funções; `PascalCase` em `class_name` e nós; `UPPER_SNAKE` em constantes; `_` como prefixo de privados.
- Uma feature por pasta em `game/src/<feature>/`, com cena, script e recursos juntos, e um README.
- **Entrada só por ações do InputMap.** Nada de `KEY_*` na lógica.
- **Balanceamento em Resources** (`.tres`), nunca números mágicos.
- Filhos emitem sinais; pais chamam métodos. Ninguém acessa a raiz para pegar estado.
- UI com `Control` + temas + `tr()`.
- Fontes embutidas, nunca `SystemFont`.
- Versione os arquivos `.uid`. Não versione `.godot/` nem `build/`.
