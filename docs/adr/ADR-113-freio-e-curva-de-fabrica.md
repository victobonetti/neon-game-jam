# ADR-113: o freio e as curvas dos PNEUS MACIOS viram padrão

Status: aceito. Altera os números das ADR-74 e 84.

## Decisão

- O que a carta PNEUS MACIOS dava passa a ser de fábrica, para todas as motos: freio de 38 para 47,5 m/s² e curvas 25% mais
  fechadas (normal, no lugar e no cavalo de pau).
- O ângulo até onde a moto solta se endireita sozinha cresceu junto (`max_heading`): sem isso, uma curva curta passava dele
  e a moto ficava torta.
- A entrada gradual da curva (ADR-84) não muda.
- A carta vira **PNEUS DE PISTA**: perde menos velocidade no cavalo de pau e sai dele com o dobro de tração.
- O Blindado segue com os números antigos: ele é pesado.

## Consequências

- Online, o servidor lê os mesmos números para os bots e para a carta: pede um deploy no Render.
