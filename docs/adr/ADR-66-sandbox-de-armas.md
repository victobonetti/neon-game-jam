# ADR-66 — Sandbox de armas no menu principal

| Campo | Valor |
|---|---|
| **Status** | Aceito; mapa e melhorias no ADR-150 |
| **Data** | 2026-12-21 |
| **Revisa** | ADR-38 (o menu ganha mais um modo) |
| **Relacionados** | ADR-54 (arsenal), ADR-61 (arena com arsenal completo) |

## 1. Contexto
Pedido do responsável pelo projeto: uma opção sandbox no menu principal para testar todas as armas num mapa simplificado, podendo ser o do primeiro nível.

## 2. Decisão
- Botão **SANDBOX: TODAS AS ARMAS** no menu, que abre `core/sandbox_session.tscn`: o anel do primeiro mapa.
- O jogador leva **todas as armas do `WeaponCatalog`** (arma nova entra sozinha).
- Três **bonecos**: vêm de frente sem atacar nem aparar e renascem 4 s depois de cair.
- Jogador **invulnerável**, com foguetes, fogo e energia de câmera lenta sem fim, e a lança quebrada volta na hora. A luta nunca termina (`referee.endless`); Esc volta ao menu.

## 3. Consequências
- Para testar o dano sofrido ou a aparada, continua sendo a arena ou o roguelike.
- Teste: `tests/joust/test_sandbox.gd`.
