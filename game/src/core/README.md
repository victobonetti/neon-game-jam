# core

Fluxo de jogo, máquina de estados de alto nível, salvamento, configurações e serviços globais (autoloads).
Ver ADR-06 (estrutura) e ADR-12 (arquitetura em componentes e sinais).

Legado equivalente: `arena.gd` (estados HOME/READY/LIVE/...), `records.cfg`.

- `ride_session.tscn/.gd`: sessão de pilotagem livre do M1 (anel, moto, controles, HUD).
- `joust_session.tscn/.gd`: justa no coliseu contra 3 rivais, todos contra todos (M2, ADR-29).
- `campaign_session.tscn/.gd`: uma luta da campanha roguelite: monta rivais, chefes e jogador a partir da corrida (ADR-45).
- `view_mode.gd`: primeira ou terceira pessoa, guardada no aparelho (ADR-95).
