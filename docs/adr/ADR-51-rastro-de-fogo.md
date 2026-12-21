# ADR-51: Rastro de fogo

| Campo | Valor |
|---|---|
| **Status** | Aceito (revisado pelo ADR-54: agora é um lança-chamas de mão, no clique) |
| **Data** | 2026-12-21 |
| **Relacionados** | ADR-17 (aura), ADR-44 (campanha), ADR-46 (armas de fogo), ADR-48 (boost), ADR-50 (A Serra), ADR-52 (salto) |

## 1. Contexto
Pedido do responsável pelo projeto: uma arma nova. Enquanto o botão fica pressionado, a moto deixa um rastro de fogo na pista. Quem passar por ele leva dano no contato e continua queimando por um tempo. O pedido era para "pensar melhor na mecânica".

O que precisava de decisão:
- Recurso: sem limite, o jogador seguraria o botão a corrida inteira e a pista viraria um tapete de fogo.
- Quem é imune: o dono? quem está com a aura? quem está no boost?
- Leitura: o jogador precisa ver o fogo, ver que está queimando e ver o dano que causou (ADR-17/UX).
- Interação com o resto: gelo da Serra, salto da represa (ADR-52), IA.

## 2. Decisão

### 2.1 Controle e tanque
- Ação `flame`: **Shift** no teclado, **B** no gamepad. Funciona com a lança e com a pistola, porque não ocupa a mão da arma: o fogo sai do escapamento.
- **Tanque de 3,5 s** de fogo contínuo (`fire_fuel_time`). Para acender, precisa ter pelo menos 15% de tanque (`fire_min_fuel`), o que evita piscar no fim.
- O tanque recarrega a 20%/s, 1,2 s depois que o botão é solto (`fire_regen_delay`, `fire_regen`). Encher do zero leva cerca de 6 s.
- No HUD, a barra **FOGO** fica no centro, embaixo, e aparece só quando o jogador tem a arma.

### 2.2 As chamas
- Uma chama a cada 1,2 m percorridos, ou a cada 0,04 s parado (`fire_spacing`, `fire_spacing_time`). Elas ficam na pista atrás da moto.
- Cada chama dura **5 s** (`fire_life`) e só arma depois de 0,25 s (`fire_arm`), para não queimar na hora quem vem colado atrás.
- Raio de contato de 1,3 m. A diferença de altura máxima é de 1,2 m: **quem está no ar passa por cima**, o que vale para o salto do ADR-52.
- Busca numa grade de 4 m (`FireTrails`). Com 700 chamas no máximo, é barato.

### 2.3 Dano
| Situação | Piloto | Moto |
|---|---|---|
| Contato com chama (no máximo 1 a cada 0,6 s) | 5 | 4 |
| Queimadura (3 s depois do último contato) | 3/s | 2/s |

- Os multiplicadores de dano de quem acendeu e de quem recebe (`out_mult`, `rider_dmg_out`, `dmg_in`) valem como em qualquer golpe. As melhorias de dano da campanha afetam o fogo.
- **O dono é imune** ao próprio fogo.
- Atravessar fogo de novo **renova** a queimadura, não soma duas.

### 2.4 Como apagar ou evitar
| Contramedida | Efeito |
|---|---|
| **Aura** (aparar, ADR-17) | Bloqueia o contato e **apaga** uma queimadura em curso. A aura dura menos de 1 s, então pede tempo de reação |
| **Boost** (ADR-48) | Imune ao contato e apaga a queimadura |
| **Gelo** da Serra (aderência < 1) | Apaga a queimadura |
| Cair na água (ADR-52) | Apaga a queimadura |
| Pular (ADR-52) | Passa por cima das chamas |
| Desviar de faixa | É a resposta básica: o rastro fica na linha de quem acendeu |

No fogo há três sons: um estalo em loop perto das chamas, um chiado ao apagar e um "whoosh" ao acender.

### 2.5 Leitura visual
- As chamas são quads cruzados com um shader aditivo em degraus, de laranja a amarelo (`flame.gdshader`). Elas encolhem no fim da vida, e o conjunto todo usa um único MultiMesh (`fire_fx.gd`).
- Quem está acendendo solta uma chama no escapamento. Rivais queimando ficam com fogo no corpo.
- Quando o jogador queima, aparece uma **moldura laranja** nas bordas da tela. O rótulo "QUEIMANDO" e os números de dano usam o sistema do ADR-40.
- O dano que o fogo do jogador causa nos rivais entra nos números em tela e no total da luta.

### 2.6 Quem tem a arma
- **Campanha:** a arma é a recompensa da luta 5 (PÓLVORA). Quem vence a luta 5 entra na luta 6 com o rastro. O código CICATRIZ leva direto para lá com a arma.
- A luta 6 (VETERANOS, na Serra) ganha o rival **Incendiário**: 95 de vida, chance alta de usar fogo. A dica da luta é "Shift solta fogo atrás da moto. O Incendiário também."
- **Arena livre:** o jogador tem o fogo, e um dos três rivais também.

### 2.7 IA
- `update_fire`: o rival que tem fogo acende entre 25 e 90 m antes de um encontro de frente, com chance por encontro. Ele também acende quando é perseguido de perto, a menos de 30 m na mesma faixa.
- `blocking_x`: os rivais olham as chamas à frente e **mudam de faixa** para desviar, inclusive do fogo do jogador.

## 3. Alternativas descartadas
- **Fogo infinito:** ganha o jogo sozinho em pista estreita.
- **Munição em cargas** (por exemplo, 3 cargas de 1 s): menos legível que uma barra contínua para algo que se segura.
- **Fogo que queima o dono:** frustrante, porque nas curvas o próprio rastro fica no caminho.
- **Dano só no contato:** não dá a sensação de "pegar fogo". A queimadura curta é o que o pedido descreve ("e por um tempo").

## 4. Consequências
- Surge uma camada de controle de território nas retas da Serra: quem vem atrás precisa escolher entre mudar de faixa, aparar ou pular.
- A aura ganha um segundo uso, apagar fogo.
- Os testes estão em `tests/joust/test_fire_trail.gd`: tanque, contato, imunidade do dono, duração da queimadura, aura, boost, quem está no ar, atraso de armar, expiração e desvio da IA.
