# ADR-34 — Modo mouse no PC: câmera gira, lança aponta para o olhar, estocada

| Campo | Valor |
|---|---|
| **Status** | Aceito (experimental) |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-18 (celular como alvo principal: o celular fica de lado por enquanto), ADR-24 (câmera presa à moto), ADR-31 e ADR-33 (no mouse não há ímã nem Q/E) |
| **Relacionados** | ADR-17, ADR-27, ADR-29, ADR-32 |

## 1. Contexto
O responsável pelo projeto pediu um novo teste: **abandonar por enquanto a estética de celular** e usar o **mouse no PC**, dando golpes livres com a lança como num FPS, presa à moto, mantendo a pilotagem. Respostas dele à proposta:
1. A câmera **deve girar** com o mouse.
2. Clique esquerdo: segurar baixa a lança, toque rápido estoca.
3. Clique direito acende a aura.
4. O ímã pode sair: a câmera lenta dá a precisão.
5. A física da lança continua a mesma.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | O mouse gira a câmera em primeira pessoa sobre a moto | Must |
| R-02 | Funcional | A lança aponta para onde o piloto olha | Must |
| R-03 | Funcional | Golpe sustentado (segurar) e estocada (toque) no clique esquerdo | Must |
| R-04 | Funcional | Aura no clique direito, sem frear | Must |
| R-05 | Restrição | Pilotagem (WASD), câmera lenta e física do golpe iguais | Must |
| R-06 | Funcional | Sem ímã no mouse | Must |
| R-07 | Restrição | Teclado sem mouse e celular continuam funcionando como antes | Should |

## 3. Opções consideradas
- **Mouse só mira, câmera fixa:** evita briga entre olhar e direção, mas foi recusado: a câmera deve girar.
- **Câmera gira e a lança segue o olhar (escolhida):** como um FPS; o braço tem peso e limite.
- **Golpes de varredura com o arrasto do mouse:** ficam possíveis de graça, porque o juiz já varre a lança entre ticks (ADR-27): girar a lança rápido sobre um rival conta como contato.

## 4. Decisão
**Entrar e sair**
- Clicar no jogo (fora dos botões) prende o cursor e liga o modo mouse. **Esc** solta; um segundo Esc volta ao menu. Ao fim da batalha o cursor é solto para a revanche.
- Toques emulados como mouse não ligam o modo.
- O navegador manda um salto falso de movimento ao prender o cursor: os primeiros 0,15 s e saltos acima de 250 px são descartados.

**Câmera**
- Sensibilidade 0,0024 rad/px. Gira até **120°** para cada lado, **50°** para cima, **55°** para baixo, sempre sobre a moto (a inclinação da moto continua rolando a câmera).
- Sem o mouse preso, o olhar volta suavemente para a frente.
- WASD continua relativo à moto, não ao olhar.

**Lança**
- A ponta vai para o ponto do olhar a um comprimento de lança da mão: a ponta fica sobre a mira.
- Limites do braço esquerdo: 110° para a esquerda, 30° para a direita (cruzando o corpo), 35° para cima, 12° para baixo (mais que isso a ponta raspa no chão). Fora disso a lança para no limite.
- O braço tem peso: a lança segue o olhar com atraso (taxa 14/s). Na câmera lenta esse atraso fica menor em tempo real, o que dá a precisão.
- **Segurar o clique esquerdo** baixa a lança em 0,2 s. Soltado, ela sobe na postura de sempre, apontada para o alto.
- **Toque rápido** (< 0,22 s): estocada. A lança baixa na hora, avança **0,7 m** em 0,08 s, segura 0,12 s e volta em 0,25 s. Custa 0,6 s de fadiga.
- **Clique direito:** aura, sem frear. S continua freando e acendendo a aura.
- **Sem ímã e sem Q/E.** O losango no rival (ADR-31) continua mostrando onde a ponta vai bater.

**Tela**
- Ponto branco no centro (o olhar) e um anel onde está a ponta da lança: branco erguida, vermelho baixada. O anel atrasa e para nos limites do braço.
- A legenda (ADR-32) troca para os comandos do mouse. Sem o cursor preso, mostra "CLIQUE mirar com o mouse".

**Celular:** fica como está, sem trabalho novo por enquanto.

## 5. Consequências
- **Positivas:** controle direto da lança, golpes de varredura possíveis, câmera livre para ver rivais dos lados.
- **Negativas:** olhar para o lado enquanto pilota exige coordenação; o modelo do braço não acompanha a lança em ângulos grandes.
- **Riscos:** acertar fácil demais, ou difícil demais sem ímã. **Mitigação:** limites e tempos no grupo "Mira livre com o mouse (ADR-34)" de `joust_rules.gd` e sensibilidade em `player_input.gd`.

## 6. Como verificar
- `tests/joust/test_free_aim.gd`: a ponta fica na linha do olhar a um comprimento da mão; limites do braço; erguida ignora o olhar; sem ímã; estocada alcança mais e volta; estocada a partir da lança erguida baixa na hora.
- `tests/ui/test_control_hints.gd`: linhas do mouse.
- No navegador (Chromium sem tela): clicar prende o cursor e a legenda troca. O Chromium automatizado não gera movimento relativo com o cursor preso, então a câmera girada foi conferida com um olhar fixo temporário (rival passando à esquerda, lança na mira).

## 7. Quando revisitar
No próximo playtest no PC: sensibilidade, limites do braço, alcance da estocada e se falta um bônus de dano pela velocidade do golpe de varredura.

## 8. Revisões
- **2026-12-20 (ADR-35):** sem o mouse preso a lança não baixa mais pelo acelerador; RB no gamepad faz o papel do clique.
- **2026-12-20 (ADR-37):** golpe bem mais rápido (baixa em 0,06 s, estocada em 0,235 s) e, na câmera lenta, o braço anda em tempo real.
