# ADR-181 — PLANADOR: moto sem rodas que desliza de lado, e PvP no campo de provas

| Campo | Valor |
|---|---|
| **Status** | Substituído pelo ADR-182 |
| **Data** | 2026-12-27 |
| **Complementa** | ADR-179 (NOVA MOBILIDADE TEST) |

## 1. Contexto
O responsável pediu uma moto sem rodas, mais fluida: apertar para a esquerda move para a esquerda, e a moto continua apontada para onde o mouse está. A falta de precisão da direção de hoje vem de o nariz e o caminho serem a mesma coisa. Pediu para fazer no campo de provas do menu e com um modo PvP.

## 2. Decisão
**PLANADOR**, o quarto perfil, que abre na frente:

- O nariz segue a mira. WASD escolhe para onde deslizar em relação a ela, sem virar. Soltou, a moto para.
- Espaço ou Q dá um impulso para o lado apertado.
- Números próprios: velocidade de lado, de ré, agilidade, freio ao soltar e rapidez do nariz.
- Moto desenhada sem rodas (`hover_model.gd`): placas que a seguram no ar, forquilha de lâminas e turbina. Os outros perfis continuam com rodas, porque é com elas que a comparação faz sentido.
- Os testes dos ajustes comparam o PLANADOR com a moto de hoje: em 0,4 s ele sai 6,3 m para o lado; ela, 1,1 m.

**PvP** de até 4, todos contra todos, até 10 derrubadas, numa arena de 150 m com blocos:

- No mesmo servidor do online, em salas separadas (`MobilityRoom`) e mensagens próprias (`lab_*`). O protocolo das partidas continua 31.
- Partida rápida (sempre PLANADOR) ou sala com código, em que o ajuste de quem criou vale para todos.
- Cada aparelho pilota a própria moto e quem atira diz se acertou. O servidor conta vida e placar e recusa tiro rápido demais, em quem caiu ou longe do último lugar do alvo.

## 3. Consequências
- Nada muda nas lutas.
- Por confiar em quem atira, este PvP é fácil de trapacear. Serve para testar entre conhecidos. Se o PLANADOR for para o jogo, o servidor volta a decidir o acerto, como nas partidas.
- Levar o PLANADOR ao jogo é outra decisão: as pistas, os bots e as armas de contato contam com uma moto que anda para onde aponta.
