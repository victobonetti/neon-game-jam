# ADR-63 — Espada de neon: lâmina enorme raspando à esquerda, carga, corte vertical com rastro de luz

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-21 |
| **Revisa** | ADR-61 (a arena passa a dar 4 armas nos coldres; tecla 5; cinco botões no celular) |
| **Relacionados** | ADR-27 (zonas de acerto), ADR-42 (aura), ADR-46 (balas), ADR-48 (boost), ADR-54 (coldres), ADR-64 (roguelike) |

## 1. Contexto
Pedido do responsável pelo projeto: "Nova arma, espada. Ela é segurada raspando no chão do lado esquerdo da moto, com uma mão. Ao usar, é deferido um golpe vertical. Ela é enorme. Ela é uma espada de neon, que deixa um rastro de luz. Pense nas mecânicas certinho."

A justa é decidida em passadas de frente, com o rival passando à **esquerda** (`ideal_distance` = 2,3 m entre os centros, ADR-25). Uma espada precisa pegar exatamente essa faixa. Também precisa de algo que a lança, a pistola, o fogo e a bazuca ainda não têm.

## 2. Decisão

### 2.1 Pegada e visual
- A espada vai na **mão esquerda**. A lâmina mede **3,2 m** (`sword_length`) e é de luz: núcleo quase branco, casca ciano aditiva e um fio magenta no gume.
- Em repouso ela **raspa no chão à frente e à esquerda**. Isso é de propósito: em primeira pessoa, uma lâmina arrastada para trás não aparece na tela. Assim o piloto vê a ponta riscando o asfalto, as faíscas e um risco de luz que fica no chão.
- O golpe deixa uma **fita de luz** larga (a lâmina inteira) que some em ~0,25 s.
- A lança fica no coldre enquanto a espada está na mão.

### 2.2 Carga: raspar no chão
- Com as rodas no chão e a pelo menos 8 m/s, a ponta raspa e **carrega a lâmina** de 0 a 100% em 2 s.
- A lâmina engrossa, brilha e pulsa mais rápido quanto mais carregada. Cheia, faz um "zap" e a barra da ESPADA pisca.
- No ar, parado ou com a arma guardada, não carrega. Guardada, a carga escorre devagar.
- O golpe gasta toda a carga. O dano vai de ×0,7 (sem carga) a ×1,3 (cheia).
- A melhoria LÂMINA FAMINTA (roguelike) carrega 2× mais rápido.
- Isso cria um ritmo próprio: raspar na reta entre as passadas e soltar o golpe na hora.

### 2.3 Golpe vertical
Um clique dá um golpe em três fases:
1. **Preparo**, 0,16 s: a lâmina sobe e passa por cima do ombro.
2. **Corte**, 0,2 s: ela desce pela frente, à esquerda.
3. **Volta**, 0,45 s, e mais 0,35 s de fôlego.

O corte pega quem estiver na **faixa da esquerda**: de 0,7 a 3,3 m para o lado, de 2,4 m atrás a 3,4 m à frente do centro da moto. Isso é o meio-disco que a lâmina varre.

A zona depende de **quando** a lâmina chega:

| Momento do corte | Zona | Dano base |
|---|---|---|
| começo (lâmina no alto) | capacete | 38 no piloto |
| meio | peito | 28 no piloto + 6 na moto |
| fim (lâmina baixa) | moto | 24 na moto |

Acertar o capacete exige soltar o golpe um pouco antes da passada. Cada golpe pega cada adversário uma vez e empurra a moto dele para fora.

### 2.4 Defesa e contra-jogo
- A **aura apara** a espada. A aparada perfeita vale como na lança. Quem bateu leva o golpe cortado, fica 0,9 s travado e balança. Aura espinhosa e contragolpe valem.
- **Boost**: imune.
- Durante o corte, a lâmina **corta balas** que chegam pela esquerda.
- A espada não apara: com ela na mão, o botão de aparar não faz nada, como com a pistola.

### 2.5 Onde aparece
- **Arena**: a espada é a 4ª arma do coldre. Tecla **5**. No celular, cinco botões de arma, mais baixos (20 px) para não subir no terço de cima da tela.
- **Roguelike**: a espada entra no sorteio de armas (ADR-64). O rival **espadachim** (vida 95) aparece a partir da luta 5. Ele raspa com a espada e corta quando prevê que você vai estar na faixa dele no fim do preparo. A chance é de 80% por passada.

## 3. Consequências
- Uma arma corpo a corpo de risco e recompensa: alcance curto e lateral, dano alto com carga e janela de tempo para o capacete.
- O árbitro ganhou `_step_swords`, `slash_result` e os sinais `slashed`, `slash_parried` e `bullet_cut`. A HUD mostra "CORTE!", "NA CABEÇA!" e "CORTE NA MOTO", com efeitos ciano e sons próprios (`slash`, `hum`, `sever`).
- O acerto usa uma faixa, não a geometria exata da lâmina. Numa passada a 50 m/s de aproximação, a geometria exata pediria precisão de ~0,03 s. O desenho da lâmina segue a mesma fase do golpe, então o que se vê bate com o que acerta.
- Testes: `tests/weapons/test_sword.gd` (carga, fases, pose, faixa, dano por carga, uma vez por golpe, lado direito e longe seguros, aura, balas cortadas, espadachim numa passada real).
