# ADR-77: Regras do duelo online

**Status:** Aceito (a morte súbita virou zona no ADR-124)

## Decisão

- **Melhor de 3, 5 ou 7**, à escolha de quem cria a sala. Partida rápida é melhor de 5. Entra-se
  por partida rápida, por código de 4 letras ou por link (`?sala=ABCD`).
- **Cartas como no roguelike** (ADR-73): duas melhorias e uma arma. Antes do 1º round, duas
  escolhas; depois de cada round, uma, para os dois. O que se pega vale até o fim da partida.
- **Sorteio justo:** a raridade é a mesma para os dois e sobe com os rounds; no ponto da partida só
  sai OURO ou PRISMÁTICA. Quem perdeu o round troca cada carta duas vezes em vez de uma.
- **O arsenal do rival aparece** na tela de cartas, para dar o que responder.
- **150 de vida** (era 100) e 40% mais difícil ser arrancado da moto: com 100, um golpe no capacete
  quase encerrava o round. Todo round começa com vida cheia, num mapa diferente.
- **Morte súbita** aos 100 s: a arena machuca os dois, cada vez mais. Caíram juntos, ninguém
  pontua. Três rounds além do limite e quem está na frente leva.
- **Esfera de boost e caixas** são uma só para os dois; leva quem chegar primeiro.
- **Queda de conexão:** perde o round e tem 30 s para voltar, mesmo recarregando a página. Sair de
  propósito entrega a partida.
- **Tempo:** 60 s para o arsenal inicial, 35 s por carta. Acabou, o servidor escolhe.
- **Câmera lenta:** ficou de fora no começo; o ADR-81 a trouxe para todos os modos online, com as melhorias dela.
- **Fora do duelo:** cura entre lutas, caça-chefes e as que
  precisam de mais de um rival (11 no total, em `PvpRun.BANNED`).
- **Celular:** só a mira ajuda. Dano, vida e aparada são iguais para os dois lados.

Arena e caçada, para mais gente, estão no ADR-78.

## A observar

Os números saíram do roguelike e de lutas entre robôs. Falta jogo entre pessoas para dizer se os
rounds duram o que deveriam e se alguma carta manda demais.
