# ADR-79: Servidor fixo e entrada em um toque

**Status:** Aceito

## Contexto

O lobby tinha um campo SERVIDOR e o endereço podia vir de quatro lugares. Quem joga não precisa saber
que existe um servidor, e um endereço antigo guardado no navegador impedia de jogar.

## Decisão

- O endereço mora só em `game/project.godot` (`neon/pvp/server_url`). O campo do lobby, o endereço
  guardado no navegador e a variável `PVP_SERVER_URL` do repositório saíram.
- `?servidor=` no link continua, só para testes.
- O lobby pede nome e modo, lembra os dois, e tem dois botões: JOGAR AGORA e SALA COM AMIGOS. Rounds
  se escolhem já dentro da sala, pelo dono.
