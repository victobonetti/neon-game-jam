# campaign

Modo roguelike (ADR-64, substitui a campanha fixa do ADR-45).

- `campaign_run.gd`: `CampaignRun`, o estado da corrida (luta atual, vida, melhorias, dano total, semente), o gerador das 16 lutas (`generate(seed)`), os perfis de rival, o orçamento de ameaça (`POOL`, `BUDGET`) e as melhorias. `start_at()` começa direto numa luta.

A cena da luta fica em `src/core/campaign_session.gd` e as telas em `src/ui/campaign_overlay.gd`.

## Mapas e chefes
Lutas 1–4 no Anel, 5–8 na Serra, 9–12 no Brejo, 13–16 no Universo Torcido (`CampaignRun.map_of(i)`, ADR-67, ADR-103). As lutas 4, 8, 12 e 16 são chefes (`BOSSES`): cada um tem `from_act`, e `pick_bosses` sorteia um por ato. O Blindado (ADR-68) só sai no 3º ato. O chefe do 4º ato está em aberto: por enquanto volta o do 1º, mais forte. A vida dos rivais varia com a luta (`HEALTH_SCALE`, ADR-65 e ADR-67).

## Códigos (ADR-47, ADR-64)
`PALAVRA-SEMENTE` (ex.: `CHIFRE-1234`). `parse_code()` devolve `{level, seed}`.

## Cartas (ADR-73)
Depois de cada vitória, `deal()` põe três cartas em `cards`: duas melhorias do mesmo nível e uma arma. `reroll(i)` troca uma carta (uma vez cada) e `take(card)` fica com ela. `weapons` guarda uma arma por categoria e `equip()` substitui a da mesma.

- `upgrade_catalog.gd`: todas as melhorias. `mods` muda campos das regras de uma arma, `stats` muda a corrida, `bike` muda a moto, `perk` liga um comportamento (código em `joust_referee.gd` ou `bike.gd`) e `instant` age na hora.
