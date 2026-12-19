# tests

Testes automatizados headless (ADR-10). Rodam no CI antes do export web; uma falha bloqueia o deploy.

```bash
godot --headless --path game --script res://tests/run_all.gd
```

## Como escrever um teste
1. Crie `game/tests/<area>/test_<assunto>.gd` (subpastas são descobertas automaticamente).
2. Herde da base e declare métodos `test_*`:

```gdscript
extends "res://tests/test_case.gd"

func test_algo() -> void:
	assert_eq(1 + 1, 2, "soma")
```

Asserts disponíveis: `assert_true`, `assert_false`, `assert_eq`, `assert_almost_eq`, `fail`.

Sempre que possível, o critério "Como verificar" de um ADR vira teste (exemplo: `test_project_config.gd`).
