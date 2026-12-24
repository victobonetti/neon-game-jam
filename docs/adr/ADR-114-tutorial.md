# ADR-114: tutorial na tela inicial

Status: aceito (lições do capacete e da estocada saíram em 2026-12-24, ver Revisões).

## Contexto

O jogo tem muita mecânica (cavalo de pau, estocada, aparada, couraça, munição pesada, skill, boost) e só a legenda das teclas
para ensiná-la.

## Decisão

- **TUTORIAL** é o primeiro item do menu. Enquanto não for feito, vem apontado e diz COMECE AQUI (ou CONTINUE: a lição em que
  se parou fica guardada no aparelho).
- **Um mundo simples**: pista em grade, muretas acesas, blocos ao longe. Quatro desenhos.
- **16 lições**, uma mecânica cada. Passa quem FAZ, contado pelo árbitro e pela simulação: 4 portões, 2 meias-voltas
  derrapando, 2 aparadas. O rival surge à frente quando a lição pede, e o piloto não se machuca.
- **Prova**, 6 perguntas sem mostrar a tecla e com tempo. Quem não consegue vê a resposta, faz, e a pergunta volta no fim.
- **Duelo final**, de verdade e sem dica. Quem perderia recomeça com a vida cheia.
- O texto fala a língua do aparelho: teclado e mouse, controle ou toque. Travou 25 s, aparece uma dica. N (SELECT, botão no
  celular) pula e B volta.

`TutorialCourse` guarda as lições e as regras, sem cena; `tutorial_session.gd` observa o jogo e avisa; `TutorialPanel` desenha.

## Consequências

- Lição nova = uma entrada em `LESSONS` e o `report` correspondente na sessão (um teste cobra os dois).
- Bastão, machado, escopeta, metralhadora e nuke usam os mesmos gestos e ficam para o sandbox, citado no fim. O que é de um
  mapa só (salto da Serra, poças, gravidade) segue com o aviso de cada mapa.

## Revisões

- **2026-12-24:** golpe no capacete e estocada deixam de ser lições obrigatórias. O responsável achou os dois muito difíceis
  sem parar o tempo, e a skill só aparece mais adiante. A lição da lança agora só os menciona.
