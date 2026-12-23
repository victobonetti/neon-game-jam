# ADR-84 — Direção que entra aos poucos

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-74 (virar rápido), ADR-53 (tempo de trava da mira) |
| **Relacionados** | ADR-21 (física da moto), ADR-82 (tração depois da derrapada) |

## 1. Contexto
O responsável pelo projeto achou a direção "muito rápida de uma vez". Três causas: devagar, o guidão ia ao fim em 0,1 s; a curva era proporcional ao guidão desde o começo; e frear no meio da curva trocava a taxa de giro de um passo para o outro.

## 2. Decisão
| Número | Antes | Agora |
|---|---|---|
| Guidão até o fim, devagar / na máxima | 0,10 / 0,38 s | 0,24 / 0,48 s |
| Curva no começo do curso | 100% | 45%, chegando a 100% no fim |
| Giro só com a direção, devagar | 3,4 rad/s | 2,8 rad/s |
| Cavalo de pau, devagar / na máxima | 5,0 / 1,9 rad/s | 3,7 / 1,7 rad/s |
| Entrada do cavalo de pau | na hora | em cerca de 0,3 s, junto com a derrapada |
| Câmera na inclinação | 80%, rápida | 65%, mais macia |

- **Corrigir continua rápido:** voltar ao meio ou trocar de lado usa o ritmo de soltar o guidão (6/s). Só a entrada da curva é contida.
- Tudo sai do estado que já existia (`steering` e `slide`), então o protocolo online não muda.
- A trava da mira do rival antes do tiro sobe de 0,35 para 0,45 s, para desviar na última hora continuar possível.
- Vale para todas as motos, inclusive os rivais.

## 3. Consequências
- A meia-volta devagar passa de cerca de 1 s para 1,2 s.
- Os números ficam em `bike_stats.gd` (`steer_*`, `slide_rate`, `pivot_*`, `drift_*`).
- Testes: `tests/vehicle/test_bike_sim.gd` (`test_turn_builds_up_gradually`, `test_brake_turn_enters_smoothly`).
