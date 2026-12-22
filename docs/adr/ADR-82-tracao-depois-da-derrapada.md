# ADR-82 — Tração aos poucos depois da derrapada

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-22 |
| **Relacionados** | ADR-74 (virar rápido) |

## 1. Contexto
O ADR-74 dava uma arrancada (aceleração ×2,2 por 0,9 s) ao sair do cavalo de pau. O responsável pelo projeto achou que a moto dispara antes de a direção estar certa e pediu algo mais gradual até acertá-la.

## 2. Decisão
- A arrancada sai. Uma derrapada solta o pneu na proporção do quanto girou (1,2 rad ou mais soltam por completo).
- Com o pneu solto, a moto acelera a partir de 25% do normal, e a força volta aos poucos.
- **Com a moto reta e a direção solta, a tração volta inteira em 1,3 s.** Enquanto o piloto ainda vira ou a moto está atravessada na pista, a volta é até 5 vezes mais lenta.
- O giro, a velocidade mínima na derrapada (10 m/s) e o alinhamento ao soltar não mudam.

Vale na pista e no platô, para o jogador e para os rivais, no roguelike e no online. O boost não é afetado.

## 3. Alternativas consideradas
- **Só tirar a arrancada:** a aceleração normal em baixa velocidade ainda é forte com a moto atravessada.
- **Travar a aceleração até alinhar:** quem quer andar atravessado (platô, desvio) ficaria preso.

## 4. Consequências
- Sair do cavalo de pau fica mais fácil de controlar e mais lento: quem erra a direção perde mais tempo.
- Os números ficam em `bike_stats.gd` (`regrip_*`).
- Testes: `tests/vehicle/test_bike_sim.gd`.
