# Catálogo de feedback ao jogador (game UX)

> **Status:** documento vivo. Os princípios estão no [ADR-19](../adr/ADR-19-ux-clareza-e-feedback.md). Cada mecânica nova entra aqui **antes** de ser implementada.
> **Base:** mecânicas dos ADR-14, ADR-16, ADR-17 e ADR-18, vistas **em primeira pessoa** (ADR-24). (Os itens marcados com **(P)** vinham do ADR-17, hoje aceito.)

## Como ler
Cada interação tem três tempos e vários canais:
- **Antecipar:** o jogador vê que algo vai acontecer.
- **Agir:** o jogador vê que o comando foi entendido.
- **Confirmar:** o jogador vê o resultado e o motivo.

Canais: **Mundo** (no próprio 3D: modelo, partículas, luz) · **HUD** · **Som** · **Câmera** · **Vibração** (celular e gamepad).
Regra: toda interação crítica usa **pelo menos dois canais**, e um deles fica no **mundo**. A HUD reforça, não substitui.

## Código de cores e formas (consistente em todo o jogo)
| Significado | Cor | Forma (para não depender só da cor) |
|---|---|---|
| Ataque | vermelho quente | lança **baixada à frente**, apontada para o rival, triângulo ▲ |
| Escudo (aparar) | ciano | **aura/campo de energia** sob e ao redor da moto, hexágono ⬟ |
| Crítico / ponto fraco | **dourado** | estrela ✦, brilho pulsante |
| Dano no **piloto** | branco + vermelho | ícone de capacete |
| Dano na **moto** | laranja | ícone de roda/engrenagem, fumaça |
| Ameaça vindo de frente | brasão do rival + contorno pulsante | seta ▼ sobre a cabeça |
| Perigo para você | vermelho piscando | borda da tela |

---

## A. Pilotagem

| # | Interação | O que o jogador precisa perceber | Antecipar | Agir | Confirmar |
|---|---|---|---|---|---|
| A1 | Acelerar | que está ganhando velocidade | — | botão aceso (toque), motor sobe de tom, moto se agacha | FOV abre, linhas de vento, velocímetro grande |
| A2 | Frear | que está perdendo velocidade | — | luz de freio acende, motor cai, pneu chia | FOV fecha, moto empina para a frente |
| A3 | Direção (inclinação) | para onde a moto vai | indicador de inclinação do aparelho na HUD (celular) | moto e piloto inclinam | rastro de pneu na curva |
| A4 | Parede inclinada do anel | onde ganho velocidade | faixa luminosa na parede ("zona de impulso") | subida: som de vento abafa; descida: whoosh | rastro de luz + pico no velocímetro |
| A5 | Meia-volta (freio forte + direção toda) **(P)** | que dá pra virar e quando é possível | ícone de seta circular quando a velocidade permite | derrapagem com fumaça, som de pneu longo | câmera gira junto; o rival que estava atrás agora está à frente |
| A6 | Limite de aderência (se houver risco de queda) | que estou exagerando | moto treme, pneu chia agudo | — | se cair: câmera de queda, motivo na tela |

## B. Consciência da arena (até 4 rivais)

| # | Interação | O que o jogador precisa perceber | Como |
|---|---|---|---|
| B1 | Quem vem **de frente** | o próximo encontro | marcador grande ▼ com o brasão sobre o rival que vem no sentido oposto; os demais ficam com marcador pequeno |
| B2 | Rival fora da tela | onde ele está | seta na borda da tela com o brasão; o tamanho indica a distância |
| B3 | Mapa do anel | posição e sentido de todos | **minimapa em anel** no canto: pontos coloridos com setinha de sentido |
| B4 | Distância até o contato | quando decidir | anel em volta do rival que **fecha** conforme se aproxima; som do motor dele crescendo (Doppler) |
| B5 | Quem está mirando em mim | ameaça | a lança do rival aponta e **brilha** na minha direção; a borda da tela pulsa no lado dele |
| B6 | Rivais restantes | progresso da batalha | fileira de brasões no topo; o eliminado fica riscado |

## C. O encontro (justa)

