# ADR-163 — O menu principal é o design system de todas as telas

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-26 |
| **Estende** | ADR-96 (tela de início), ADR-123 (submenus alinhados) |

## 1. Contexto
O responsável pediu que os créditos usassem o design system do menu principal e que um ADR fizesse tudo respeitá-lo. As cores estavam repetidas em cada tela, com pequenas diferenças.

## 2. Decisão
Toda tela do jogo, nova ou alterada, segue o menu principal:

| Peça | Regra | Onde está |
|---|---|---|
| Fundo | painel quase preto; vermelho e creme por cima | `TitleFrame.PANEL`, `TitleLogo.RED`, `TitleLogo.CREAM` |
| Outras cores | ouro = destaque, verde = vitória, vermelho claro = aviso, mais fundo e borda de botão | `MenuPage.GOLD`, `GOOD`, `ALERT`, `FIELD`, `EDGE` |
| Composição | painel de corte inclinado à esquerda e piloto em duas tintas à direita; tela cheia de conteúdo usa a página lisa | `TitleFrame`, `TitleBackdrop`, `MenuPage` |
| Riscos | três traços vermelhos e uma linha fina, em cima e embaixo | `TitleFrame`, `MenuPage` |
| Títulos de destaque | letras cortadas e inclinadas, em vermelho ou creme | `TitleLogo` |
| Itens de lista | texto em maiúsculas; a barra vermelha inclinada marca o apontado | `TitleFrame.dress` |
| Botões | retângulo escuro de borda fina; o escolhido é vermelho | `MenuPage.button`, `paint` |
| Navegação | VOLTAR embaixo à esquerda; Esc fecha; o foco volta ao item de origem | `MenuPage`, `_give_back` |

- Sem cantos arredondados, sem azul ou ciano e sem o estilo padrão do motor.
- Uma peça ou cor que falte entra nesses arquivos, não na tela.

## 3. Consequências
- Um teste recusa cor escrita direto nas telas de menu.
- O que aparece durante a luta (vida, mira, dano) pode ter cores próprias quando a leitura rápida pedir.
- As telas entre lutas (cartas, resultado da corrida e do online) ainda usam a paleta neon antiga. Elas passam para esta regra quando forem alteradas.
- A logo do estúdio (ADR-162) é a marca dele e fica fora da regra.
