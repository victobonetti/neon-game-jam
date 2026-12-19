# ADR-22 — Câmera em terceira pessoa, atrás e baixa; sem cockpit

| Campo | Valor |
|---|---|
| **Status** | Substituído por ADR-24 |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-16, ADR-18, ADR-19, ADR-20, docs/legado/mapa-de-features.md (L-18) |

## 1. Contexto
O legado tem cockpit (com arte 2D de painel, mãos e retrovisores em SubViewport) e câmera externa. No novo jogo, o jogador precisa ver **a própria lança e a aura** (ADR-19, ADR-20), **quem vem de frente** (ADR-16) e jogar numa tela pequena de celular (ADR-18).

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Sempre visíveis: mão esquerda, lança e ponta, aura de escudo | Must |
| R-02 | Funcional | O rival que vem de frente fica visível com antecedência | Must |
| R-03 | Não funcional | Sensação de velocidade (FOV dinâmico, proximidade do chão) | Must |
| R-04 | Não funcional | Legível em 640×360 e em celular | Must |
| R-05 | Funcional | Câmeras especiais: contato (câmera lenta), queda, meia-volta | Should |

## 3. Opções consideradas
- **Cockpit (legado L-18):** imersivo, mas esconde a própria lança e a aura (R-01), e os retrovisores custam SubViewports extras (desempenho na web).
- **Terceira pessoa alta:** boa leitura da arena, mas perde a sensação de velocidade.
- **Terceira pessoa atrás e baixa, levemente deslocada para a direita:** mostra a lança à esquerda (ADR-20) e o rival à frente.

## 4. Decisão
- **Terceira pessoa, atrás e baixa**, deslocada para a direita para deixar o lado da lança livre.
- **FOV dinâmico** pela velocidade, rolagem leve com a inclinação, tremor nos impactos.
- **Câmeras especiais:** enquadramento curto no contato (com a câmera lenta automática), câmera de queda e acompanhamento da meia-volta.
- **Cockpit removido** (L-18 descartado conscientemente).

## 5. Consequências
- **Positivas:** leitura de combate; menos custo de renderização.
- **Negativas:** perde a imersão do cockpit.

## 6. Como verificar
Revisão do protótipo: em capturas de tela durante a aproximação, a lança, a aura e o rival que vem de frente estão sempre visíveis.

## 7. Quando revisitar
Se o playtest pedir uma câmera alternativa, como modo opcional.
