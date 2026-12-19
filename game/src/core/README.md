# core

Fluxo de jogo, máquina de estados de alto nível, salvamento, configurações e serviços globais (autoloads).
Ver ADR-06 (estrutura) e ADR-12 (arquitetura em componentes e sinais).

Legado equivalente: `arena.gd` (estados HOME/READY/LIVE/...), `records.cfg`.

- `ride_session.tscn/.gd`: sessão de pilotagem livre do M1 (anel, moto, controles, HUD).
- `joust_session.tscn/.gd`: justa 1v1 contra a Aoi (M2).
