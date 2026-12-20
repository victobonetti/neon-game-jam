# ADR-39 — Retorno de combate explícito: números de dano, barras, sangue, faíscas, reação dos atingidos

| Campo | Valor |
|---|---|
| **Status** | Aceito (números do dano causado revistos pelo ADR-41) |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-27 (nenhum texto de jogo na tela), ADR-19 (lista de sinais ao jogador) |
| **Relacionados** | ADR-15, ADR-35, ADR-37 |

## 1. Contexto
O responsável pelo projeto achou o contato e o dano pouco claros e pediu: deixar mais explícito quando há contato ou quando o jogador recebe dano; voltar a mostrar números na tela; faíscas, sangue e movimento nos atingidos. Pediu também para pensar o conjunto.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Ver quanto dano cada golpe causou, no piloto e na moto | Must |
| R-02 | Funcional | Saber, ao levar dano, quanto foi e de onde veio | Must |
| R-03 | Funcional | O rival atingido reage visivelmente (pisca, torce, balança) | Must |
| R-04 | Funcional | Contato marcado no mundo: faíscas, luz, sangue | Must |
| R-05 | Funcional | Ver quanta vida resta a cada rival por perto | Should |
| R-06 | Não funcional | Sem poluir: textos curtos, só nos golpes que decidem | Must |
| R-07 | Restrição | Leve na web (partículas de CPU, nada de pós-processamento novo) | Must |

## 3. Opções consideradas
- **Só sinais sem texto (ADR-27):** foi o que ficou confuso. Revisado.
- **Números presos ao golpe (escolhida):** convenção de jogos de ação; âmbar e ciano repetem as cores das barras do painel da moto (piloto e moto).
- **Números a partir do evento de golpe:** perderia choques e raspões. Escolhida a **diferença de vida a cada quadro**, que pega tudo.

## 4. Decisão
**Tela (`src/ui/combat_feedback.gd`)**
- **Números de dano**: saltam (crescem e voltam) e sobem por 1,1 s. **Âmbar = piloto, ciano = moto.**
  - No rival: presos a ele no mundo, maiores quando o golpe é grande.
  - Em você: grandes, abaixo da mira, separados para os lados e tremendo no começo.
  - Raspões pequenos se somam até valer um número.
- **Palavras** só nos golpes que decidem: **CRÍTICO!** (dourado), **APARADO** / **APARADA PERFEITA!** (ciano), **DERRUBADO!**. Golpes entre rivais aparecem menores, até 50 m. "Quebrou" ficou fora: a lança quebra em quase todo golpe firme e viraria ruído (as lascas já mostram).
- **Barras sobre os rivais** a até 45 m: piloto (âmbar) e moto (ciano), com moldura na cor da equipe. A parte perdida fica **branca** por 0,45 s e escorre.
- **Seta de dano**: arco vermelho em volta da mira apontando de onde veio o golpe que você levou (1,2 s).
- **Sangue na tela**: respingos nas bordas quando o golpe pega o seu piloto, que escorrem e somem.

**Mundo**
- **Faíscas em risco** (partículas alongadas que apontam para onde voam) e **clarão de luz** no ponto de todo golpe que causa dano; dourados no crítico; ciano na aparada. Choque entre motos: chuva de faíscas e clarão.
- **Sangue** quando o golpe pega o piloto (capacete, peito, braço): jato no sentido do golpe, gotas e **poças no chão** que somem em 8 s. Lo-fi: cubos e placas sem luz.
- **Rival atingido**: pisca (vermelho no piloto, branco na moto, ciano na aparada), o tronco **torce para o lado do golpe e balança** como mola, e a moto dá um pulo curto.
- **Você atingido**: além do tremor e do tranco de câmera que já havia, um **soco de FOV** proporcional ao dano.

## 5. Consequências
- **Positivas:** cada contato é legível na hora; dá para planejar (rival com pouca vida, moto quase quebrada).
- **Negativas:** há texto na tela da justa; a estética fica menos "limpa".
- **Riscos:** poluição visual com 4 pilotos. **Mitigação:** alcance limitado para barras e palavras, palavras só em golpes decisivos, números entre rivais menores.

## 6. Como verificar
`tests/ui/test_combat_feedback.gd`: dano no rival gera número âmbar e ciano presos a ele; dano no jogador vai para a tela com respingos; raspões se somam num número. No navegador, com golpes forçados numa build temporária: número e barra sobre o rival, CRÍTICO, DERRUBADO, rival piscando, números e sangue na tela ao levar dano.

## 7. Quando revisitar
No próximo playtest: tamanho dos números, se as barras devem aparecer só depois do primeiro golpe e quantidade de sangue.
