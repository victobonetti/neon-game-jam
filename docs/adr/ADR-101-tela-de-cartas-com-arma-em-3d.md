# ADR-101 — Tela de cartas com a arma em 3D

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-73 (as cartas, só no visual), ADR-77 (a mesma tela no online) |
| **Relacionados** | ADR-96 (preto, vermelho e creme), ADR-97 (desenho das skills), ADR-99 (desempenho) |

## 1. Contexto
A escolha entre lutas era só texto. O responsável pelo projeto pediu uma tela com design e o render 3D da arma para observar.

## 2. Decisão
- **A arma de verdade no palco.** A carta de arma mostra o mesmo modelo que vai na mão, iluminado na cor dela. Balança sozinha e gira ao arrastar; arrastar não escolhe a carta. Melhoria de uma arma mostra essa arma com o símbolo do efeito no canto; melhoria geral mostra só o símbolo, grande.
- **Um símbolo por tipo de efeito.** São 22 desenhos para as 126 melhorias, dentro de um hexágono na cor do nível. PRISMÁTICA tem a borda correndo as cores.
- **Números que se comparam de olho.** Dano, ritmo e alcance viram barras em escala logarítmica. Um risco creme marca a arma que sairia. Nas melhorias, "antes ▸ depois" em verde ou vermelho.
- **O que você tem fica na mesa.** Uma fileira mostra os três coldres com miniatura, a skill e um losango por melhoria de cada um. Apontar uma arma acende o coldre que ela troca. Embaixo, as melhorias da corrida.
- **A mesma tela no online**, com o relógio, a desistência e a linha dos rivais.

## 3. Desempenho
A tela é cheia e opaca, então o 3D da pista desliga enquanto ela está aberta. Cada palco é um mundo próprio e pequeno, com duas luzes. As miniaturas desenham um quadro e param. Ao trocar uma carta, só a nova entra deslizando.

## 4. Consequências
- Arma nova precisa de uma linha em `WeaponShowcase.MODELS`; melhoria nova, de um símbolo em `UpgradeIcon.GLYPHS`. Os testes cobram os dois.
