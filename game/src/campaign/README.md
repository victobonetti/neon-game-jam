# campaign

Campanha roguelite (ADR-45).

- `campaign_run.gd`: `CampaignRun`, o estado da corrida (luta atual, vida, melhorias, dano total), as 8 lutas (com o código de cada uma, ADR-47), os perfis de rival e as melhorias. `start_at()` começa direto numa luta.

A cena da luta fica em `src/core/campaign_session.gd` e as telas em `src/ui/campaign_overlay.gd`.
