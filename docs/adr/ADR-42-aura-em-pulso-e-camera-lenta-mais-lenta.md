# ADR-42 — Aura em pulso curto e câmera lenta mais lenta

| Campo | Valor |
|---|---|
| **Status** | Aceito (comando e relógio da aura revistos pelo ADR-43) |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-17 (aura segurada no freio), ADR-37 (escala da câmera lenta) |
| **Relacionados** | ADR-29, ADR-35 |

## 1. Contexto
O responsável pelo projeto pediu duas coisas:
1. Deixar a câmera lenta ainda mais lenta.
2. A aparada (aura) passa a durar muito pouco, menos de um segundo, e exige reação rápida do jogador e dos rivais. Até aqui, segurar o freio deixava a aura acesa o tempo todo, e andar aparado praticamente garantia a vitória.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | A aura não pode ficar acesa indefinidamente | Must |
| R-02 | Funcional | Pulso de menos de 1 s, que exige acertar o momento | Must |
| R-03 | Funcional | Não dá para repetir o pulso sem parar | Must |
| R-04 | Funcional | As mesmas regras valem para os rivais | Must |
| R-05 | Funcional | O jogador vê quanto tempo a aura ainda tem e quando volta | Should |
| R-06 | Funcional | Câmera lenta mais lenta | Must |

## 3. Opções consideradas
- **Aura que gasta energia:** com energia suficiente, ainda daria para andar aparado. Descartada.
- **Pulso com duração fixa e recarga (escolhida):** é o modelo clássico de aparar. O momento do aperto passa a ser a habilidade.

## 4. Decisão
- **Pulso:** apertar o freio (S) ou o clique direito acende a aura por **0,45 s**. Segurar não estende; para acender de novo é preciso soltar e apertar outra vez.
- **Recarga:** **0,6 s** depois que a aura apaga. Um ciclo completo dura cerca de 1 s.
- **Aparada perfeita:** o golpe chega nos primeiros **0,15 s** do pulso (antes, 0,25 s com a aura segurada).
- **Relógio:** a aura conta o tempo do jogo. Na câmera lenta, o braço do jogador continua em tempo real (ADR-37), mas a aura dura mais em tempo real, o que ajuda a acertar o momento.
- **Rivais:** seguem a mesma regra. Cada um acende entre 0,08 e 0,6 s antes do contato. Se acender cedo demais, a aura apaga antes e o golpe entra; assim os rivais também falham.
- **Interface:** com a aura acesa, um anel ciano em volta da mira se esvazia. Durante a recarga, um anel fino se fecha até a aura ficar pronta.
- **Câmera lenta:** ×**0,07** (antes ×0,15).

## 5. Consequências
- Defender passa a exigir leitura: é preciso ver a lança baixando e apertar na hora.
- Frear para fazer curva acende a aura uma vez só, sem prendê-la acesa.
- A câmera lenta mais forte é a ferramenta para acertar esse momento.

## 6. Como verificar
- `tests/joust/test_lance_strike.gd::test_shield_is_a_short_pulse_with_cooldown`
- Jogar: segurar S não mantém a aura acesa; apertar repetidamente não funciona durante a recarga.

## 7. Quando revisitar
- Se aparar ficar difícil demais: aumentar `shield_duration` ou `perfect_parry_window`.
- Se os rivais ficarem fáceis demais: ajustar a faixa de reação deles em `rival_brain.gd`.
