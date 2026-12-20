# ADR-24 — Câmera somente em primeira pessoa

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Substitui** | ADR-22 (terceira pessoa, sem cockpit) |
| **Relacionados** | ADR-15, ADR-16, ADR-18, ADR-19, ADR-20, docs/legado/mapa-de-features.md (L-18) |

## 1. Contexto
O ADR-22 escolheu a terceira pessoa para mostrar lança, aura e rival. O responsável pelo projeto decidiu: **apenas primeira pessoa**. A pose do ADR-20 (mão direita no guidão, esquerda na lança) favorece essa visão: o jogador vê os próprios braços, o guidão e a lança apontando à frente, como nas justas em primeira pessoa.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Restrição | Toda a jogabilidade em **primeira pessoa**; não há câmera externa durante a corrida | Must |
| R-02 | Funcional | Sempre visíveis na tela: mão direita no guidão, braço esquerdo, lança e ponta da lança | Must |
| R-03 | Funcional | A aura de escudo (ADR-17) é visível em primeira pessoa (brilho no guidão, nas mãos e nas bordas da visão) | Must |
| R-04 | Funcional | Consciência de rivais fora do campo de visão (ADR-16, catálogo B2 e B3) | Must |
| R-05 | Não funcional | Sem enjoo: rolagem com a inclinação e efeitos PS1 moderados e configuráveis | Must |
| R-06 | Não funcional | Sensação de velocidade (FOV dinâmico, vento, vibração) | Must |
| R-07 | Funcional | O jogador **sente a rotação**: inclinar o celular (ou virar no teclado) inclina a moto e a visão junto, de forma suave e proporcional à velocidade (ADR-21) | Must |

## 3. Opções consideradas
- **Terceira pessoa (ADR-22):** substituída por decisão do responsável.
- **Primeira pessoa com cockpit completo do legado** (painel 2D, retrovisores por SubViewport): imersivo, mas custa desempenho na web e ocupa a tela pequena do celular.
- **Primeira pessoa enxuta:** guidão, mãos e lança em 3D low-poly (*view model*), HUD mínima e indicadores de rivais fora da visão.

## 4. Decisão
**Primeira pessoa enxuta**, em todos os momentos de jogo:
- **View model:** guidão, mão direita, braço esquerdo e lança, sempre no quadro. As posturas do ADR-20 e do ADR-17 aparecem nele: lança baixada e vermelha no ataque, aura ciano envolvendo guidão e mãos no escudo.
- **Câmera na cabeça do piloto, inclinando junto com a moto** (R-07): a direção do jogador inclina a moto conforme a velocidade (parada fica em pé; na máxima chega a 40°, modelo do ADR-21), e a visão e o *view model* acompanham 80% dessa inclinação, com uma suavização extra só no visual. A inclinação da parede do anel é compensada pela metade. FOV dinâmico pela velocidade e tremor nos impactos.
- **Momentos especiais também em primeira pessoa:** contato (câmera lenta curta), meia-volta (giro rápido da visão) e queda (a visão tomba, seguida de corte para preto). Menus, garagem e telas de versus/resultado não são câmeras de jogo e ficam fora desta regra.
- **Rivais fora da visão:** setas na borda da tela e minimapa em anel (catálogo B2 e B3) passam de "Should" a essenciais. **Retrovisores** de baixa resolução ficam como opção a avaliar no M3, pelo custo na web.
- O cockpit 2D do legado (L-18) **não volta**; a primeira pessoa é 3D e enxuta.

## 5. Consequências
- **Positivas:** imersão e velocidade; a lança vira o centro da tela, o que reforça a leitura do golpe; não é preciso modelar e animar o corpo inteiro para a câmera.
- **Negativas:** campo de visão menor com até 4 rivais; a meia-volta pode desorientar.
- **Riscos:**
  - enjoo. **Mitigação:** a rolagem nasce da direção do jogador e é suavizada (movimento que ele mesmo causa enjoa menos); fator de rolagem configurável para quem preferir suavizar (`CAMERA_LEAN_FOLLOW`, R-05), FOV configurável, intensidade dos efeitos PS1 configurável (ADR-15 R-07);
  - ser atingido "do nada". **Mitigação:** indicadores de ameaça (B2 a B5) e áudio posicional dos motores.
- O plano de implementação passa a usar primeira pessoa a partir do M1. A IA dos rivais e a progressão da campanha passam a ser os ADRs 25 e 26.

## 6. Como verificar
Em qualquer captura durante a corrida: câmera em primeira pessoa, com guidão, mão e lança visíveis. Não existe código de câmera externa ativável em jogo.

## 7. Quando revisitar
Se o playtest mostrar enjoo persistente ou falta de consciência dos rivais mesmo com os indicadores.

## 8. Revisões
- **2026-12-19:** a câmera deixou de ter rolagem reduzida (era 30% da inclinação da moto). O responsável pelo projeto pediu que o jogador sinta a rotação: inclinar o celular inclina a moto, em primeira pessoa (R-07). Na mesma revisão foi corrigido o sentido da inclinação, que estava invertido (virar à direita inclinava para a esquerda).
- **2026-12-19 (2):** no playtest em celular, a inclinação 1:1 e instantânea ficou brusca. A inclinação passou a depender da velocidade e a ser suavizada (curvas do legado, ver ADR-21 §8), e a câmera acompanha 80% dela (`CAMERA_LEAN_FOLLOW` = 0,8).
- **2026-12-20 (ADR-34):** no modo mouse a câmera gira sobre a moto (até 120° para cada lado).
