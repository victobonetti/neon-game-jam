# ADR-14 — Pressão e Vetorização emergem da pilotagem, sem botão dedicado

| Campo | Valor |
|---|---|
| **Status** | Aceito (princípio). A forma concreta fica para o ADR de design do combate |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-07, docs/legado/mapa-de-features.md (L-06, L-07, §6.2) |

## 1. Contexto
No legado, **Pressão** (segurar F) e **Vetorização** (X + direção) são habilidades ativadas por botão, com custo de energia e regras numéricas (320 m, 300 km/h, 2,35 m da linha, 40 m). Os conceitos são fortes, mas como botões eles somam comandos num momento já sobrecarregado e parecem "poderes", não pilotagem. Decisão do responsável pelo projeto: os conceitos ficam, os botões saem.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | O conceito de **Pressão** (coragem de chegar rente e rápido intimida o rival) continua existindo | Must |
| R-02 | Funcional | O conceito de **Vetorização** (mudança de trajetória de última hora que reposiciona a lança) continua existindo | Must |
| R-03 | Restrição | **Nenhum** botão ou ação de input dedicado a Pressão ou Vetorização | Must |
| R-04 | Não funcional | O jogador entende os dois efeitos pelo feedback visual e sonoro, sem ler números | Must |
| R-05 | Não funcional | Reduzir o total de comandos em relação ao legado (ADR-07 R-06) | Must |

## 3. Opções consideradas
- **A. Manter como habilidades de botão (legado):** viola R-03.
- **B. Emergentes dos comandos básicos de pilotagem** (velocidade, linha, direção e freio).
- **C. Automáticas por contexto** (o jogo dispara sozinho): elimina a agência; o jogador não sente que causou o efeito.

## 4. Decisão
**Opção B.** Pressão e Vetorização são **consequências de como o jogador pilota**, lidas a partir dos comandos já existentes (acelerar, frear, direção). A forma concreta (gatilhos, intensidade, custos e feedback) será definida no ADR de design do combate. Candidatos em discussão:
- **Pressão:** um "medidor de nervos" do rival cai continuamente enquanto o jogador mantém linha próxima ao centro, velocidade alta e não freia na aproximação final.
- **Vetorização:** uma guinada brusca de direção na janela final é interpretada como vetorização; a lança compensa o alvo automaticamente. Pode se unificar com o slide de esquiva do Confronto Livre (L-09).

## 5. Consequências
- **Positivas:** menos comandos; a habilidade vem da pilotagem, reforçando o pilar "coragem recompensada".
- **Negativas:** efeitos implícitos exigem feedback muito bom (R-04), ou o jogador não percebe que os causou.
- **Risco:** acionamento acidental (por exemplo, uma correção de curva lida como vetorização). **Mitigação:** janela de tempo restrita e confirmação visual clara.
- O sistema de energia do legado perde dois de seus três usos. Se ele continua existindo fica para o ADR de combate.

## 6. Como verificar
- Nenhuma ação de InputMap relacionada a Pressão ou Vetorização (`game/project.godot`).
- Playtest: jogadores conseguem provocar os dois efeitos e explicar como, sem tutorial textual.

## 7. Quando revisitar
Se o playtest mostrar que os jogadores não percebem ou não controlam os efeitos.
