# ADR-28 — Controles na tela no celular; inclinação vira opção

| Campo | Valor |
|---|---|
| **Status** | Aceito (revisado pelo ADR-56: a moto acelera sozinha; o polegar direito luta por gestos; e pelo ADR-121: a inclinação saiu do jogo) |
| **Data** | 2026-12-19 |
| **Revisa** | ADR-18 (direção pela rotação do aparelho como padrão) |
| **Relacionados** | ADR-17, ADR-19, ADR-27 |

## 1. Contexto
No playtest em celular a direção pela inclinação falhou: mesmo com curva, filtro, inversão no iOS e trava de paisagem (ADR-18 §8), a movimentação não funcionou bem. O responsável pelo projeto pediu: **controles na tela**.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Restrição | Continuar com 3 comandos: acelerar, frear e direção (ADR-18) | Must |
| R-02 | Funcional | Jogar com os dois polegares, sem soltar nenhum para trocar de comando | Must |
| R-03 | Funcional | Direção com intensidade (não só esquerda/direita), para segurar a linha da justa (ADR-27) | Must |
| R-04 | Não funcional | Sem texto nos controles (ADR-27); legíveis em 6" e longe do entalhe do iPhone | Must |
| R-05 | Funcional | A inclinação continua disponível para quem quiser | Should |

## 3. Opções consideradas
- **Botões de esquerda/direita:** simples, mas só liga/desliga; segurar a linha ideal fica impossível (fere R-03).
- **Joystick fixo:** analógico, mas o polegar precisa achar o centro sem olhar.
- **"Volante" flutuante por arrasto horizontal:** nasce onde o polegar toca; a distância lateral do dedo é a direção.

## 4. Decisão
**Volante flutuante à esquerda, pedais à direita:**
- **Polegar esquerdo (metade esquerda da tela):** tocar cria o centro do volante; arrastar para os lados vira, de forma proporcional (56 px = direção toda, zona morta de 5 px, curva com expoente 1,4: fina perto do centro). Soltar endireita. Passando do fim do curso, o centro acompanha o dedo, para voltar a virar sem atraso. Parado, um anel com setas no canto mostra onde pôr o polegar.
- **Polegar direito:** dois círculos. **Acelerar** é o maior, junto à borda, vermelho com ▲ (também baixa a lança, ADR-27). **Frear** é o menor, ao lado, ciano com um anel (também acende a aura). O dedo pode deslizar de um para o outro sem levantar.
- O terço de cima da tela fica para os botões da interface. As bordas têm 24 px de margem (entalhe).
- **Inclinação vira opção**, desligada por padrão, no botão **DIREÇÃO: TOQUE / INCLINAR** (salvo no aparelho). CALIBRAR e INVERTER só aparecem com ela ligada. No iOS, a permissão do sensor só é pedida depois de ligar.
- Teclado e gamepad continuam valendo por cima de tudo.

## 5. Consequências
- **Positivas:** funciona em qualquer navegador de celular, sem sensor e sem permissão; direção proporcional para a linha da justa.
- **Negativas:** os polegares cobrem parte da tela embaixo; perde-se a sensação de "inclinar a moto com o corpo".
- **Riscos:** volante sensível ou lento demais. **Mitigação:** números em `touch_controls.gd`, calibrar no próximo playtest.

## 6. Como verificar
Testes em `tests/controls/test_touch_controls.gd` (curva do arrasto, posição dos pedais, toques simulados de dois dedos, terço de cima ignorado). No navegador, emulando um Pixel 7 com toques de dois dedos: virar, acelerar e deslizar para o freio. Playtest: completar uma justa no celular só com os polegares.

## 7. Quando revisitar
Depois do próximo playtest em celular.

## 8. Revisões
- **2026-12-20 (ADR-31):** o arrasto vertical do polegar esquerdo escolhe a altura da lança (cima = capacete, baixo = moto).
