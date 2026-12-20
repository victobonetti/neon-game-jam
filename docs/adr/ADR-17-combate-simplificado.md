# ADR-17 — Combate com três comandos: acelerar = ataque, frear = escudo de energia

| Campo | Valor |
|---|---|
| **Status** | Aceito (aura segurada revista pelo ADR-42: agora é um pulso) |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-14, ADR-16, ADR-18, ADR-20, docs/legado/mapa-de-features.md (§4, L-02 a L-08, L-10, L-11) |

## 1. Contexto
O legado tem mais de 25 comandos. O projeto definitivo deve ser jogável no celular com **3 comandos** (ADR-18): acelerar, frear e direção. A arena em anel com até 4 oponentes (ADR-16) pede decisões rápidas. Pressão e Vetorização já são orgânicas (ADR-14). Falta definir como **mira, ataque e defesa** cabem nesses 3 comandos, mantendo "simples e divertido".

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Restrição | Só acelerar, frear e direção (ADR-18) | Must |
| R-02 | Funcional | Preservar os conceitos: vida dupla piloto × moto (L-02), golpe alto/baixo (L-03), aparar (L-04), Pressão (L-07), Vetorização (L-06) | Must |
| R-03 | Funcional | Meia-volta para enfrentar quem vem atrás (ADR-16) | Must |
| R-04 | Não funcional | Regras entendidas pelo feedback, sem números no manual | Must |
| R-05 | Não funcional | Cada encontro tem uma decisão clara e um resultado legível | Must |

## 3. Proposta
**Ideia central:** a lança fica sempre apontada para o rival que vem de frente, automaticamente. **O que o jogador faz nos últimos metros define o golpe:**

| Nos últimos metros antes do contato | Resultado |
|---|---|
| **Acelerando** | **Ataque**: a lança baixa e aponta para o rival (ADR-20). O golpe acerta o **piloto**. Mais dano quanto maior a velocidade |
| **Freando** | **Escudo**: uma **aura/campo de energia ciano** se acende sob e ao redor da moto. Se o rival atacar, a lança dele **ricocheteia no campo** e é rebatida contra a **moto dele** (aparar). Se o rival não atacou, nada acontece, e você perdeu velocidade |
| **Nem um nem outro** (só embalado) | Sem golpe nem defesa; você toma o ataque do rival, se houver |

Isso forma um "pedra, papel e tesoura" com leitura do rival: atacar vence quem não fez nada, o escudo vence o ataque, e atacar vence o escudo sem custo, porque quem freou à toa perde velocidade e posição. O escudo é **uma aura, não uma postura da lança**, para ser entendido à primeira vista (decisão do responsável pelo projeto, 2026-12-19).

**Mira: "mirar é pilotar".** O jogador não controla a lança diretamente. O alvo é automático (o rival que vem de frente) e a altura também (peito/piloto). A habilidade de mira é a **linha de passagem**, controlada pela direção:
- a lança tem **alcance lateral limitado** e fica do lado esquerdo (ADR-20). Perto demais é colisão (os dois tomam dano); longe demais não há golpe ("LONGE DEMAIS"); na faixa certa, o golpe entra. Referência do legado: de 1,14 m a 3,45 m no Confronto Livre;
- o **crítico** exige alinhamento fino dentro dessa faixa, além de ataque e velocidade alta (telegrafado pelo ponto dourado, ADR-19);
- a **Vetorização** (ADR-14) é a correção ou finta de linha nos últimos metros;
- se o rival vem pelo lado direito, não há golpe ("LADO ERRADO").

Uma correção fina da lança pela inclinação no último instante foi considerada e **descartada**: mistura dirigir com mirar justamente no momento mais tenso.

| Conceito do legado | Como fica |
|---|---|
| Mira alto/baixo (L-03) | Simplificada: o ataque acerta o **piloto**; o dano na **moto** vem do ricochete no escudo do rival (aparar), de colisões e de quedas |
| Aparar (L-04) | Frear na janela = **aura de energia**; contra um ataque, rebate a lança no rival e danifica a moto dele |
| Vida dupla (L-02) | Mantida: o ataque tira do **piloto**; o aparar sofrido, as colisões e a parede tiram da **moto**. Barras grandes sobre cada rival |
| Pressão (L-07) | Chegar reto, centralizado e acelerando faz o rival vacilar (IA) e aumenta a chance de ele frear errado (ADR-14) |
| Vetorização (L-06) | Guinada de direção nos últimos metros muda o lado do golpe e pode fazer o rival errar (ADR-14) |
| Meia-volta | Frear forte + direção toda = derrapagem de 180° |
| Câmera lenta (L-05) | Automática e breve no contato, só para leitura |
| Câmbio (L-10) | Automático. Possível toque de habilidade: a parede inclinada do anel dá velocidade ao descer |
| Energia | Removida |

## 4. Decisão
**A proposta da seção 3 foi aceita integralmente** pelo responsável pelo projeto (2026-12-19). Os valores numéricos (tamanho da janela, dano, velocidade mínima para crítico) são calibrados no protótipo cinza (ADR-16 §6), sem mudar as regras.

## 5. Consequências
- O InputMap fica com `accelerate`, `brake`, `steer_left` e `steer_right`, mais `pause`. As ações `brake_rear`, `shift_up`, `shift_down`, `lance_attack` e `lance_parry` foram removidas do `project.godot`.
- O minigame de câmbio (L-10) e a mira livre saem. Ficam registrados como perdas conscientes.
- O feedback precisa mostrar claramente "você está atacando" (lança baixada, vermelha) e "você está com escudo" (aura ciano sob a moto) na aproximação.

## 6. Como verificar
Playtest no protótipo cinza: um jogador novo entende atacar e usar o escudo em menos de 1 minuto, sem tela de manual, e consegue explicar por que ganhou ou perdeu cada encontro.

## 7. Quando revisitar
Depois do primeiro playtest.

## 8. Revisões
- **2026-12-19 — primeiro protótipo da justa (M2).** Regras implementadas em `src/joust/encounter_resolver.gd` (função pura, testada) com números em `joust_rules.gd`. Ajustes do teste: a **janela de decisão é por tempo** até o contato (1,2 s; aviso na HUD a 3 s), porque a 200 km/h cada um 40 m duravam 0,4 s; o rival ganha um **marcador** com nome e distância, colorido pela postura dele (vermelho = ataque, ciano = escudo, branco = nada), porque em 640×360 a moto some de longe; o **muro interno virou meio-fio** (0,5 m) para dar para ver o rival vindo pelo outro lado do anel. Bot provisório em `src/ai/rival_brain.gd` (posturas por sorteio ponderado, telegraph honesto); as regras completas da IA ficam para o ADR-25.
- **2026-12-19 — revisado pelo ADR-27.** A mira automática e a tabela de resultados deram lugar à lança física: acelerar baixa a lança (que pesa e cansa), a ponta toca zonas do corpo (capacete, peito, braço, moto, roda, haste), frear continua sendo o escudo, agora com aparada perfeita. Os três comandos continuam os mesmos.
- **2026-12-20 (ADR-35):** no PC a lança do jogador baixa só no clique (ou RB); acelerar não arma mais. No celular continua como antes.
