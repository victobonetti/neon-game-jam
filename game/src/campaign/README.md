# campaign

Modo roguelike (ADR-64, substitui a campanha fixa do ADR-45).

- `campaign_run.gd`: `CampaignRun`, o estado da corrida (luta atual, vida, melhorias, dano total, semente), o gerador das 8 lutas (`generate(seed)`), os perfis de rival, o orçamento de ameaça (`POOL`, `BUDGET`) e as melhorias. `start_at()` começa direto numa luta.

A cena da luta fica em `src/core/campaign_session.gd` e as telas em `src/ui/campaign_overlay.gd`.

## Mapas e chefes
Lutas 1–4 no Anel, 5–8 na Serra (`CampaignRun.map_of(i)`). As lutas 4 e 8 são chefes (`BOSSES`), em ordem sorteada. A vida dos rivais varia com a luta (`HEALTH_SCALE`, ADR-65): o primeiro chefe vem com ×0,75 e o segundo com ×1,3.

## Códigos (ADR-47, ADR-64)
`PALAVRA-SEMENTE` (ex.: `CHIFRE-1234`). `parse_code()` devolve `{level, seed}`.

## Coldres (ADR-54)
`weapons` são as armas nos coldres (no máximo `Loadout.MAX_SLOTS`). As lutas 2, 4 e 6 dão uma arma sorteada de `WEAPON_POOL`. `receive()` guarda ou deixa em `pending_weapon`, e `keep_weapon()` resolve: larga uma ou recusa a nova. A tela ARSENAL CHEIO fica no `campaign_overlay.gd`.
