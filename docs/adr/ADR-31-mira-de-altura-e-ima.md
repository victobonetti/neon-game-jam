# ADR-31 — Mira de altura da lança, ímã na reta final e losango de alvo

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-27 (correção leve do braço, ±4°), ADR-28 (polegar esquerdo só vira), ADR-18 R-01 (comandos) |
| **Relacionados** | ADR-17, ADR-19, ADR-20, ADR-29 |

## 1. Contexto
O responsável pelo projeto pediu uma forma de ficar **mais fácil acertar a lança**, com uma mecânica para **movimentá-la**.

Até aqui a ponta só seguia a moto: a altura era fixa no peito e a correção do braço movia no máximo ±4° para os lados (ADR-27). Errar por meio metro era comum, e escolher onde bater (capacete, peito, moto) dependia de sorte.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | O jogador escolhe a altura do golpe: capacete, peito ou moto | Must |
| R-02 | Funcional | Acertar fica mais fácil sem virar mira automática | Must |
| R-03 | Não funcional | Ver onde a ponta vai bater sem texto na tela (ADR-27, ADR-19) | Must |
| R-04 | Restrição | Celular com dois polegares; o direito já tem acelerar, frear e câmera lenta (ADR-28, ADR-29) | Must |
| R-05 | Funcional | A câmera lenta ganha uso claro na mira | Should |
| R-06 | Restrição | Os bots não ficam mais fortes | Must |

## 3. Opções consideradas
- **Mira automática completa:** fácil, mas tira a decisão do jogador. Rejeitada.
- **Arrastar a lança com o polegar direito:** o direito já segura o acelerador. Rejeitada.
- **Altura no arrasto vertical do polegar esquerdo, com ímã curto (escolhida):** o polegar esquerdo já está apoiado no volante; subir e descer não briga com virar.

## 4. Decisão
**Altura (três degraus)**
- Arrasto vertical do polegar esquerdo, a partir do ponto onde o dedo pousou: **cima = capacete**, **meio = peito** (padrão), **baixo = moto**. Zona morta de 10 px e alcance de 40 px; o centro acompanha o dedo além do alcance.
- **Teclado:** ↑/↓. **Gamepad:** analógico direito, vertical.
- O volante mostra um losango dourado acima (capacete) e um traço abaixo (moto), e a bolinha sobe e desce junto.

**Ímã na reta final**
- Na janela de aviso a ponta é puxada para a zona escolhida com força 0,5; na janela de decisão (~0,4 s), com força 1,0.
- A correção lateral do jogador sobe de ±4° para **±10°** (escala com a força). Os bots continuam com ±4° (`ai_lance_assist`) e mirando o peito.
- O ímã segura parte da queda do braço cansado (70%) e corta parte do tremor (60%).
- A mira compensa a inclinação das duas motos: a do atacante (que leva a lança junto) e a do rival (que desloca o peito para o lado).
- A ponta mira 14 cm além do centro do corpo (`aim_depth`): a lança chega na diagonal e, mirando o centro, a haste batia antes no braço do rival, que fica à frente do peito.

**Câmera lenta = mira de precisão**
- Com a câmera lenta ligada (ADR-29), o ímã vai a força 1,5.

**Losango de alvo (sem texto)**
- Na aproximação do rival de frente, um losango aparece nele onde a ponta vai bater: **dourado = capacete**, **vermelho = peito ou braço**, **branco = moto ou roda**.
- Quando a lança, como está, não acerta nada, o losango fica **vazado e tremendo** na altura escolhida.

## 5. Consequências
- **Positivas:** acertar fica mais fácil e a escolha de zona vira decisão (crítico no capacete × golpe seguro no peito × derrubar a moto). A câmera lenta ganha um uso evidente.
- **Negativas:** um eixo a mais no polegar esquerdo; o losango é um elemento novo no HUD.
- **Riscos:** fácil demais. **Mitigação:** os números ficam no grupo "Mira e ímã (ADR-31)" de `joust_rules.gd`; o ímã só age nas janelas finais e tem limite de ângulo.

## 6. Como verificar
- `tests/joust/test_lance_aim.gd`: três degraus de altura; a ponta chega a capacete, peito e moto; limite lateral do ímã e rival fora da linha; rival inclinado; braço cansado; previsão HELMET × CHEST.
- `tests/controls/test_touch_controls.gd`: arrasto vertical mira.
- Smoke sem tela (jogador acelerando reto contra 3 rivais): no primeiro encontro, sem mira = **peito**, ↑ = **crítico no capacete**, ↓ = **moto**. Antes da correção de inclinação e profundidade, o "peito" caía no braço.

## 7. Quando revisitar
No próximo playtest no celular: alcance do arrasto vertical, força do ímã e se ±10° deixa fácil demais.

## 8. Revisões
- **2026-12-20 (ADR-33):** no PC e no gamepad, Q/E e o analógico direito (horizontal) movem a ponta até 8° para os lados, somados ao ímã.
