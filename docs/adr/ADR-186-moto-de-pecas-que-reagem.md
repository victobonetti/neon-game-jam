# ADR-186 — Moto de peças que reagem

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-29 |
| **Altera** | ADR-85 (desenho da moto), ADR-112 (moto viva), ADR-182 (moto sem rodas) |

## 1. Contexto
O responsável pediu um desenho novo para todas as motos, com três imagens de referência de motos-mecha: peças independentes, que reajam ao turbo, ao impacto e ao freio, por exemplo turbinas que se descobrem ao acelerar. A moto anterior era um corpo só, com dezessete malhas, e o que se mexia nela era a suspensão.

## 2. Decisão
**Três chassis, as mesmas peças.** LEÃO (01, bico de ave, do jogador), ESTRELA (03, farol redondo sob viseira, encosto alto) e JAVALI (04, faróis em gaiola, três canos por lado). Rivais, chefes e jogadores online recebem um deles pela paleta. O LEÃO veste a cor da equipe; os outros dois têm a blindagem na cor clara e faixas da equipe.

**32 peças, uma conta.** `BikeRig` é matemática pura: recebe velocidade, aceleração, acelerador, turbo e queda, e devolve onde está cada peça. Cada mecanismo é um servo com batente, que passa do ponto e estala; as peças de um par abrem em instantes diferentes; cada chapa ainda tem uma mola solta para tremer.

| Situação | O que se vê |
|---|---|
| Parada | tudo fechado, flutua e treme |
| Acelerar | carcaças abrem, primeiro em cima, depois embaixo; as turbinas acendem |
| Turbo | tudo abre: ombreiras, asas, respiros e o pós-queimador do meio |
| Soltar o turbo | o radiador sobe, solta vapor e recolhe |
| Frear | queixo e canards abrem, freio de ar levanta, retrofoguetes na frente |
| Andar de lado, virar | os jatos do lado contrário empurram |
| Esquiva | os jatos daquele lado disparam e as peças jogam |
| Golpe | as chapas do lado atingido tremem mais |
| Queda | peças recolhem no ar e batem no pouso |
| Dano | cinco chapas caem, uma de cada vez, e mostram a mecânica |

**Primeira pessoa.** O painel ganhou tanque e bico facetados, e as peças ao alcance do olho usam a mesma conta. Os retrovisores saíram; a brasa do pós-combustor passou para os respiros. Abrir, fechar, ligar o turbo, frear e soltar vapor têm som, só na moto do jogador.

**Uma malha por moto.** Cada vértice leva o número da peça, e a placa de vídeo o põe no lugar a partir de 64 vetores. Corpo, traço, vidro e jatos são quatro desenhos.

## 3. Alternativas consideradas
- **Um nó por peça:** mais simples, mas seriam 32 peças vezes corpo e traço, por moto. Pesado demais no navegador.
- **Esqueleto com pesos:** faz o mesmo, mas no WebGL passa por uma etapa extra por malha.
- **Um chassi só, com cores diferentes:** perde a silhueta, que é o que distingue um rival de longe.

## 4. Consequências
- Numa cena igual com um rival: 161 desenhos em vez de 183. A moto tem de 11 a 15 mil triângulos; a antiga tinha 22 mil.
- Mexer as peças custa cerca de 0,08 ms de processador por moto e por quadro (antes, 0,005 ms). A mais de 50 m, a conta é feita só um quadro em cada três.
- Montar a primeira moto leva cerca de 80 ms em vez de 52 ms, durante o carregamento.
- A arte das laterais sai de `tools/art/moto.py`. O material de qualquer malha da moto tem de ser um dos que entendem as peças (`paint_rig`, `ink_rig`).
- Nada mudou nas regras, na área que recebe golpe nem na rede.
