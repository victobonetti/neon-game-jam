# campaign

Modo roguelike (ADR-64, substitui a campanha fixa do ADR-45).

- `campaign_run.gd`: `CampaignRun`, o estado da corrida (luta atual, vida, melhorias, dano total, semente), o gerador das 12 lutas (`generate(seed)`), os perfis de rival, o orçamento de ameaça (`POOL`, `BUDGET`) e as melhorias. `start_at()` começa direto numa luta.

A cena da luta fica em `src/core/campaign_session.gd` e as telas em `src/ui/campaign_overlay.gd`.

## Mapas e chefes
Lutas 1–4 no Anel, 5–8 na Serra, 9–12 no Brejo (`CampaignRun.map_of(i)`, ADR-66). As lutas 4, 8 e 12 são chefes (`BOSSES`): cada um tem `from_act`, e `pick_bosses` sorteia um por ato. O Blindado (ADR-67) só sai no 3º ato. A vida dos rivais varia com a luta (`HEALTH_SCALE`, ADR-65 e ADR-66).

## Códigos (ADR-47, ADR-64)
`PALAVRA-SEMENTE` (ex.: `CHIFRE-1234`). `parse_code()` devolve `{level, seed}`.

## Coldres (ADR-54)
`weapons` são as armas nos coldres (no máximo `Loadout.MAX_SLOTS`). As lutas 2, 4 e 6 dão uma arma sorteada de `WEAPON_POOL`. `receive()` guarda ou deixa em `pending_weapon`, e `keep_weapon()` resolve: larga uma ou recusa a nova. A tela ARSENAL CHEIO fica no `campaign_overlay.gd`.
