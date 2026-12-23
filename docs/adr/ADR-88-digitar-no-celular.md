# ADR-88 — Digitar no celular com um campo nativo da página

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Relacionados** | ADR-47 (código de luta), ADR-56 (modo celular), ADR-77 (online) |

## 1. Contexto
No celular, tocar numa caixa de texto não abria o teclado. O navegador só o abre para um campo de verdade da página, e as caixas do jogo são desenho no canvas. O teclado virtual do Godot para web estava desligado; é marcado como experimental.

## 2. Decisão
- `src/ui/touch_text_field.gd` põe um `<input>` transparente exatamente sobre cada caixa: código da luta, nome e código da sala. O toque cai no campo nativo, então o teclado abre por ação direta do jogador, como o iPhone exige.
- Enquanto se digita, o campo aparece no topo da tela, onde o teclado não o cobre.
- Tocar fora fecha. O Enter do teclado envia.
- As teclas e toques do campo não chegam ao jogo; se chegassem, ele sairia do modo celular.
- Só existe em navegador com tela de toque. No computador sem toque nada muda.

O teclado do próprio Godot foi descartado por ser experimental e por pedir o foco depois do toque, num quadro seguinte, o que o iPhone pode recusar.

## 3. Consequências
- Toda caixa de texto nova precisa de `TouchTextField.attach(caixa)`.
- Testado no Chromium emulando um celular, que não mostra teclado. Não testado num aparelho de verdade.
