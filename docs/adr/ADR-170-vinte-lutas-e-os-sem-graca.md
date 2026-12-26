# ADR-170 — Vinte lutas: a LINHA ZERO vira o quarto ato, com a gangue Os Sem Graça

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-26 |
| **Substitui** | as 16 lutas em quatro atos do ADR-103; a regra "a corrida não passa pelo metrô" do ADR-164 |
| **Estende** | ADR-169 (sorteio dos chefes), ADR-134 (corrida guardada), ADR-71 (bastão), ADR-91 (escopeta) |

## 1. Contexto
O responsável pediu o metrô como o conjunto de fases antes do Universo Torcido, somando 20 lutas, com um chefe simples: uma gangue de motoqueiros palhaços punk ciborgues, "derrote todos para vencer". Eles usam principalmente bastões, além de pistola, escopeta e fogo.

## 2. Decisão

| Ato | Lutas | Mapa | Chefe |
|---|---|---|---|
| 1 | 1–4 | Anel | sorteado entre quatro |
| 2 | 5–8 | Serra | sorteado, sem repetir |
| 3 | 9–12 | Brejo | O Blindado |
| 4 | 13–16 | LINHA ZERO | Os Sem Graça |
| 5 | 17–20 | Universo Torcido | O AVESSO |

**A gangue.** São seis (`CampaignRun.GANG`), três na pista de cada vez. Cai um, entra o próximo do outro lado do mapa. Todos levam o bastão. Um também atira de pistola, um de escopeta (de 9 a 34 m) e dois deixam rastro de fogo. Os que atiram guardam a arma e pegam o bastão de perto. O trem derruba um palhaço como derruba qualquer rival. As cartas contra chefes valem contra eles (`Fighter.crew`), mas eles não têm as proteções de chefe.

**O visual** (`ClownLook`). Máscara de porcelana rachada com metade de aço, um olho de câmera, nariz aceso e dentes de metal. Três cabelos (tufos, moicano e cartola) e seis combinações de tinta. A moto tem buzina de corneta, bolas pintadas e escapamento para cima.

**Dificuldade.** O orçamento de rivais do quarto ato fica entre o do terceiro e o do quinto. As raridades das cartas sobem um pouco mais devagar, para chegar ao mesmo ponto no último ato.

**Corridas guardadas.** Quem parou no Universo Torcido, quando eram 16 lutas, continua nele: a luta anda quatro casas. Os códigos antigos continuam levando ao mesmo ato. Os quatro novos são TRILHO, VAGAO, BUEIRO e PICADEIRO.

## 3. Consequências
- A corrida fica 25% mais longa, com quatro cartas a mais.
- Em lutas simuladas com um piloto automático que não desvia de propósito, a gangue inteira caiu em cerca de 140 s. O dano que ele levou ficou na faixa das lutas comuns do quinto ato.
- A Caçada continua sem o metrô.
