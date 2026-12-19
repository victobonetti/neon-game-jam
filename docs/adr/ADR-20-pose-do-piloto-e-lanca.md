# ADR-20 — Pose do piloto: uma mão no guidão, a outra na lança

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-15, ADR-17, ADR-19 |

## 1. Contexto
No legado não fica claro **como o piloto segura a lança**. A lança é um objeto solto, preso à moto em `(-0,51; 1,24; -0,82)`, girando em dois eixos pela mira livre, e o corpo do piloto não se relaciona com ela. O jogador não entende de onde sai o golpe nem para onde a lança aponta.

Definição do responsável pelo projeto: **o piloto fica sempre com uma mão no guidão e a outra na lança.**

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Uma mão sempre no guidão e a outra sempre na lança, em qualquer estado (pilotando, atacando, guardando, caindo) | Must |
| R-02 | Não funcional | A lança é lida como **extensão do braço do piloto**: é óbvio quem a segura e para onde aponta | Must |
| R-03 | Funcional | Estados da lança distinguíveis pela silhueta, inclusive em 640×360 (ADR-15) | Must |
| R-04 | Não funcional | Coerência física mínima com uma moto: a mão do acelerador fica no guidão | Should |
| R-05 | Funcional | A câmera de terceira pessoa mostra sempre a mão, a lança e a ponta | Must |

## 3. Opções consideradas
- **Lança na mão esquerda, mão direita no guidão:** a manopla de acelerador das motos fica à direita, então o piloto acelera com a mão que nunca solta o guidão. A lança fica à esquerda, como no legado, e os rivais se cruzam **esquerda com esquerda**.
- **Lança na mão direita:** tradição da justa a cavalo, mas tira a mão do acelerador.
- **Lança presa na moto (legado):** viola R-01 e R-02.

## 4. Decisão
- **Mão direita no guidão** (acelerador), **mão esquerda na lança**. Os cruzamentos acontecem **pelo lado esquerdo** de cada piloto. *Esse lado é a proposta coerente com o legado e com a manopla; pode ser invertido se o responsável preferir, sem impacto no resto do ADR.*
- A lança fica **apoiada sob o braço** (como na justa medieval) e é **sempre visível**, nunca guardada nem solta.
- **Três posturas** lidas pela silhueta (detalhe no ADR-17 e no catálogo de feedback):
  - **neutra:** lança inclinada para cima, em descanso;
  - **ataque:** lança baixada à frente, apontada para o rival, com o piloto inclinado para a frente;
  - **guarda:** a lança volta para a postura neutra e o escudo é a **aura de energia** (ADR-17); a defesa não depende da lança.
- **Mira automática na horizontal:** o braço da lança acompanha o rival que vem de frente (ADR-17). O jogador decide **quando** atacar, não **para onde**.
- Animações e rig dos personagens (ADR-11) partem dessa pose.

## 5. Consequências
- **Positivas:** leitura imediata de quem ataca; o desenho dos personagens nos esboços (armadura no ombro e no braço) ganha função.
- **Negativas:** o lado fixo da lança obriga a arena e a IA a favorecer cruzamentos pelo lado esquerdo; um cruzamento pelo lado "errado" é um encontro sem golpe.
- **Risco:** confusão quando o rival vem pelo lado sem lança. **Mitigação:** feedback "LADO ERRADO" e marcador de lado no catálogo (B4).

## 6. Como verificar
Revisão do protótipo: em qualquer captura de tela, dá para dizer em que postura cada piloto está.

## 7. Quando revisitar
Se o responsável preferir a lança na mão direita, ou se o playtest mostrar que o lado fixo atrapalha.

## 8. Revisões
- **2026-12-19 — view model detalhado.** Pedido do responsável pelo projeto: formas que remetam a corpo e moto reais, apesar do lo-fi, como na arte conceitual. Implementado com malhas procedurais facetadas (`src/fx/low_poly.gd`) na paleta da Ren: frente da moto (`bike_cockpit_model.gd`: tanque com faixas, carenagem, para-brisa roxo, painel, guidão com manetes, retrovisores), braços (`rider_arms_model.gd`: manga vermelha com faixas e luva preta no guidão direito; braço de armadura com cotoveleira, braçal em lâminas, luz âmbar e manopla articulada) e lança (`lance_model.gd`: vamplate, faixas vermelhas e brancas, ponta de aço). A lança fica **na mão esquerda, ao lado da moto**, num pivô que balança com inércia (curva, aceleração e tremor de velocidade), presa à moto e não à câmera. O punho esquerdo do guidão fica livre.
