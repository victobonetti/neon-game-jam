# ADR-112: a moto e o piloto se mexem

Status: aceito. Só visual: velocidade, curva e zonas de acerto não mudam.

## Contexto

A moto era uma peça só: as rodas giravam, ela deitava na curva e pronto. Dirigindo, parecia uma estátua.

## Decisão

`BikeMotion` faz a conta, uma vez para todos: rivais, jogadores online, a sua moto por fora e o painel por dentro.

- **Suspensão** nas duas rodas: mergulha na freada, senta na arrancada, sente o asfalto, afunda no pouso. As rodas ficam no
  chão; quem anda é o quadro.
- **Guidão e garfo viram**, com as mãos junto; no cavalo de pau, contraesterço.
- **Empina** na arrancada e no boost; na freada forte a traseira alivia.
- **Piloto**: pendura para dentro da curva com o joelho aberto, deita no tanque a toda, ergue-se na freada, fica em pé nas
  pedaleiras no salto, põe o pé no chão parado, olha por cima do ombro quando alguém cola atrás, ajeita a mão.
- **Detalhes**: faixa na cintura ao vento (dobrada no shader), faíscas da pedaleira com a moto deitada, estouro do escape ao
  soltar o acelerador, motor tremendo parado. Moto batida balança o guidão e perde os retrovisores.
- **Primeira pessoa**: o painel se mexe a 55%, a câmera a uns 15%, e nada mirando. Os ponteiros de velocidade e giro são de
  verdade.

A fita de luz da lanterna ficou de fora: poluiria a tela com quatro motos.

## Consequências

- A arma que se vê continua sendo a da física: `_level()` desfaz nela o balanço do quadro (há teste para isso).
- Garfo, balança e retrovisores são malhas à parte: uns poucos desenhos a mais por moto.
- O Blindado é outro veículo e não entra nisto.
