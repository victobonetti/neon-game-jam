# ADR-179 — NOVA MOBILIDADE TEST: um campo de provas da moto, separado do jogo

| Campo | Valor |
|---|---|
| **Status** | Substituído pelo ADR-182 |
| **Data** | 2026-12-27 |
| **Complementa** | ADR-66 (sandbox), ADR-123 (menu), ADR-175 (direção livre) |

## 1. Contexto
Um dev da equipe criticou a movimentação da moto e escreveu um guia (Véspera) com outro jeito de pilotar: WASD relativo à câmera, trajetória que abre em relação ao nariz, slide curto, cavalo de pau com saída escolhida e impulso lateral. O responsável pediu uma página no menu para testar essa direção, separada do resto do jogo.

Na `BikeSim`, a moto sempre anda para onde o nariz aponta e vive nas coordenadas da pista. Ensinar o modo novo a ela mexeria em bots, rede, câmera e tutorial antes de se saber se ele é melhor.

## 2. Decisão
Item **NOVA MOBILIDADE TEST** no menu, entre SANDBOX e HISTÓRICO, com cena própria em `src/mobility`.

- **Conta própria** (`MobilitySim`), em coordenadas do mundo, com a velocidade separada do nariz. Do jogo vêm só o desenho da moto, o céu, os sons e as peças de menu. Um teste garante que as duas partes não se usam.
- **Três perfis**, nas teclas 1, 2 e 3:
  - **VÉSPERA** (abre primeiro): reproduz os números medidos do guia.
  - **PESADA**: o meio-termo que propomos para o jogo.
  - **ATUAL**: imitação da moto de hoje. É aproximada: serve para comparar, não para medir a original.
- **AJUSTES**: 26 números, direção pela câmera ou pelo guidão, os testes da página 11 do guia rodados na conta com o valor do guia ao lado, e um código curto para mandar o ajuste a outra pessoa.
- **Campo**: plano de 1 km com slalom, alvos parados e em movimento, e as larguras reais do Anel (28 m) e da LINHA ZERO (12 m), para ver se um ajuste cabe nos mapas.
- **Na tela**: velocidade, energia, ângulo entre nariz e trajetória, rastro no chão, vista de cima e a medida da última manobra.
- Teclado e mouse, controle e toque.

Onde o guia não dá número, o perfil VÉSPERA usa estimativa: velocidade máxima, distância do impulso, aderência e o ângulo do slide. Ficaram de fora travar no alvo, trocar de arma, o Impulso do Shift e a quebra de postura, que não são direção.

## 3. Consequências
- Nada muda nas lutas, e o protocolo online continua 31.
- O que vencer aqui ainda precisa ser refeito na `BikeSim`, com pista inclinada, bots e rede. É outra decisão.
- É provisório: quando a direção for escolhida, o item sai do menu.
