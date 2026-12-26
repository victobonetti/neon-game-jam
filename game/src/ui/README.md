# ui

HUD, menus, telas de resultado, garagem. Construída com nós Control e temas, nunca com `_draw` e coordenadas fixas (ADR-12).

Legado equivalente: `painel.gd`, `cabine.gd`.

- `ride_hud.gd`: HUD provisório do M1 (velocidade, sentido e a engrenagem das configurações).
- `joust_hud.gd`: camada de tela da justa sem texto: chevron do rival, vinheta de dano, clarões, revanche (ADR-19, ADR-27).
- `control_hints.gd`: legenda de comandos no PC e no gamepad, com as teclas escolhidas (`KeyBindings`, ADR-133); some no celular (ADR-32).
- `combat_feedback.gd`: números de dano, palavras dos golpes decisivos, barras sobre os rivais, seta de dano e sangue na tela (ADR-39); o dano que você causa aparece grande acima da mira, com o total da batalha no alto (ADR-41).
- `campaign_overlay.gd`: telas da campanha: abertura da luta, avisos dos chefes, escolha de melhoria, derrota e vitória final (ADR-45).
- `choice_card.gd`, `weapon_showcase.gd`, `upgrade_icon.gd`, `loadout_strip.gd`: a carta, a arma em 3D no palco, o símbolo de cada melhoria e a fileira do que você tem (ADR-101).
- `boost_overlay.gd`: visão do boost: moldura dourada e borrão radial (ADR-49).
- `incoming_fire.gd`: aviso de tiro chegando: mira grande que se fecha sobre você, trava, borda vermelha, losango no atirador e seta na borda quando ele está fora da tela (ADR-53).
- `weapon_bar.gd`: barra de armas no canto de baixo à direita: lança e coldres, arma na mão acesa, munição e tanque (ADR-54).
- `fall_warning.gd`: aviso de queda do mapa ("QUEDA!", dano na moto, barra até a volta, estática e clarão de volta) e o alerta "FENDA!" antes de cair devagar (ADR-62).
- `title_stage.gd`, `title_frame.gd`, `title_logo.gd`, `title_mono.gdshader`: tela de início (ADR-96): o piloto e a moto em 3D, a moldura com a barra do menu, o nome do jogo e as duas tintas.
- `menu_page.gd`: a moldura de todo submenu, com título, conteúdo e VOLTAR no mesmo lugar (ADR-123).
- `credits_page.gd`: os créditos, no painel do menu (ADR-162). **Tela nova segue o design system do menu principal (ADR-163).**
- `title_backdrop.gd`: o fundo da tela de início em outras telas; `pvp_lobby.gd` usa (ADR-123).
