# ADR-16 — Coliseu em anel, batalha contínua, último de pé, até 4 oponentes

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-14, ADR-15, ADR-17, docs/legado/mapa-de-features.md (L-01, L-09, L-15, L-16) |

## 1. Contexto
As arenas do legado são limitadas: na campanha, uma reta de 2,29 km onde cada passagem reseta as posições, contra um único rival em trilho; no Confronto Livre, uma passagem só. O jogador tem pouca agência entre os contatos, e a batalha é picotada.

Decisões do responsável pelo projeto (2026-12-19):
1. Arena **circular, em anel**.
2. A batalha **não para até haver um vencedor**: **último de pé**.
3. **No máximo 4 oponentes.**
4. A **campanha roguelite continua**, como uma sequência de coliseus.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Arena em anel fechado, com vários pilotos simultâneos | Must |
| R-02 | Funcional | Batalha contínua: sem reset entre contatos; o dano acumula | Must |
| R-03 | Funcional | Quem cai está eliminado; vence o último de pé | Must |
| R-04 | Funcional | De 1 a 4 oponentes por batalha (o 1v1 é um caso particular) | Must |
| R-05 | Funcional | Choques de frente acontecem de forma orgânica, sem passagens roteirizadas | Must |
| R-06 | Funcional | Campanha roguelite: sequência de coliseus com melhorias entre eles (L-01, L-08) | Must |
| R-07 | Não funcional | 60 fps na web com 5 motos em cena (ADR-15 R-05) | Must |
| R-08 | Não funcional | O jogador sabe sempre quem vem de frente e quem mira nele | Must |

## 3. Opções consideradas
- **Anel** (escolhido) contra **piso aberto**: o anel canaliza os encontros e torna as aproximações legíveis; o piso aberto dá liberdade, mas espalha a ação e complica câmera e IA.
- **Sentido de corrida:**
  - **fixo**: todos no mesmo sentido; não há choque de frente, o que mata a justa;
  - **livre**: o choque acontece quando dois pilotos se encontram em sentidos opostos, e é preciso poder dar meia-volta.
- **Eliminação:** último de pé (escolhido) contra renascimento com pontos. O renascimento pode virar um modo extra no futuro.

## 4. Decisão
- **Arena:** anel fechado dentro de um coliseu-viaduto (a estética da `arena.webp`, em estilo PS1 pelo ADR-15), com arquibancadas, estandartes e chuva.
- **Sentido livre:** cada piloto escolhe o sentido. A **meia-volta** é uma manobra de pilotagem (candidata: o slide do legado, freio + direção); a forma exata fica no ADR-17.
- **Parede externa inclinada** como elemento de pilotagem (candidata: guardar e ganhar velocidade). O detalhamento fica no ADR-17 e no ADR de pilotagem.
- **Formato:** de 2 a 5 pilotos (jogador + 1 a 4 oponentes). Dano acumulado, sem reset. Queda = eliminação. Vence o último de pé.
- **Campanha:** uma sequência de coliseus com número crescente de oponentes ou oponentes mais fortes, e escolha de melhorias entre eles. O desenho exato da progressão fica para um ADR próprio.
- **Escala:** a velocidade e o diâmetro do anel serão calibrados juntos no protótipo. Os 900 km/h do legado não se aplicam; a referência inicial é algo como 120 a 250 km/h.

## 5. Consequências
- **Positivas:** batalha contínua com decisões o tempo todo (alvo, sentido, linha); a Pressão e a Vetorização orgânicas (ADR-14) surgem naturalmente nos encontros.
- **Negativas:** a IA precisa escolher alvo, perseguir, fugir e se posicionar; a câmera e a UI precisam indicar ameaças múltiplas.
- **Riscos:**
  - caos com 5 motos. **Mitigação:** máximo de 4 oponentes, indicadores de ameaça e IA que não "empilha" no jogador;
  - desempenho na web. **Mitigação:** orçamento do ADR-15.
- Feature do legado afetada: a **Represa** (L-15) e a **Véspera em reta** (L-16) perdem o papel central. O destino delas fica para o backlog (podem virar modo livre e cenário).

## 6. Como verificar
- Protótipo cinza (*greybox*): anel + 1 jogador + 1 a 4 bots simples. Dois critérios: "os encontros acontecem sem roteiro?" e "dá pra entender quem vem de frente?".

## 7. Quando revisitar
Depois do protótipo cinza: diâmetro do anel, velocidade e a possibilidade de mais oponentes.

## 8. Revisões
- **2026-12-19 — ADR-29.** O protótipo da justa passou a ter 3 rivais por padrão (até 4 no código), todos contra todos; vence o último de pé.
