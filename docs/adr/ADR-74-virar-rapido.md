# ADR-74 — Virar rápido: giro devagar, cavalo de pau e arrancada

| Campo | Valor |
|---|---|
| **Status** | Aceito (números revistos no ADR-84) |
| **Data** | 2026-12-22 |
| **Relacionados** | ADR-21 (física da moto), ADR-72 (direção livre, §2.6) |

## 1. Contexto
O ADR-72 tirou a meia-volta automática e deixou a direção livre. O responsável pelo projeto achou difícil refazer a volta de 180° na mão e pediu uma forma de virar rápido, talvez com mais giro em baixa velocidade.

Medição da volta de 180° antes desta mudança (anel, 28 m de largura):

- **Só com a direção:** 2,3 a 4,7 s, usando a pista inteira e raspando no muro.
- **Freio + direção:** 0,9 a 1,4 s, mas a moto terminava parada e só voltava a 20 m/s uns 2,3 s depois do começo.
- **Soltar a direção antes de alinhar** deixava a moto atravessada, porque fora do cone ela não se alinhava mais.

## 2. Decisão
Nada volta a ser automático: o piloto gira, e a moto ajuda.

1. **Giro devagar:** até 14 m/s (50 km/h), só a direção gira a moto a 3,4 rad/s (`pivot_turn`). O efeito some aos poucos até 28 m/s (100 km/h). Acima disso a curva é a de sempre, para não mudar a mira na justa.
2. **Cavalo de pau (freio + direção):** 5,0 rad/s devagar e 1,9 na máxima (eram 3,4 e 0,9). Enquanto derrapa, o freio não baixa de 10 m/s (`slide_speed`): a moto gira andando. Freio reto continua parando.
3. **Arrancada (substituída pelo ADR-82):** sair de uma derrapada que girou mais de 1,6 rad dá aceleração ×2,2 por 0,9 s.
4. **Alinhamento:** depois de inverter o sentido, soltar a direção em até 1,2 s termina de alinhar a moto com a pista.
5. **Retorno:** a moto deita na derrapada, sai fumaça da roda de trás (também nos rivais) e o pneu canta (`src/fx/slide_fx.gd`).

Vale para teclado, gamepad e celular (botão de freio + polegar da direção), na pista e no platô da Serra. Os rivais usam a mesma física. O **Blindado** fica com os números antigos, porque é pesado. PNEUS MACIOS também aumenta o giro devagar.

## 3. Alternativas consideradas
- **Tecla de meia-volta automática:** resolve num toque, mas traz de volta o giro que o ADR-72 tirou.
- **Só aumentar o giro em baixa:** ajuda, mas quem vem rápido ainda precisaria parar antes.
- **Aumentar o giro em toda velocidade:** deixaria a mira da lança nervosa na justa.

## 4. Consequências
- Os rivais também voltam mais rápido, então os encontros ficam um pouco mais frequentes.
- Os números ficam em `bike_stats.gd`, no grupo "Virar rápido", e podem precisar de ajuste depois de jogar.
- Na velocidade máxima o cavalo de pau ainda pode encostar no muro.
- Testes: `tests/vehicle/test_bike_sim.gd` (tempo, largura, velocidade de saída, arrancada, alinhamento e curva rápida intacta).
