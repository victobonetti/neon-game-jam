# ADR-49 — Corpo do protagonista refeito, armas presas à mão, mira alinhada e boost berserk

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-20, ADR-24 (braços), ADR-48 (braços com IK, mira, boost) |
| **Relacionados** | ADR-17, ADR-43, ADR-46 |

## 1. Contexto
Pedidos do responsável pelo projeto:
1. Refazer por completo o visual do protagonista, com análise aprofundada e movimentos mais realistas, sem o aspecto de "bonecão de plástico". Movimentos amplos, principalmente nas articulações, no modo normal e em todas as interações. A lança e os outros itens nunca devem se mover sozinhos.
2. No boost: esconder as armas, moldura na cor do boost e "zoom 0,5", como visão turva, num modo meio berserk.
3. Mira centralizada com a pistola, projétil ainda mais rápido, mais detalhe na arma e em tudo que envolve o protagonista.
4. Boost mais raro, e os rivais também podem pegar a esfera.

## 2. Análise do modelo anterior
- **Braços:** eram tubos fixos com mãos de dedos colados, sem articulação. O IK do ADR-48 só deslocava o braço inteiro.
- **Armas:** a lança e a pistola eram nós da moto. A lança girava, estocava (`_lance.position`) e aparava sozinha; a mão só acompanhava 60% do giro. A pistola recuava sozinha.
- **Corpo:** não havia tronco nem pernas. Olhando para baixo, não aparecia corpo nenhum.
- **Enquadramento:** as mãos ficavam 39° abaixo do olho, fora do campo de visão vertical (±36°).

## 3. Decisão

### 3.1 Corpo
O corpo segue a arte da Ren e está em `rider_arms_model.gd`.
- **Tronco:** camisa preta, peitoral em quatro placas sobrepostas com rebites e luz âmbar, cinto com fivela, casaco vermelho aberto com faixas brancas, abas do casaco que tremulam com o vento.
- **Pernas:** calça escura larga e botas de cano alto com fivelas. Vão da bacia às pedaleiras por IK, e o joelho de dentro abre nas curvas.
- **Braço direito:** manga vermelha com faixas e luva preta.
- **Braço esquerdo:** ombreira vermelha em lâminas com o leão dourado, armadura em placas, cotoveleira com asa, braçal com luz âmbar e manopla.

### 3.2 Articulações
- **Tronco:** gira na bacia (arfagem, giro, inclinação) numa mola rígida e amortecida, então tem atraso e repique. Quem move:
  - a curva (atrasa e inclina para dentro);
  - aceleração e freio;
  - golpe recebido (joga para trás e torce para o lado do golpe);
  - estocada (avanço com o ombro esquerdo à frente);
  - lança baixada (encaixe);
  - aparada (torce e ergue);
  - o olhar (acompanha o giro da cabeça);
  - o coice da pistola.
- **Braços:** IK de dois ossos (ombro → cotovelo → punho), com o cotovelo apontado em relação ao tronco. Quando a mão precisa ir além do alcance, o **tronco se joga** atrás dela (até 30 cm).
- **Mãos:** palma, quatro dedos de três falanges e polegar de duas. Os dedos fecham com um pequeno atraso.
  - **Mão direita:** solta um pouco no guidão e gira o acelerador. No freio, indicador e médio vão à alavanca.
  - **Mão da lança:** aperta forte.
  - **Mão da pistola:** deixa o indicador no gatilho, e ele aperta no tiro.

### 3.3 As armas nunca se movem sozinhas
- A moto pede onde quer a arma:
  - **lança:** na mão da física, girada pela postura e pela aparada, com o balanço. Na estocada, a **mão** avança;
  - **pistola:** no quadril ou na mira, com coice e recarga.
- O corpo leva a mão até lá e devolve onde a arma ficou, presa à mão (`lance_xf`, `gun_xf`). Fora do alcance, a arma fica onde a mão chegou: nunca teleporta.
- O ferrolho da pistola corre no tiro. É mecanismo da arma, não a arma se mexendo.

### 3.4 Enquadramento
- O olho desce de 1,42 para 1,38 m e o olhar inclina 5,7° para baixo, como o de quem pilota. As mãos no guidão e na lança entram embaixo da tela.

### 3.5 Pistola
- **Modelo novo:**
  - armação de polímero;
  - cabo inclinado com painéis de borracha;
  - ferrolho com serrilhas e janela de ejeção;
  - alça com dois pontos e massa com um ponto neon;
  - cano com bucha;
  - trilho com módulo de laser;
  - guarda-mato, gatilho, cão e trava;
  - pente com base neon.
- **Mirando:** a pistola fica alinhada com a câmera, a 56 cm do olho e abaixo da linha de mira na medida exata. **Alça e massa ficam no centro da tela**, e a cruz da tela some.
- **Bala:** 600 m/s (era 320), alcance de 200 m.

### 3.6 Boost berserk
- As armas somem e as **duas mãos vão ao guidão**.
- Visão turva: borrão radial que puxa as bordas para o centro com força 0,5 (`zoom`), tinta dourada leve e **moldura dourada pulsando** nas bordas. Fica por baixo da HUD (`boost_overlay.gd`).
- **Mais raro:** primeira esfera aos 22 s (era 7) e as seguintes 38 s depois de pegar (era 14).
- **Rivais pegam:**
  - quem passar pela esfera ganha o boost;
  - rivais com a esfera até 70 m à frente desviam para pegar, se o próximo encontro ainda estiver longe;
  - de boost, o rival guarda as armas, ganha aura dourada e vai para cima do alvo para atropelar;
  - o jogador atropelado vê "ATROPELADO!".

## 4. Consequências
- O corpo é genérico (`Rig`, `Hand`) e pode servir aos rivais.
- Na estocada, a lança visual pode ficar alguns centímetros aquém do ponto da física no pico (0,08 s), porque a mão não alcança mais que o braço e o tronco permitem. A física de acerto não mudou.
- Fica para depois: sombra do corpo no chão e animações de mão para trocar de arma.
