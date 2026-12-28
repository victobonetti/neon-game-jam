# ADR-182 — Moto sem rodas no jogo todo, esquiva, trava de mira e rivais adaptados

| Campo | Valor |
|---|---|
| **Status** | Aceito; o casco virado para o movimento saiu (ADR-183) e voltou de outro jeito (ADR-184), que também muda a trava, a esquiva e a aceleração |
| **Data** | 2026-12-27 |
| **Substitui** | ADR-179 e ADR-181 (campo de provas e PLANADOR); a direção do ADR-175 deixa de valer para a moto do jogador e dos rivais de moto |

## 1. Contexto
O responsável aprovou o PLANADOR como o novo padrão do jogo e pediu: tirar a tela de teste do menu; F para travar a mira; espaço como esquiva para o lado das teclas; habilidade no E; e a moto apontada para onde anda, sem impedir o tiro para onde está a mira. Depois pediu carga de cerca de 3 s com um instante de invulnerabilidade, e que chefes e bots fossem adaptados.

## 2. Decisão
**Pilotagem.** WASD move em relação à mira, sem virar a mira. O casco gira para o rumo do movimento; mira, lança e tiro seguem o mouse. Soltou, a moto para. De lado anda a 63% e de ré a 50% da velocidade.

**Esquiva.** Espaço salta 8 m em 0,24 s para o lado apertado (para a frente se nada estiver apertado). Nos primeiros 0,3 s o piloto fica branco e nenhum dano entra. Recarrega em 3 s. No online o servidor confere a carga e a duração.

**Trava de mira.** F prende a mira no rival mais perto do centro da tela; puxar o mouse troca de alvo; F de novo solta.

**Teclas.** Habilidade no E, aparar no Q e no botão direito. Teclas já personalizadas são migradas. No celular, o direcional tem duas dimensões e há um botão para a esquiva e outro para a trava.

**Rivais e bots.** `FloatPilot` pilota no lugar da direção antiga: investe, passa ao lado, rodeia e esquiva quando lê o golpe. O Antípoda flutua e acompanha de perto; O Avesso segue de lado nos combos. O Blindado continua um carro: mira a investida em quem se move devagar ou de lado e volta mais cedo depois de passar.

**Limpeza.** Saíram o campo de provas, o PvP dele, as rodas dos modelos e a batida de derrapagem. O protocolo passou a 32 (casco, nariz e esquiva).

## 3. Consequências
- Medido em simulação, contra um alvo que se move sem se defender, os rivais ferem de 0,6 a 2,6 vezes o de antes (mais o veterano, a Rainha e o Antípoda). Contra quem esquiva na hora, a maioria fere de 15 a 100 por minuto; o Blindado, cerca de 360. A espada do espadachim e o dano do Antípoda foram reduzidos por isso.
- Na Serra, a Rainha passa 21% do tempo no platô (19% antes), nos saltos. O Antípoda não salta mais.
- Cliente antigo não entra no servidor novo: é preciso recarregar a página.
- Os ajustes de curva da pista continuam nas configurações.
