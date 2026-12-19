# ADR-02 — Iniciar um projeto novo; o legado fica só como referência

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | docs/legado/mapa-de-features.md, ADR-12 |

## 1. Contexto
O protótipo em `Legado/` (v0.5.1) tem conceitos de jogo fortes, mas falha em jogabilidade e gráficos (ver o mapa de features, §6). Tecnicamente, ele está concentrado num objeto central de quase 1.000 linhas, gera toda a geometria por código, não tem InputMap e desenha a HUD com pixels fixos.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Preservar os conceitos de jogo validados no legado (tabela L-01 a L-21) | Must |
| R-02 | Não funcional | A base de código suporta arte importada (modelos, texturas, animação) | Must |
| R-03 | Não funcional | Sistemas desacoplados e testáveis isoladamente | Must |
| R-04 | Não funcional | O legado continua executável para consulta e comparação | Should |
| R-05 | Restrição | Nenhum código do legado entra sem passar por revisão e reescrita tipada | Should |

## 3. Opções consideradas
- **A. Refatorar o legado aos poucos:** mantém algo jogável o tempo todo, mas o acoplamento via `a.` faz cada mudança mexer em tudo. Arte procedural e HUD em `_draw` exigiriam reescrita de qualquer forma.
- **B. Projeto novo, legado como referência:** arquitetura limpa desde o início. Custo: período sem nada jogável.
- **C. Projeto novo copiando módulos do legado:** acelera, mas importa números mágicos e o acoplamento.

## 4. Decisão
**Opção B.** O novo projeto vive em `game/`. A pasta `Legado/` fica **intacta e somente leitura**, como referência de comportamento: suas constantes e regras podem ser consultadas e reimplementadas, nunca copiadas sem revisão.

Título de trabalho: **"Justa de Neon"**, o nome usado no manual do legado. Pode mudar via ADR futuro.

## 5. Consequências
- **Positivas:** liberdade arquitetural, código tipado, assets reais.
- **Negativas:** sem build jogável até o primeiro vertical slice.
- **Risco:** perder nuances de feel calibradas no legado. **Mitigação:** a tabela de rastreabilidade no mapa de features, e testes do novo modelo de pilotagem que comparam valores-alvo com o legado (por exemplo, tempo de 0 à velocidade máxima).

## 6. Como verificar
- `Legado/` não recebe commits de funcionalidade.
- Cada feature L-xx tem destino registrado (ADR ou backlog) antes do primeiro vertical slice.

## 7. Quando revisitar
Se o primeiro vertical slice atrasar a ponto de justificar reaproveitar módulos específicos.
