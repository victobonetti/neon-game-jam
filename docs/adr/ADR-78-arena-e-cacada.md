# ADR-78: Arena de quatro e caçada aos chefes

**Status:** Aceito

## Contexto

O online era só 1 contra 1. O pedido: até quatro jogadores, melhorias contínuas, pontuação
equilibrada e chefes reforçados para enfrentar juntos.

## Decisão

Três modos no mesmo servidor e com as mesmas cartas do ADR-77: DUELO (igual), ARENA e CAÇADA.

### Arena: 2 a 4, cada um por si

- **3, 5 ou 7 rounds, sempre todos.** Ganha quem somar mais pontos, não quem vencer mais rounds.
- **Pontos por round:** 1 por adversário que caiu antes de você; 1 por derrubada; 1 a mais se a vítima
  liderava sozinha (coroa); 1 para quem causou mais dano, com três ou mais na pista.
- **O último round vale o dobro:** dá para virar até o fim.
- **Quem está atrás escolhe melhor, não bate mais forte:** o último troca cada carta mais duas vezes
  e o penúltimo mais uma. A raridade é igual para todos.
- **Desempate:** pontos, rounds em primeiro, derrubadas, dano.

Só o último de pé valendo, todos fugiriam. Só derrubadas valendo, todos se atirariam no mais fraco.
Somando os dois e pondo prêmio na cabeça do líder, vale lutar e vale sobreviver.

### Caçada: 1 a 4 juntos

- **Cinco etapas:** Aríete, Rainha e Sahur em ordem sorteada, o Blindado, e dois chefes ao mesmo tempo.
- **Três vidas da equipe:** se todos caem, gasta-se uma e a etapa recomeça. Quem caiu volta na próxima.
- **Duas cartas por chefe vencido,** uma depois de uma derrota.
- **Sem fogo amigo:** armas, choques, explosões e rastros não machucam companheiros.
- **Reforço:** a vida cresce com a equipe (menos que o número de jogadores) e com a etapa; o dano, pouco.
  Na primeira metade da vida o chefe não cai da moto. Na segunda, um golpe forte decide.

| Chefe | Novo |
| --- | --- |
| Aríete | Investidas de boost. Aparada perfeita abre a guarda (dano ×2,5). Na 2ª fase perde placas e chama um lacaio por jogador. |
| Rainha | Pistola desde o começo. Na 2ª fase, mais dano e rastro de fogo. |
| Sahur | Na 2ª fase chama outro Sahur e o bastão explode. |
| Blindado | Na 2ª fase, sobrecarga, fogo e foguete a cada 5 s, com aviso para quem está na mira. |

### Sala e rede

- **Sala com amigos:** o dono começa quando quiser. **Partida rápida:** começa 15 s depois do segundo
  jogador ou quando enche.
- **Queda:** quem cai fica fora do round e tem 30 s para voltar no seguinte. Se não volta, os outros seguem.
- **Quem cai assiste** pelos olhos de quem está de pé.
- **Plaquinha:** nome na cor da moto acima da barra de vida, visível até 90 m (aliados, 260 m). Na arena,
  também os pontos e a coroa de quem lidera.
- **Os chefes correm no servidor,** com o cérebro do roguelike. Os clientes recebem fotos deles, como
  as de um jogador.
- **Cada um se vê como o lutador 0.** O servidor traduz os números ao enviar.
- Arena e caçada rodam a 60 passos por segundo no servidor, contra 120 do duelo: os golpes são
  varridos entre passos e a máquina gratuita é fraca.

## A observar

Os números vêm de lutas entre robôs. Falta gente jogando para ajustar a vida dos chefes e o peso de
cada ponto.
