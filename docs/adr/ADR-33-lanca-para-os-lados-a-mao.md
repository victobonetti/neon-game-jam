# ADR-33 — Lança para os lados à mão (Q/E e analógico direito)

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-31 (para os lados, a lança só seguia a moto e o ímã) |
| **Relacionados** | ADR-27, ADR-32 |

## 1. Contexto
Jogando no PC, o responsável pelo projeto perguntou como mover a lança: W só acelerava e baixava a lança, e para os lados ela seguia a direção da moto. Ele escolheu ter teclas próprias, **Q/E**, para mover a lança para os lados.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Mover a ponta para a esquerda e a direita sem virar a moto | Must |
| R-02 | Funcional | Continuar valendo junto com o ímã do ADR-31 | Must |
| R-03 | Restrição | Celular sem botão novo (ADR-28) | Must |

## 3. Opções consideradas
- **Q/E substituem o ímã lateral:** mais controle, mas acertar volta a ficar difícil. Rejeitada.
- **Q/E somam ao ímã (escolhida):** o ímã encaixa no rival e Q/E empurram a ponta por cima, por exemplo para escolher braço ou peito ou corrigir um rival desviado.

## 4. Decisão
- **Teclado:** Q = ponta para a esquerda, E = para a direita. **Gamepad:** analógico direito na horizontal (na vertical ele já escolhe a altura, ADR-31).
- Até **8°** para cada lado (`aim_side_range`), cerca de 60 cm na ponta, somados à correção do ímã. Só age com a lança baixada.
- **Celular:** sem mudança. O lado continua pela direção da moto e pelo ímã.
- A legenda do ADR-32 ganha a linha "lança: esquerda / direita".

## 5. Consequências
- **Positivas:** o jogador de PC controla a lança de verdade.
- **Negativas:** duas teclas a mais.

## 6. Como verificar
`tests/joust/test_lance_aim.gd::test_q_and_e_push_the_tip_sideways`; `tests/test_project_config.gd` (ações `aim_left` e `aim_right`).

## 7. Quando revisitar
Se o playtest pedir o mesmo no celular (por exemplo, inclinar o aparelho só para a lança).

## 8. Revisões
- **2026-12-20 (ADR-34):** no modo mouse Q/E não agem; a lança segue o olhar.
