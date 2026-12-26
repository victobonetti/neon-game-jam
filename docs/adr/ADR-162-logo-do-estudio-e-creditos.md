# ADR-162 — Logo do estúdio na abertura e tela de créditos

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-26 |

## 1. Contexto
O responsável pediu a logo do estúdio (Corno Games) antes do menu inicial e uma tela de créditos, mais escondida no menu. Enquanto o jogo carregava, aparecia a logo do motor.

## 2. Decisão
- A cena inicial passa a ser `studio_intro.tscn`: logo sobre branco por cerca de 1,8 s e fusão para o menu. Tecla, clique, toque ou botão do controle pula.
- O menu carrega com a logo na tela, dentro desse tempo.
- A mesma imagem é a tela de carregamento do motor (`boot_splash`), no navegador e no executável.
- Voltar de uma partida vai direto ao menu, sem a logo.
- CRÉDITOS é um texto pequeno no rodapé, ao lado da versão, fora da lista de modos. Os nomes, nesta ordem: MARCO AD, M CORALLI, V BONETTI.
- Os créditos abrem no painel do próprio menu, com o piloto ao lado, e os nomes usam as letras do nome do jogo (ADR-163).

## 3. Consequências
- Abrir o jogo leva até uns 2 s a mais, a menos que se pule.
- Uma atualização baixada (ADR-126) entra antes da logo, para ela não passar duas vezes.
