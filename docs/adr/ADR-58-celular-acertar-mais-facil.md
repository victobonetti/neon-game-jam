# ADR-58: Celular — acertar os rivais fica mais fácil

| Campo | Valor |
|---|---|
| **Status** | Aceito (substituído pelo ADR-132) |
| **Data** | 2026-12-21 |
| **Relacionados** | ADR-27 (zonas de acerto), ADR-31 (ímã da lança), ADR-46 (pistola), ADR-55 (bazuca), ADR-56 (modo celular), ADR-57 (ajuda do celular) |

## 1. Contexto
Pedido do responsável pelo projeto, depois do ADR-57: "Queria algo pra facilitar acertar os inimigos."

No toque, a lança costuma passar raspando ao lado do rival. Também é difícil saber a hora de baixar a lança. A ajuda do ADR-57 deixa a luta mais justa, mas não faz o jogador acertar mais.

## 2. Decisão
Só com o modo celular ligado (ADR-56). As constantes ficam em `src/joust/mobile_assist.gd`.

### 2.1 Zonas maiores para os seus golpes
- Capacete, peito, braços, moto e rodas do rival **crescem 0,2 m** para a sua lança.
- Para as suas **balas e foguetes**, crescem **0,35 m**.
  - O raio de acerto em cheio da bazuca também cresce isso.
- A previsão de acerto (o losango e o brilho dourado do ADR-31) usa as mesmas zonas maiores.
- Só os golpes do jogador ganham isso (`assist_reach` e `assist_shot_reach` no lutador). As zonas do jogador para os rivais não mudam.

### 2.2 A lança baixa sozinha na reta final
- Na janela de decisão, a última 1,2 s antes do encontro, a lança **baixa por conta própria** se ela estiver na mão.
- Segurar o polegar continua baixando antes, se o jogador quiser.
- **Aparar** (deslizar para cima) manda mais: a lança sobe para aparar.
- O toque continua sendo **estocada**.

### 2.3 Mira mais forte e tiro mais preciso
- Na reta final, o ímã da ponta vai ao máximo, o mesmo da câmera lenta (`magnet_focus`).
- A correção lateral do ímã fica **1,8×** maior.
- O erro dos seus tiros cai para **¼**.

## 3. Consequências
- No celular, basta apontar a moto para o rival: a lança desce sozinha e a ponta corrige para a zona maior.
- O jogador ainda escolhe capacete ou peito (ADR-56) e ainda decide entre aparar e estocar.
- PC e gamepad não mudam.
- Teste: `tests/joust/test_referee_modifiers.gd` (`test_mobile_reach_turns_near_miss_into_hit`).
