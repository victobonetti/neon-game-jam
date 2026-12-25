# ADR-140 — Armas escolhidas antes de começar; a pesada no meio

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-139 (o kit fixo vira recomendação), ADR-73 e ADR-101 (cartas de arma), ADR-77 (cartas do online), ADR-104 (arsenal da sala), ADR-134 (corrida guardada), ADR-76 (rede: versão 14) |

## 1. Contexto
O kit fixo por classe (ADR-139) deu lugar a um pedido melhor do responsável: o jogador escolhe a primária e a secundária no começo, com recomendações de acordo com a classe. No meio da partida ele escolhe a pesada, e nenhuma outra escolha de arma aparece ("lá pro terceiro round, por exemplo md5").

## 2. Decisão
**Antes de começar.** Depois da classe, `KitPage` mostra a primária e depois a secundária nas mesmas cartas da pesada: arma em 3D, barras e números, como valem no modo que vem aí. Cabem três cartas; as cinco primárias correm para os lados (setas, roda, pontas da tela ou ícones do rodapé). A recomendada é sempre a primeira carta, também na pesada, com borda acesa e etiqueta na cor da classe, e já vem com o foco. A última escolha de cada classe, guardada no aparelho, leva uma etiqueta discreta. A primeira versão, com ícones pequenos numa tela só (0.6.0), foi trocada a pedido, por não mostrar detalhes.

| Classe | Primária | Secundária | Pesada |
|---|---|---|---|
| Parada de tempo | bastonete | pistola | metralhadora |
| Fantasma | escudo | chamas | nuke |
| Pulso | espada | escopeta | bazuca |

**No meio.** Uma vez por partida, a mão de cartas é a escolha da pesada, com as três na mesa e sem troca:
- melhor de 3: 2º round; de 5: 3º; de 7: 4º; de 1: na abertura;
- caçada: na 3ª das 5 etapas;
- roguelike: depois da 7ª luta, para estrear no chefe do 2º ato.

**Nas outras mãos**, três melhorias da mesma raridade, uma delas de arma equipada quando há. Antes eram duas melhorias e uma arma.

**Online.** A escolha vai junto com a classe, ao entrar e ao trocar na espera. O servidor confere: arma que não existe, de outro tipo ou barrada vira a recomendada.

**Regras da sala.** O arsenal vale para a escolha inicial e para a pesada. Sem cartas, a pesada ainda vem. O arsenal ganha SÓ BASTONETE, usado pela JUSTA CLÁSSICA, que continua sendo só justa. As armas não dependem de as skills estarem ligadas.

**Corridas guardadas** seguem. Quem ainda não tinha secundária recebe a da classe, porque as cartas não a dão mais; sem pesada, ela vem na próxima mão a partir da 7ª luta.

## 3. Consequências
- Todos têm duas armas desde o início, e a corrida é construída em volta delas.
- No roguelike, as 7 primeiras lutas são sem pesada. A dificuldade não foi simulada: conferir jogando. O ponto é `CampaignRun.HEAVY_LEVEL`.
- Códigos de luta levam às mesmas lutas de antes, com as armas escolhidas.
