# ADR-07 — Entrada via InputMap, com gamepad de primeira classe

| Campo | Valor |
|---|---|
| **Status** | Aceito; conjunto de ações restringido por ADR-18 |
| **Data** | 2026-12-19 |
| **Relacionados** | docs/legado/mapa-de-features.md §6.2 |

## 1. Contexto
O legado lê teclas fixas (`Input.is_key_pressed(KEY_W)`) e não suporta gamepad nem remapeamento. São mais de 25 comandos, o que o diagnóstico aponta como excesso. Jogos de moto se beneficiam muito de gatilhos analógicos (acelerador e freio progressivos).

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Jogável com gamepad (layout padrão Xbox/PS) | Must |
| R-02 | Funcional | Jogável com teclado + mouse | Must |
| R-03 | Funcional | Remapeamento pelo jogador | Should |
| R-04 | Não funcional | Entradas analógicas (acelerador e freios) preservam a intensidade | Must |
| R-05 | Funcional | Dois jogadores locais com dispositivos distintos (legado L-09) | Should |
| R-06 | Não funcional | Reduzir o número de comandos em relação ao legado | Must |

## 3. Opções consideradas
- **InputMap nativo + ações nomeadas:** padrão da engine, remapeável em runtime.
- **Plugin de input de terceiros:** mais recursos, mais uma dependência.

## 4. Decisão
**Toda leitura de entrada passa por ações do InputMap.** Ler `KEY_*` ou `JOY_*` diretamente na lógica de jogo é proibido.

Conjunto **provisório** de ações já cadastrado no `project.godot`, com teclado e gamepad:

| Ação | Teclado/mouse | Gamepad |
|---|---|---|
| `accelerate` | W | RT (eixo 5) |
| `brake` (antes `brake_front`, renomeada pelo ADR-18) | S | LT (eixo 4) |
| `brake_rear` | Espaço | B / Círculo |
| `steer_left` / `steer_right` | A / D | analógico esquerdo X |
| `shift_up` / `shift_down` | E / Q | RB / LB |
| `lance_attack` | clique esquerdo | A / Cruz |
| `lance_parry` | clique direito | X / Quadrado |
| `pause` | Esc | Start |

A mira da lança, a câmera e as habilidades especiais (câmera lenta, pressão, vetorização) **ainda não têm ação**. O mapeamento depende do ADR de design do combate, que deve reduzir os comandos (R-06).

Para 2 jogadores, as ações são filtradas por `device` em tempo de execução. A implementação fica para quando o modo existir.

## 5. Consequências
- **Positivas:** gamepad e remapeamento sem retrabalho.
- **Negativas:** o mapeamento definitivo depende de decisões de design ainda abertas.

## 6. Como verificar
`grep -rE "KEY_|JOY_BUTTON_|is_key_pressed" game/src` não encontra nada fora de código de UI de remapeamento.

## 7. Quando revisitar
Quando o ADR de design do combate for aceito.
