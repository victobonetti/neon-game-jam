# ADR-92 — NUKE

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Relacionados** | ADR-55 e ADR-59 (bazuca e explosões), ADR-73 (coldres e cartas), ADR-75 (aquecimento), ADR-76 (online) |

## 1. Contexto
Pedido de uma arma pesada que é só um botão inocente. A mira é diferente: um círculo de raio grande à frente. Apertado o botão, uma bomba enorme cai do céu depois de um tempo curto.

## 2. Decisão
**Na mão:** uma caixinha creme com um botão vermelho, adesivo sorridente e antena torta. O clique faz a mão direita bater no botão; a bomba é chamada no tapa (0,12 s).

**Mira:** círculo desenhado no chão da arena, acompanhando a inclinação da pista e nunca além do muro. Com o mouse, o olhar dá o rumo e a altura do olhar dá a distância (20 a 100 m; reto, 48 m). No celular, o círculo vai sozinho para onde o rival estará quando a bomba chegar. Laranja = há alguém dentro.

**Bomba:** cai 1,7 s depois. Raio de 18 m, até 95 no piloto e 110 na moto no centro, menos perto da borda. Não fere quem apertou, como a bazuca. Todos veem o círculo vermelho se fechando, ouvem a sirene e o assobio, e quem está dentro lê o aviso para sair.

**Munição:** 1 bomba no começo, no máximo 2. As caixas da pista dão mais uma, com espera maior (20 s).

**Explosão:** clarão na tela, duas ondas de choque, poeira rente ao chão e um cogumelo que sobe.

**Online:** o cliente manda o ponto do chão; o servidor confere arma, munição e distância e decide a explosão. Vale o ponto ajustado por ele.

**Cartas:**
- Prata: PAIOL (+1 bomba), GRAVIDADE DOBRADA (cai em metade do tempo), URÂNIO RICO (+30% de dano).
- Ouro: CRATERA LARGA (+35% de raio), CHÃO RADIOATIVO (a cratera fica em chamas), BOMBA VIVA (o círculo persegue o rival mais perto).
- Prismática: OGIVA MÚLTIPLA (mais 5 explosões em volta).

## 3. Consequências
- `explode` passou a receber a arma: a NUKE usa os mesmos campos de explosão da bazuca, com números próprios (`WeaponStats.VARIANTS`).
- O círculo é refeito a cada quadro (56 pontos no chão), só enquanto o botão está na mão ou há bomba caindo.
- Os rivais controlados pelo jogo ainda não usam a NUKE.
