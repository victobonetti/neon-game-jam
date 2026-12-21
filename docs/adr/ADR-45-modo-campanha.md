# ADR-45 — Dois modos: arena e campanha roguelite (primeira versão)

| Campo | Valor |
|---|---|
| **Status** | Aceito (revisado pelos ADR-46 e ADR-64) |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-38 (menu só com a arena), ADR-44 (proposta da campanha) |
| **Relacionados** | ADR-16, ADR-39, ADR-41, ADR-42, ADR-43 |

## 1. Contexto
O responsável pelo projeto decidiu manter **2 modos**: o atual (arena com 3 rivais) e uma **campanha** nova, a ser feita agora, a partir da proposta do ADR-44.

As outras perguntas do ADR-44 (duração, morte, armas, chefes) ainda não foram respondidas. Esta versão usa os padrões propostos lá, que podem mudar.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Menu com os dois modos | Must |
| R-02 | Funcional | Sequência de lutas com dificuldade crescente | Must |
| R-03 | Funcional | Depois de cada vitória, escolher 1 entre 3 melhorias | Must |
| R-04 | Funcional | Vida do jogador atravessa as lutas, com cura parcial | Must |
| R-05 | Funcional | 2 chefes com mecânica própria | Must |
| R-06 | Funcional | Derrota encerra a corrida; tela de resumo com nova corrida ou menu | Must |
| R-07 | Não funcional | Reaproveitar a justa do modo arena sem duplicar código | Must |

## 3. Decisão
### Estrutura
- **Menu:** `ARENA: 3 RIVAIS` (como antes) e `CAMPANHA: 8 LUTAS`.
- **Corrida** (`CampaignRun`): estado estático que atravessa as trocas de cena. Guarda a luta atual, a vida, as melhorias e o dano total.
- **Cena da luta** (`campaign_session.gd`): herda a justa do modo arena e configura os rivais, os chefes e o jogador a partir da corrida.
- **Telas** (`campaign_overlay.gd`):
  - abertura de cada luta (número, nome, dica);
  - avisos dos chefes;
  - vitória com 3 cartas (mouse ou teclas 1/2/3);
  - derrota e vitória final, com "nova corrida" e "menu".
- **Morte:** recomeça do zero, sem progresso permanente.

### Lutas
| # | Luta | Rivais |
|---|---|---|
| 1 | Aquecimento | 1 novato (60 de vida, quase não apara) |
| 2 | Dupla | 2 comuns (80) |
| 3 | Escudeiros | Muralha (apara muito e no tempo) + comum |
| 4 | **O Aríete** (chefe) | 240 de vida, dano ×1,5, blindado (recebe ×0,5) |
| 5 | Matilha | 3 comuns |
| 6 | Veteranos | 2 veteranos (fintam) + Muralha |
| 7 | Elite | 2 elites (130, dano ×1,25, apara bem) |
| 8 | **A Rainha do Anel** (chefe) | 200 de vida, apara quase tudo, mira o capacete |

A luta 5 do ADR-44 ("Pólvora", com pistoleiro) virou "Matilha" até existirem armas de fogo. A luta 6 ainda não tem os perigos na pista.

### Chefes (primeira versão)
- **O Aríete:**
  - Aparar perfeitamente a carga dele abre a **guarda por 2,5 s**: ele balança e recebe dano ×2,5.
  - Com 50% de vida, **as placas caem** (perde a blindagem), ele acelera e **chama 2 lacaios**.
- **A Rainha do Anel:**
  - Duelista: apara quase tudo, finta e prefere o capacete.
  - Com 50% de vida entra em **fúria**: dano ×1,35 e mais fintas.
  - As fases com pistola e com as luzes apagadas esperam as armas de fogo.

### Entre as lutas
- **Cura:** +30 de piloto e +25 de moto (como no legado); depois de um chefe, +50 nos dois.
- **Melhorias:** 13. As raras aparecem mais depois dos chefes; algumas não repetem.
  - Ponta serrilhada, Couraça, Chassi blindado, Reflexo, Recarga curta, Célula extra e Remendo.
  - Raras: Aura espinhosa, Contragolpe, Tempo faminto, Adrenalina, Lança de titânio e Placas reativas.

### Mudanças no código comum
- **Árbitro:** cada lutador tem vida máxima e modificadores próprios (dano causado e recebido, janela de aparada, espinhos, contragolpe, adrenalina, titânio). No modo arena tudo fica no padrão.
- **IA:** o tempo da aura vira um parâmetro por rival.
- **Rivais:** podem entrar no meio da luta (os lacaios).

## 4. Consequências
- O modo arena não muda.
- As armas (ADR-44, etapa 3) e as fases restantes da Rainha ficam para depois.
- O balanceamento ainda não passou por partidas de verdade.

## 5. Como verificar
- `tests/campaign/test_campaign_run.gd`: 8 lutas, 2 chefes, ofertas sem repetir, efeitos das melhorias, cura.
- `tests/joust/test_referee_modifiers.gd`: multiplicadores de dano, contragolpe e adrenalina.
- Jogar: menu → CAMPANHA → abertura "LUTA 1 / 8" → vencer → escolher melhoria → luta 2.