| # | Interação | O que o jogador precisa perceber | Antecipar | Agir | Confirmar |
|---|---|---|---|---|---|
| C1 | **Janela de decisão** | "é agora que acelerar ou frear importa" | anel do B4 muda de cor e um som de "tique" marca a entrada na janela | — | — |
| C2 | **Atacar** (acelerar na janela) **(P)** | que vou golpear | — | a lança, sob o braço esquerdo (ADR-20), **baixa à frente e fica vermelha**, piloto se inclina para a frente, ícone ▲ | ver C6 a C10 |
| C3 | **Escudo** (frear na janela) **(P)** | que estou protegido | — | **aura de energia ciano acende sob e ao redor da moto** com zumbido elétrico; a lança volta à postura neutra; ícone ⬟ | ver C10 |
| C4 | **Leitura do rival** (telegraph) | o que ele vai fazer | o rival mostra os **mesmos sinais que eu**: lança baixada vermelha (ataque) ou aura ciano (escudo), com antecedência curta | — | — |
| C4b | **Postura do piloto** (ADR-20) | quem segura a lança e para onde aponta | mão direita sempre no guidão, lança sempre visível sob o braço esquerdo; cruzamento pelo lado esquerdo; se o rival vem pelo outro lado: marcador **"LADO ERRADO"** | — | — |
| C5 | **Como fazer crítico** | o que preciso para acertar crítico | quando as condições são atendidas (ex.: atacando + velocidade alta + alinhado ao centro), um **ponto dourado ✦ pulsa no peito do rival** e a **ponta da minha lança fica dourada**. Se eu desalinhar ou perder velocidade, o brilho apaga | — | — |
| C6 | Contato | o instante | — | — | câmera lenta curta + **congelamento de 2 a 4 frames** + tremor de câmera |
| C7 | Golpe no **piloto** | quem tomou e quanto | — | — | faíscas brancas e vermelhas no peito, som metálico grave, **barra do piloto (capacete)** desce com um "pedaço" piscando, piloto recua |
| C8 | Golpe na **moto** | que a moto sofreu | — | — | faíscas laranja + **peças voando**, som de lata amassando, **barra da moto (roda)** desce, a moto passa a soltar fumaça |
| C9 | **Crítico** | que foi especial e por quê | — | — | **flash dourado** em tela cheia, palavra **"CRÍTICO" ✦**, congelamento mais longo, som de gongo/sino heráldico, multidão ruge, vibração forte |
| C10 | **Aparar** **(P)** | que defendi e puni | — | — | a lança do rival **ricocheteia na aura** com estalo elétrico + "CLANG", onda de choque ciano, o ricochete atinge a **moto dele** (confirmação C8 nele), rival desequilibra, texto **"APARADO"** |
| C11 | Errar / fora de alcance | por que não deu | — | — | whoosh vazio, texto curto com o motivo: **"LONGE DEMAIS"**, **"SEM VELOCIDADE"** |
| C12 | Golpe duplo / colisão | que os dois tomaram | — | — | as duas confirmações ao mesmo tempo, câmera mostra os dois |
| C13 | **Pressão** (ADR-14) | que estou intimidando | ao chegar reto, rápido e centralizado: **o rival treme, olha para os lados, o guidão balança**, o marcador dele ganha um "!" | — | ele **desvia ou freia errado**; texto **"INTIMIDADO"** e a multidão reage |
| C14 | **Vetorização** (ADR-14) | que minha guinada mudou o golpe | — | rastro de guinada, whoosh, a lança corrige visivelmente para o novo lado | se o rival errou por causa disso: texto **"ESQUIVA"** |

## D. Dano e estado

| # | Interação | O que o jogador precisa perceber | Como |
|---|---|---|---|
| D1 | Minha vida dupla | quanto aguento de cada lado | duas barras grandes no canto com ícone de **capacete** e de **roda**; nada de números |
| D2 | Vida dos rivais | quem está quase caindo | barras curtas sobre cada rival (as mesmas duas cores) |
| D3 | Dano visível no **modelo da moto** | sem olhar a HUD | 3 estágios: fumaça leve → carenagem quebrada e faíscas → fogo e farol piscando |
| D4 | Dano visível no **piloto** | idem | armadura riscada → amassada → piloto curvado |
| D5 | Efeito do dano (se a moto danificada perder desempenho) | por que estou mais lento | velocímetro com uma **faixa máxima que encolhe**, motor falhando no som |
| D6 | Prestes a cair | urgência | borda vermelha pulsando, batimento/alarme grave, a barra crítica pisca |
| D7 | Eliminação (minha ou de rival) | quem caiu e por quê | queda com câmera rápida, **brasão riscado** no topo, faixa curta: "VESPA DERRUBADA — CRÍTICO" |

## E. Estrutura da partida e campanha

| # | Interação | Como |
|---|---|---|
| E1 | Início da batalha | tela de versus com os brasões e as ilustrações (retratos pontilhados, ADR-15), contagem regressiva com som |
| E2 | Fim da batalha | tela com o resultado e o **motivo** ("Derrubado por CORVO — golpe na moto") e um resumo curto (críticos, aparadas) |
| E3 | Escolha de melhoria | 3 cartas com ícone grande + efeito em **uma frase**; ao entrar na próxima batalha, um ícone da melhoria pisca quando ela atua |
| E4 | Progresso da campanha | trilha de coliseus com os brasões dos rivais à frente |
| E5 | Multidão | reage a jogadas boas (crítico, aparada, intimidação): feedback ambiente que ensina o que é "jogar bonito" |

## F. Controles e aprendizado

| # | Interação | Como |
|---|---|---|
| F1 | Botões de toque | grandes, nos cantos, acendem ao pressionar; opacidade configurável |
| F2 | Calibração de inclinação | tela "segure o celular numa posição confortável" + recentrar no pause |
| F3 | Vibração | contato, crítico, dano recebido (Android/gamepad; o iOS web não vibra) |
| F4 | Tutorial embutido | primeira batalha contra um rival lento; dicas de **até 3 palavras** no momento exato, uma vez cada: "ACELERE = ATAQUE", "FREIE = ESCUDO", "BRILHO DOURADO = CRÍTICO" |
| F5 | Pausa | lista visual dos 3 comandos e das 3 cores (ataque, escudo, crítico) |

---

## Lista mínima para o protótipo cinza
Para testar se a jogabilidade se entende, sem arte final:
**B1, B3, B4, C1, C2, C3, C4, C4b, C5, C7, C8, C9, C10, C11, D1, D2, D7, F4**
