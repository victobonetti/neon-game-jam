# ADR-57: Ajuda do celular — o jogo rouba um pouco para quem joga no toque

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-21 |
| **Relacionados** | ADR-29 (câmera lenta), ADR-35 (queda), ADR-43 (aparar), ADR-45 (modificadores da campanha), ADR-53 (aviso de tiro), ADR-56 (modo celular) |

## 1. Contexto
Pedido do responsável pelo projeto: "Está bastante difícil na versão mobile. Teria alguma forma de roubar um pouco pra quem estiver neste modo?"

No toque é mais difícil:
- mirar fino;
- cortar de lado a tempo de fugir de um tiro;
- acertar a janela da aparada perfeita com um deslize.

Os controles do ADR-56 já ajudam, mas a luta continua calibrada para mouse e gamepad.

## 2. Decisão
Quando o modo celular (ADR-56) está ligado, a luta aplica uma ajuda (`src/joust/mobile_assist.gd`). Ela entra na primeira vez que o modo aparece na luta e vale até o fim dela.

| O quê | Quanto | Em quem |
|---|---|---|
| Dano recebido | × 0,6 | jogador |
| Dano causado | × 1,25 | jogador |
| Janela da aparada perfeita | + 0,1 s | jogador |
| Força que arranca da moto | × 0,6 | jogador |
| Laser antes do tiro | × 1,35 (mais tempo para desviar) | rivais |
| Atraso da mira ao seguir você | × 1,6 (o corte de lado funciona mais) | rivais |
| Correção do braço da lança | × 0,6 | rivais |
| Recarga da câmera lenta | × 1,5 | jogador |
| Gasto da câmera lenta | × 0,7 | jogador |

- A ajuda fica em campos próprios do lutador: `assist_in`, `assist_out`, `assist_parry` e `assist_unseat`.
  - Esses campos se **somam** aos modificadores da campanha (ADR-45), como a Blindagem e o Reflexo.
  - A campanha não apaga a ajuda, e a ajuda não apaga a campanha.
- Vale para todo tipo de dano: lança, choque, bala, fogo e explosão.
- **Sem aviso na tela.** A luta continua sem texto. A ajuda só se percebe na dificuldade.
- PC e gamepad não mudam.

## 3. Consequências
- O celular fica bem mais justo sem mudar a sensação dos golpes: os números e os efeitos continuam os mesmos.
- Os valores são uma primeira calibragem e estão todos em constantes em `mobile_assist.gd`.
- Teste: `tests/joust/test_referee_modifiers.gd` (`test_mobile_assist_favors_the_player`).
