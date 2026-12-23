# ADR-100 — Trilha de fogo contínua

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-51 (visual do rastro), ADR-60 e ADR-72 (jato), ADR-85 (fogo em tons recortados, só no rastro) |
| **Relacionados** | ADR-75 (aquecimento), ADR-99 (desempenho) |

## 1. Contexto
O rastro era uma fila de chamas soltas, com contorno e cores de desenho, a cada 2 m em alta velocidade. O responsável pelo projeto pediu algo contínuo, menos cartoon, uma trilha de fogo mesmo, mais fácil de identificar.

## 2. Decisão
- **Uma trilha só.** Cada chama do árbitro se liga à anterior do mesmo dono. O trecho entre elas vira uma faixa em brasa no piso e labaredas a cada 0,7 m, que se fundem. O fogo chega até a moto; soltar o comando quebra a trilha.
- **Sem emenda.** O ruído do fogo é lido na posição do mundo, não em cada peça, e as pontas dos trechos se esfumam uma na outra.
- **Cor de coisa quente.** Vermelho escuro, laranja e amarelo claro em transição suave, sem contorno, com fagulhas e um pouco de fumaça no alto. O jato da moto e quem pega fogo usam o mesmo visual. As explosões continuam como eram.
- **O que se vê é o que queima.** A largura das labaredas é o alcance do dano (2,6 m). O brilho no chão vai um pouco além. De dentro do fogo, as labaredas próximas somem para não tapar a tela.
- **Barato.** São duas chamadas de desenho. O shader sabe quando cada peça nasceu e quanto dura, então ela é escrita uma vez só, e não a cada quadro.

As regras e o dano não mudam: o servidor não precisa de deploy.

## 3. Consequências
- Fotos conferidas no Anel, na Serra e no Brejo; testes cobrem buracos na trilha de 6 a 75 m/s e a devolução das peças.
- Muita labareda perto da câmera custa preenchimento de tela em aparelho fraco; a qualidade automática (ADR-83) compensa.
