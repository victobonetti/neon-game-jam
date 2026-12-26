# ADR-164 — LINHA ZERO: o metrô estreito com um trem que atravessa

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-26 |
| **Estende** | ADR-67 (Serra e campo livre), ADR-104 (regras da sala), ADR-155 (bots) |

## 1. Contexto
O responsável pediu um mapa estreito, que favoreça a luta de perto: um metrô cyberpunk pichado e degradado, em círculo, com conexões internas por onde às vezes passa um trem que destrói tudo. O pacote abaixo foi proposto e aprovado por ele.

## 2. Decisão

| Tema | Valor |
|---|---|
| Círculo | raio 55 m, volta de ~346 m, 12 m de largura, teto a 5,4 m |
| Conexões | dois túneis de 8 m em cruz, que abrem perto do círculo; estação de 17 m de raio no centro, com 4 pilares |
| Visão | a parede do miolo limita a menos de 80 m dentro do corredor; nenhuma arma muda |
| Trem | túnel e sentido sorteados pela semente do round; o primeiro a partir de 12 s, depois a cada ~25 s (±4 s); 46 m/s, 48 m |
| Aviso | 4 s: fitas, barreiras e giroflexes vermelhos no túnel certo, buzina, trilho cantando e tremor |
| Dano | derruba jogador e rival; tira 25% da vida de um chefe; o Fantasma atravessa; aura e boost não salvam |
| Abate | de quem feriu a vítima por último |
| Onde entra | duelo e arena online, contra bots e sandbox (botão MAPA) |

- **Paredes de verdade.** `RingTrack.walled` faz a rocha segurar moto, queda, câmera, tiro, foguete, granada, escudo, drone e onda de explosão. Nos outros mapas nada muda.
- **O horário do trem é uma conta.** `MetroTrain` recebe a semente do round e responde onde o trem está em qualquer instante. O servidor manda a semente uma vez, e só ele decide quem o trem pegou (`run_over`).
- O primeiro trem estava previsto para 20 s. Nas medições os rounds daqui duraram de 15 a 60 s, e muitos acabavam antes dele; por isso 12 s.
- **Bots** usam os túneis, esperam o trem fora do trilho e não cruzam a linha durante o aviso.
- O protocolo online passa para a versão 25.

## 3. Consequências
- A caçada aos chefes e o roguelike não usam este mapa por enquanto: o caminhão blindado precisa de mais espaço, e os quatro atos já têm mapa.
- Quem deixava todos os mapas acesos na sala passa a ter este também.
- Bazuca e bomba perdem alcance aqui, porque a onda não atravessa parede. É o efeito desejado.
- Testes conferem que a moto não sai do espaço livre, que nada do cenário invade a pista e que o trem pega só quem está no trilho.
