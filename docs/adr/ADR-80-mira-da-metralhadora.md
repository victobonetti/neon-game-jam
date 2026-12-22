# ADR-80: Mira da metralhadora

**Status:** Aceito

## Contexto

Sem mirar, a metralhadora só tinha um ponto de 2 px no centro da tela. Mirando (F), a alça de ferro
tapava o alvo e o anel não dizia onde as balas podiam cair.

## Decisão

- **Do quadril:** retículo de quatro traços. O vão é o erro de verdade do próximo tiro
  (`Bike.mg_spread_now`), então abre com o cano quente e muda junto com as melhorias.
- **Mirando:** mira holográfica em cima da alça, uma janela aberta com ponto e anel. A massa de ferro
  da ponta foi dobrada para não tapar.
- **Vermelho** quando há um adversário de pé na linha de tiro. Companheiros da caçada não contam.
- **Recarregando,** um arco dourado no lugar do retículo.
- Sem mouse (toque, teclado), o retículo segue o ponto para onde a arma aponta sozinha.

É só informação: dano, erro e cadência não mudaram.
