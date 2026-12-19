# ui

HUD, menus, telas de resultado, garagem. Construída com nós Control e temas, nunca com `_draw` e coordenadas fixas (ADR-12).

Legado equivalente: `painel.gd`, `cabine.gd`.

- `ride_hud.gd`: HUD provisório do M1 (velocidade, sentido, fonte da inclinação, calibrar/inverter/menu).
- `joust_hud.gd`: camada de tela da justa sem texto: chevron do rival, vinheta de dano, clarões, revanche (ADR-19, ADR-27).
