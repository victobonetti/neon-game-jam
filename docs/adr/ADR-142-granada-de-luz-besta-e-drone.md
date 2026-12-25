# ADR-142 — Granada de luz, besta de neon e drone caçador

| Campo | Valor |
|---|---|
| **Status** | Aceito, revisado em parte pelo ADR-143 (visual das três, animação da besta e regras da granada) |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-140 (a mão de pesadas tem quatro cartas), ADR-76 (rede: versão 16), ADR-117 (ícones) |

## 1. Contexto
O responsável quis mais armas leves e pesadas. De oito propostas ficaram três: a granada de luz ("algo como a granada do Valorant"), a besta e o drone ("vai em linha reta, e passa a atirar no primeiro inimigo"), todas "futuristas e na estética Akira". Fusões entre armas foram recusadas por serem complexas demais.

## 2. Decisão

**Granada de luz (secundária).** Um clique joga à frente. Estoura ao tocar em algo ou em 0,8 s. Cega quem olha para ela: até 2 s de frente, cerca de 0,5 s de lado, nada de costas, com queda pela distância e bloqueio pelo cenário. Cega também quem jogou. Duas no cinto, cada uma volta em 7 s. O primeiro golpe de verdade num cego vale +40% (o drone não gasta esse bônus).
- Bot cego segue reto, sem atacar nem aparar. Chefe fica cego metade do tempo.
- A tela toma a cor de uma vez e volta aos poucos, sem nunca piscar. A opção CLARÃO ESCURO escurece em vez de clarear, para quem é sensível à luz.

**Besta de neon (secundária).** Segura 0,8 s para carregar, solta para atirar, 1,2 s para rearmar. De 15 a 45 de dano pela carga (×1,8 no capacete). O virote é mais lento que uma bala e cai; a ajuda de acerto compensa a queda.

**Drone caçador (pesada).** Voa reto pela pista a 95 m/s, gruda no primeiro rival a menos de 25 m e atira por 8 s, cerca de 60 de dano no total. As mãos ficam livres. Cai sem achar ninguém em 5 s, com duas balas de pistola, numa explosão, ou se o alvo golpear com ele por perto. Aparar devolve o tiro no próprio drone. Começa com um, cabem dois, e as caixas dão mais.

**Aparência.** `AkiraKit` reúne a paleta: vermelho-cápsula, creme, metal gasto, borracha, adesivos da pílula, etiquetas, listras de perigo e néon. Só as três armas novas usam.

**Melhorias.** 23 cartas (sete da granada, oito da besta, oito do drone), uma alteração em cada arma.

**Mesa de quatro pesadas.** `CardTable` mostra três cartas e corre para os lados com setas, roda, foco ou as teclas 1 a 4. A recomendada continua a primeira. As recomendações das classes não mudaram.

**Código.** `Gadgets` guarda granadas e drones no ar e roda dentro do árbitro. No cliente do online ele só desenha (`mirror`).

**Rede (versão 16).** Cada tiro ganhou um byte de carga; o servidor limita a carga ao tempo que passou desde o último virote. O drone nasce no servidor e os avisos `drone`, `drone_locked`, `drone_shot` e `drone_down` o mantêm igual em todas as telas. `flash_burst` e `blinded` fazem o mesmo com a granada.

## 3. Consequências
- A versão passa para 0.7. Quem estiver com a versão antiga aberta precisa atualizar para jogar online.
- Os números são de partida: dano, tempo de cegueira e vida do drone pedem ajuste depois de partidas de verdade.
- Na terceira pessoa dos outros, a mão com granada ou drone aparece sempre cheia: a contagem não vai na rede.
