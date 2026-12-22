# ADR-76: Servidor do duelo online e como a rede funciona

**Status:** Aceito

## Contexto

O jogo ganhou um modo online, um contra um. O GitHub Pages só entrega arquivos: não roda nada. E o
golpe de lança dura centésimos de segundo a 100 m/s de aproximação, então o atraso da rede não pode
decidir quem acertou.

## Decisão

**O servidor é o próprio jogo, sem tela** (`src/net/pvp_server.tscn`). Mesmas regras, mesmas
simulações, mesmo árbitro: não existe uma segunda cópia do combate para manter. Fala WebSocket, a
única opção que o navegador aceita sem complicação.

**Cada um pilota a própria moto; o servidor julga.**

- O cliente simula a moto dele na hora, sem atraso no comando, e manda uma foto dela 60 vezes por
  segundo (`BikeSample`, 118 bytes): posição, comandos, pose da arma, golpes e tiros.
- O servidor guarda as fotos dos dois e roda o `JoustReferee` um pouco atrás do relógio da partida
  (30 a 300 ms, conforme a rede do mais lento). Assim cada golpe é julgado com a posição verdadeira
  de cada um no mesmo instante, e a rede melhor não dá vantagem.
- Volta para os clientes o que aconteceu (golpe, tranco, queda), a vida e as fotos do rival.
- No cliente, `NetReferee` transforma isso nos sinais de sempre, e a HUD, os sons e os efeitos não
  mudam. `RemoteBike` leva a última foto do rival até o agora com a mesma simulação e desfaz a
  diferença aos poucos.
- Câmera lenta e hit-stop não existem online: o relógio é dos dois.

**O servidor não acredita no cliente.** Ele confere tamanho, números, velocidade máxima, salto de
posição e se a arma está no arsenal, e conta ele mesmo aura, carga, cadência, pente e recarga. Há
limite de mensagens por segundo, de tamanho e de conexões. O que ele aceita por confiança é a
pilotagem dentro do possível: um cliente alterado poderia curvar melhor que a moto permite.

**Hospedagem:** `server.Dockerfile` roda em qualquer lugar que aceite Docker e WebSocket;
`render.yaml` deixa o Render pronto. O endereço padrão fica em
`project.godot` (`neon/pvp/server_url`) e pode ser trocado pela variável `PVP_SERVER_URL` do
repositório, por `?servidor=` no link ou pelo campo do lobby. Sem endereço, o lobby avisa.

## Medido

Dois clientes automáticos, com 40 a 56 ms de ida e volta em um e 100 a 130 ms no outro, mais
engasgos de 120 ms: a posição do rival na tela erra 0,09 m (mediana) ao longo da pista e 0,03 m de
lado; em 99% do tempo, até 0,4 m e 0,7 m. O servidor usa 150 MB, 6% de um núcleo com 1 duelo e 22%
com 8 duelos, na máquina de desenvolvimento.

## Alternativas

- **Ponto a ponto (WebRTC):** dispensa servidor de jogo, mas ainda pede um para apresentar os dois,
  falha em parte das redes e deixa um dos jogadores ser o juiz.
- **Servidor em outra linguagem:** mais leve, mas o combate teria de ser reescrito e mantido em dobro.
- **Servidor simula tudo e o cliente só manda comandos:** protege mais, mas a moto passaria a
  responder com atraso ou a ser corrigida no meio da curva.

## Consequências

- Mudou o formato da rede ou uma regra que os dois lados calculam? Suba `PvpWire.VERSION`: versões
  diferentes se recusam em vez de discordar.
- Melhoria nova que age no jogador 0 por índice precisa valer para os dois, ou entrar em
  `PvpRun.BANNED`.
- O CI constrói a imagem do servidor e joga dois duelos contra ela.
