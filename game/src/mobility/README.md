# mobility

NOVA MOBILIDADE TEST (ADR-179): campo de provas da moto, aberto pelo menu. **Separado do jogo**: não usa a sessão nem as cartas, e a moto das lutas não usa esta pasta (há teste para isso). O PvP usa o mesmo servidor do online, com mensagens próprias (`lab_*`).

- `mobility_tune.gd`: os números, os perfis (PLANADOR, ATUAL, PESADA, VÉSPERA) e o código de compartilhar.
- `mobility_sim.gd`: a conta da moto, sem tela. Nariz e trajetória são separados.
- `mobility_trials.gd`: os testes do guia, rodados na conta.
- `mobility_field.gd`, `mobility_test.gd`: o cenário e a cena (câmera, comandos, som, desenho).
- `mobility_bike.gd`, `hover_model.gd`: a moto desenhada, com rodas ou sem (ADR-181).
- `mobility_room.gd` (no servidor), `mobility_net.gd` (no jogador), `mobility_lobby.gd`: o PvP (ADR-181).
- `mobility_hud.gd`, `mobility_panel.gd`, `mobility_touch.gd`: a tela, os ajustes e o celular.
