# ADR-151 — Granada de aço que acende no aperto da mão

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-143 (a esfera era vermelha e lisa) |
| **Relacionados** | ADR-142 (granada de luz), ADR-149 (evolução só visual) |

## 1. Contexto
O responsável pediu a esfera bem mais detalhada, de metal em todas as formas e com a luz das linhas mudando. Ao
equipar, ela deve estar desligada; a mão aperta e ela ativa, com som e efeito. Ele também viu a mão com defeito.

O defeito: a posição da mão era calculada antes do balanço, do coice e da troca de arma. A mão surgia vazia no
lugar final, a bola subia sozinha até ela, e o antebraço, reto para a frente, tapava os dedos.

## 2. Decisão
- **Esfera:** duas metades de placas de aço com molduras, frisos, parafusos, cubos de latão e um fecho no polo.
- **Formas:** cada carta da granada muda só a luz, até a quinta forma. Âmbar com um cinto; verde com um meridiano;
  ciano com dois; rosa com mais dois anéis; violeta com o fecho aceso. Nada na tela avisa e os números são os das cartas.
- **Ativação:** ela chega apagada e entreaberta. A mão aperta (catraca), as metades travam (baque), a luz corre do
  topo até embaixo, escapa um anel de luz e a mão leva um tranco. A próxima chega apagada outra vez.
- **Mão:** palma em volta da bola, cotovelo aberto para o antebraço entrar de lado, arremesso por cima com golpe de
  pulso, e a mão desce para buscar a próxima. A mão agora segue a bola já com balanço, coice e troca somados.
- Jogar antes de ela acender continua valendo: a ativação é só visual e não atrasa o clique.
- No ar e no estouro, a cor é a das linhas de quem jogou.

## 3. Consequências
- `flash_level` viaja nas regras da arma, como `drone_parts`: todos veem a forma certa, sem mudar o protocolo.
- Gravidade e antimatéria (puxar e destruir rivais) seguem só como proposta.
