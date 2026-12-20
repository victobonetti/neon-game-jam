# ADR-19 — UX: clareza acima de complexidade; toda mecânica tem feedback visível

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-14, ADR-15, ADR-17, ADR-18, docs/design/catalogo-de-feedback.md |

## 1. Contexto
No legado, as regras dependem de números lidos no manual (2,35 m, 320 m, 105 m, 300 km/h), e o feedback é sobretudo textual. O responsável pelo projeto definiu: **as coisas têm que ser claras para o jogador, sem complexidade excessiva**. Precisa ser visível como acertar um crítico, quando a moto sofre dano, e assim por diante. A baixa resolução (ADR-15) e a tela de celular (ADR-18) tornam isso ainda mais exigente.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Não funcional | Toda mecânica é entendida pelo que se vê e ouve, sem ler números nem manual | Must |
| R-02 | Funcional | Cada interação crítica tem antecipação, ação e confirmação | Must |
| R-03 | Funcional | Pelo menos dois canais por interação crítica, sendo um deles no mundo 3D | Must |
| R-04 | Funcional | **Condição de crítico visível antes do golpe** | Must |
| R-05 | Funcional | Dano em piloto e moto distinguíveis por cor, forma, som e estado visual do modelo | Must |
| R-06 | Não funcional | Código de cores único em todo o jogo, sempre acompanhado de forma (daltonismo) | Must |
| R-07 | Não funcional | Texto em tela de no máximo 3 palavras durante a ação, legível em 640×360 | Must |
| R-08 | Funcional | Todo resultado informa **o motivo** (por que ganhei, perdi, errei) | Must |
| R-09 | Não funcional | Aprendizado sem tela de manual: tutorial embutido no jogo | Should |

## 3. Opções consideradas
- **Feedback mínimo + manual** (legado): barato, mas falha em R-01.
- **HUD carregada de indicadores:** informa, mas compete com a ação e não cabe em 640×360.
- **Feedback diegético primeiro** (no modelo, na lança, nas partículas e no som), com HUD enxuta de reforço.

## 4. Decisão
**Feedback diegético primeiro, HUD enxuta.**
- O **catálogo de feedback** (`docs/design/catalogo-de-feedback.md`) é a fonte da verdade do que o jogador precisa perceber. Uma mecânica nova entra no catálogo antes de ser implementada.
- **Código de cores e formas**, conforme o catálogo: vermelho ▲ = ataque, ciano ⬟ = guarda, dourado ✦ = crítico, capacete = dano no piloto, roda/laranja = dano na moto.
- **Crítico telegrafado:** um ponto dourado no rival e uma ponta dourada na lança quando a condição de crítico é atendida.
- **Dano em estágios no modelo** (moto e piloto), além das barras.
- O **protótipo cinza** (ADR-16) inclui a lista mínima de feedback do catálogo. Sem ela, o playtest não vale.

## 5. Consequências
- **Positivas:** jogo entendível no celular e sem tutorial textual; o design fica forçado a ser simples. Se uma mecânica não pode ser mostrada, ela é complexa demais.
- **Negativas:** custo de arte e áudio para cada feedback (partículas, estados de modelo, sons); fica mitigado pelo estilo lo-fi (ADR-15).
- **Risco:** poluição visual com 5 motos. **Mitigação:** hierarquia, com destaque total só para quem vem de frente (catálogo B1).

## 6. Como verificar
Playtest com jogador novo, sem instrução: depois de 2 batalhas, ele sabe explicar como fazer crítico, como defender e como saber que a moto está danificada.

## 7. Quando revisitar
A cada playtest; o catálogo é atualizado continuamente, e este ADR só muda se os princípios mudarem.

## 8. Revisões
- **2026-12-19 — revisado pelo ADR-27.** Sem texto de jogo na luta: o resultado se lê pela física (empurrão, piloto jogado para trás, lança que estoura, faíscas), vida em medidores no painel, dano do piloto na vinheta que pulsa, dano da moto em fumaça e faíscas, armadura do rival que cai. Câmera lenta só com o capacete na mira.
- **2026-12-20 (ADR-39):** retorno de combate explícito: números, barras, seta de dano, sangue, faíscas em risco, clarão de luz e reação dos atingidos.
