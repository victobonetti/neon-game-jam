# ADR-35 — Piloto arrancado da moto, choque que repele, lança só no clique, câmera lenta quase sem recarga, cenário pastel

| Campo | Valor |
|---|---|
| **Status** | Aceito (as cores do cenário mudaram no ADR-83) |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-17 (acelerar = ataque), ADR-29 (energia da câmera lenta), ADR-30 (cores do cenário), ADR-34 |
| **Relacionados** | ADR-15, ADR-19, ADR-27 |

## 1. Contexto
Depois de testar o modo mouse, o responsável pelo projeto pediu:
1. Câmera lenta com recarga **extremamente reduzida**: é mecânica essencial.
2. A lança **não pode ficar sempre armada**: só no clique.
3. Acertar um inimigo deve **derrubá-lo da moto**, conforme o impacto. Em baixa velocidade a moto **rodopia**, e o corpo cai no chão separado. Dar peso. Choque entre motos deve **repelir**.
4. Cenário em cores **mais pastel**, para destacar o personagem principal e os inimigos.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Câmera lenta disponível de novo em poucos segundos | Must |
| R-02 | Funcional | A lança só baixa com clique (ou RB); acelerar não arma | Must |
| R-03 | Funcional | Golpe forte arranca o piloto; o corpo voa, quica e para; a moto desliza ou rodopia | Must |
| R-04 | Funcional | Choque entre motos empurra as duas com força | Must |
| R-05 | Não funcional | Cenário menos saturado e mais claro; pilotos mantêm cores fortes | Must |
| R-06 | Restrição | Sem motor de física com colisores (web, single-thread) | Must |

## 3. Opções consideradas
- **Ragdoll de juntas (física do Godot):** peso realista, mas caro na web e o anel não tem colisores. Rejeitada.
- **Corpo inteiro como um só bloco com física própria (escolhida):** voo balístico, giro, quique, arrasto e deitar de costas, usando a superfície do anel como chão.
- **Pastel por pós-processamento:** desbotaria os pilotos junto. Rejeitada.
- **Pastel só nas cores do cenário (escolhida):** nos vértices, na torcida e no asfalto.

## 4. Decisão
**Câmera lenta (R-01)**
- Recarga passiva **35%/s em tempo real** com ela desligada (do zero ao cheio em ~3 s). Antes era 1%/s.
- Liga com **8%** (antes 15%). O gasto continua 30%/s (cheia dura ~3,3 s). Acertar e aparar continuam enchendo.

**Lança só no clique (R-02)**
- O acelerador não baixa mais a lança do jogador. Ela baixa com o **clique esquerdo** (mouse preso) ou **RB** no gamepad; RB solto rápido também estoca.
- No celular o acelerar continua baixando a lança (controles de toque intocados).
- Sem o mouse preso, a legenda mostra só pilotar e "CLIQUE mirar com o mouse".

**Piloto arrancado (R-03)**
- Impacto = derrubada do golpe × (0,55 + 0,45 × velocidade de quem ataca) + 0,35 × dano já sofrido. Acima de **0,75**, o piloto cai da moto e está fora da batalha.
  - Crítico no capacete em velocidade: cai.
  - Primeiro golpe no peito: fica; um segundo com o piloto machucado: cai.
- Vida zerada continua derrubando, como antes.
- O corpo (com a lança) sai da moto com a velocidade dela (60%) mais o golpe no sentido de quem atacou e um impulso para cima. Gira para trás, gravidade 15 m/s² (mais pesado que o real), quica (30%), arrasta no chão, para deitado de costas. Não atravessa os muros. Some depois de 9 s.
- A moto sem piloto deita de lado e arrasta (7 m/s²). Ela **rodopia** em volta da vertical: até 7,5 rad/s parada, 1,2 rad/s em alta velocidade.
- O jogador derrubado: a câmera é a cabeça; voa, gira, quica e para olhando o teto, enquanto a moto rodopia à frente. Braço e lança somem da moto.

**Choque entre motos (R-04)**
- Empurrão lateral de **9 + 12 × aproximação** m/s (antes 5 + 6). Sobra 35% da velocidade (antes 50%). O choque também joga o piloto para trás (câmera).

**Cenário pastel (R-05)**
- Cada cor do cenário perde 40% da saturação e clareia 20% na direção de um lilás claro (`ArenaLight.pastel`). Vale para estruturas, placas, faixas, lojas, cidade e relógios; a torcida a 80%; o asfalto no shader. Os halos de luz ficam de fora.
- Céu e névoa em lilás acinzentado.
- Motos, pilotos e lanças não mudam: o vermelho da Ren e as cores das equipes saltam do fundo.

## 5. Consequências
- **Positivas:** golpes com peso e resultado visível; batalhas mais curtas e decisivas; a câmera lenta vira ferramenta de todo encontro; personagens legíveis.
- **Negativas:** um crítico pode encerrar a batalha do jogador de uma vez; o modelo do corpo caído é rígido (sem juntas).
- **Riscos:** fácil demais derrubar. **Mitigação:** limiar e pesos no grupo "Desmontar (ADR-35)" de `joust_rules.gd`.

## 6. Como verificar
- `tests/joust/test_unseat.gd`: crítico derruba; primeiro peito não, peito com piloto machucado sim; velocidade pesa; choque repele forte; corpo voa, quica, para deitado de costas; corpo não sai do anel; câmera lenta recarrega em ≤ 4 s.
- Smoke sem tela (60 s): rivais se derrubam com críticos, sem erros.
- No navegador: um rival derrubado de propósito à frente do jogador (build temporária) mostra o corpo voando e caindo e a moto deitada rodopiando. A captura do cenário mostra o pastel com a moto vermelha em destaque.

## 7. Quando revisitar
No próximo playtest: limiar de derrubada, força do choque e se o jogador deve ter um limiar um pouco maior que os rivais.
