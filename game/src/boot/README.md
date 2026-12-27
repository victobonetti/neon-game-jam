# boot

Entrada e inicialização. `studio_intro.tscn` é a cena inicial: mostra a logo do estúdio e abre o menu (ADR-162).

`boot.tscn` é a tela de início (ADR-96), com quatro modos: online, roguelike, tutorial e sandbox (ADR-123), e o campo de provas NOVA MOBILIDADE TEST (ADR-179, em `src/mobility`).
- O código de luta, que pula direto para uma luta da corrida (ADR-47), fica na escolha da skill do roguelike.
