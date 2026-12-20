# ADR-48 — Bala rápida, mira com a pistola, recarga com uma mão, braços vivos e esfera de boost

| Campo | Valor |
|---|---|
| **Status** | Aceito (revisado pelo ADR-49) |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-46 (armas de fogo), ADR-20/ADR-24 (braços em primeira pessoa) |
| **Relacionados** | ADR-42, ADR-43, ADR-45 |

## 1. Contexto
Pedidos do responsável pelo projeto:
1. Deixar o projétil muito mais rápido.
2. Com a pistola na mão, não há aparada: o botão vira mira.
3. Animação de recarga com uma mão só.
4. Mão mais solta no guidão. O protagonista parecia um boneco de plástico; ele quer mais fluidez.
5. Uma esfera que aparece a partir da segunda luta e dá boost de velocidade e imortalidade por alguns segundos. Durante o boost, o choque com outros vale e causa dano aumentado, e não dá para usar armas.

## 2. Decisão

### 2.1 Bala
- Velocidade de 95 para **320 m/s** e alcance de 90 para 140 m. Na prática, o tiro é quase instantâneo. O aviso continua sendo o laser vermelho do rival (0,55 s).

### 2.2 Mira (ADS)
- Com a pistola na mão, o botão de aparar (F / clique direito / gamepad) **mira**:
  - o campo de visão fecha para 42°;
  - a pistola vem para o centro, abaixo da mira;
  - o erro cai para 25%;
  - a cruz da tela fecha e ganha um ponto vermelho.
- **Não há aparada** com a pistola na mão. É o preço de trocar a lança pela arma.
- A pistola ganhou alça e massa com pontos luminosos. Mirando, ela deixa de ser um bloco escuro.

### 2.3 Recarga com uma mão
Quando o pente acaba (1,6 s), a pistola é animada em etapas:
1. Deita de lado e o pente vazio cai (o pente cai junto com a moto e some).
2. Desce até a coxa e o pente novo entra.
3. Sobe inclinada e engatilha.

Cada etapa tem um som: pente saindo, pente entrando, ferrolho.

### 2.4 Braços vivos
- Cada braço agora é **braço + antebraço + mão**. A malha é montada na pose de descanso e, a cada quadro, um **IK de dois ossos** recoloca o braço com a dobra do cotovelo preservada.
- **Tronco:** é uma mola. Atrasa nas curvas e nas acelerações, trepida com a velocidade e respira quando a moto está parada.
- **Mão direita:** fica um pouco solta acima do punho e quica com a velocidade. Ela **gira o acelerador** conforme o W.
- **Mão da lança:** acompanha 60% do giro da lança (mira, aparada).
- **Mão da pistola:** segue a pistola na mira e na recarga.

### 2.5 Esfera de boost
- Na campanha, **a partir da segunda luta**. A primeira esfera aparece 7 s depois do início, num ponto sorteado do anel, longe do jogador. Ela é dourada, gira, flutua e tem um facho de luz até o alto para ser vista de longe. Depois de pega, a próxima vem em 14 s.
- Passar por ela dá **4 s de boost**:
  - velocidade-alvo de 1,45× a máxima, sem frear nem perder embalo;
  - **imortal:** sem dano, sem empurrão e sem ser arrancado da moto; as balas resvalam e as lanças não pegam;
  - **sem armas:** não golpeia, não atira, não apara e não troca de arma;
  - o choque alcança mais longe, e quem leva o choque perde 22 no piloto e 30 na moto e pode ser arrancado da moto ("ATROPELADO!").
- Feedback:
  - anel dourado no chão;
  - campo de visão abre mais 14°;
  - barra "BOOST" acima da mira;
  - sons de pegar, de boost ligando e de desligando.
- Os rivais não pegam a esfera nesta versão.

## 3. Consequências
- A pistola ganha um custo claro: com ela na mão, você fica sem defesa contra tiros e lanças.
- O IK é genérico (`RiderArmsModel.Rig`). Ele pode servir aos rivais e a outras armas.
- Fica para depois:
  - esfera na arena;
  - rivais disputando a esfera;
  - balanceamento do boost;
  - recarga manual com pente pela metade.
