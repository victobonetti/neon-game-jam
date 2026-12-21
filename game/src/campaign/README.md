# campaign

Campanha roguelite (ADR-45).

- `campaign_run.gd`: `CampaignRun`, o estado da corrida (luta atual, vida, melhorias, dano total), as 8 lutas (com o código de cada uma, ADR-47), os perfis de rival e as melhorias. `start_at()` começa direto numa luta.

A cena da luta fica em `src/core/campaign_session.gd` e as telas em `src/ui/campaign_overlay.gd`.

## Mapas (ADR-50)
Cada luta pode ter `"map"`. Sem ele, a luta é no anel. As lutas 5 a 7 são na Serra e a final volta ao anel. Use `CampaignRun.map_of(i)` para saber o mapa.

## Rastro de fogo (ADR-51)
A luta 5 (PÓLVORA) dá a arma `rastro`. O perfil `incendiario` (luta 6) usa fogo.
