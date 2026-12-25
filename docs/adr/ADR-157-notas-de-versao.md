# ADR-157 — Notas de versão na tela, sempre escritas

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Relacionados** | ADR-126 (atualização), ADR-127 (versão automática) |

## 1. Contexto
O jogo se atualiza sozinho e muda várias vezes por dia. O responsável pediu notas na tela depois de cada atualização,
e que elas sejam sempre escritas.

## 2. Decisão
- **Toda publicação tem notas.** Ficam em `game/src/boot/release_notes.gd`, a mais nova no topo, com o número da versão.
- **O CI cobra.** O PR falha se a entrada do topo não for a versão que ele vai ter na main (`tools/desktop/check_notes.sh`).
- **Na tela:** ao abrir o menu depois de atualizar, NOVIDADES mostra o que o jogador ainda não viu, até 3 versões.
  Quem abre o jogo pela primeira vez, ou chega por um convite, não vê.
- Todas ficam no número da versão, no rodapé do menu.
- **Texto:** frases curtas sobre o que muda para quem joga, sem termos de código.

## 3. Consequências
- Se outro PR entrar antes, o número muda e a entrada precisa ser corrigida.
- As notas começam na 0.7.11.
