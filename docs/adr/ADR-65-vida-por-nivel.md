# ADR-65 — Vida dos rivais varia com a luta do roguelike

| Campo | Valor |
|---|---|
| **Status** | Aceito (revisado pelo ADR-66) |
| **Data** | 2026-12-21 |
| **Revisa** | ADR-64 (o reforço fixo ×1,25 só no segundo chefe sai) |
| **Relacionados** | ADR-45 (perfis de rival e chefes) |

## 1. Contexto
Pedido do responsável pelo projeto: "Quero que a vida seja variável de acordo com o nível que estamos. Dessa forma, posso cair primeiro com uma rainha nerfada, depois com um aríete mais forte."

No ADR-64 cada perfil tinha uma vida fixa. Só o chefe da luta 8 ganhava ×1,25. A Rainha na luta 4 tinha os mesmos 200 de vida que na luta 8.

## 2. Decisão
- A vida de **todo rival** (comuns, lacaios chamados pelo Aríete e chefes) é a vida do perfil vezes o multiplicador da luta (`CampaignRun.HEALTH_SCALE`):

  | Luta | 1 | 2 | 3 | 4 (chefe) | 5 | 6 | 7 | 8 (chefe) |
  |---|---|---|---|---|---|---|---|---|
  | Vida | ×0,8 | ×0,85 | ×0,95 | **×0,75** | ×1,0 | ×1,1 | ×1,2 | **×1,3** |

- O **primeiro chefe vem enfraquecido** e o **segundo reforçado**, qualquer que seja a ordem sorteada. Exemplos:
  - Rainha na 4ª luta: 150 de vida. Na 8ª: 260.
  - Aríete na 4ª luta: 180 de vida. Na 8ª: 312.
- O **dano** dos chefes também acompanha: ×0,85 na luta 4 e ×1,15 na luta 8 (`BOSS_DAMAGE_SCALE`). O dano dos rivais comuns não muda; a dificuldade deles já sobe pelo orçamento de ameaça (ADR-64).
- A segunda fase dos chefes continua na metade da vida, seja qual for a vida máxima.
- Cada luta gerada guarda `health_scale` (e, nos chefes, `dmg_scale`). A sessão aplica em `_configure_rival`.

## 3. Consequências
- O primeiro chefe ensina o padrão dele sem punir tanto. O segundo é o teste de verdade.
- O começo da corrida fica mais leve, e a Serra começa mais forte que o Anel.
- Para mudar a curva basta editar a tabela.
- Testes: `tests/campaign/test_campaign_run.gd` (`test_health_scales_with_the_level`).
