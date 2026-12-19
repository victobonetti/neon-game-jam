# ADR-17 — Combate com três comandos: a lança obedece ao acelerar e ao frear

| Campo | Valor |
|---|---|
| **Status** | Proposto |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-14, ADR-16, ADR-18, docs/legado/mapa-de-features.md (§4, L-02 a L-08, L-10, L-11) |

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

## 3. Proposta (em discussão)
**Ideia central:** a lança fica sempre apontada para o rival que vem de frente, automaticamente. **O que o jogador faz nos últimos metros define o golpe:**

| Nos últimos metros antes do contato | Resultado |
|---|---|
| **Acelerando** | **Golpe alto**: mira no piloto. Mais dano quanto maior a velocidade. Arriscado: se o rival aparar, você toma o contra-ataque |
| **Freando** | **Lança baixa / guarda**: apara um golpe alto e devolve dano; se o rival não atacou, você acerta a moto dele com pouco dano |
| **Nem um nem outro** (só embalado) | Golpe neutro, fraco |

Isso forma um "pedra, papel e tesoura" com leitura do rival: atacar vence o neutro, guardar vence o ataque, e o ataque com velocidade alta vence a guarda de quem chegou devagar.

| Conceito do legado | Como fica |
|---|---|
| Mira alto/baixo (L-03) | Acelerar = alto, frear = baixo |
| Aparar (L-04) | Frear no tempo certo, contra um golpe alto |
| Vida dupla (L-02) | Golpes altos tiram vida do piloto; golpes baixos tiram da moto. Mantida, com barras grandes sobre cada rival |
| Pressão (L-07) | Chegar reto, centralizado e acelerando faz o rival vacilar (IA) e aumenta a chance de ele frear errado (ADR-14) |
| Vetorização (L-06) | Guinada de direção nos últimos metros muda o lado do golpe e pode fazer o rival errar (ADR-14) |
| Meia-volta | Frear forte + direção toda = derrapagem de 180° |
| Câmera lenta (L-05) | Automática e breve no contato, só para leitura |
| Câmbio (L-10) | Automático. Possível toque de habilidade: a parede inclinada do anel dá velocidade ao descer |
| Energia | Removida |

## 4. Decisão
**Pendente.** Passa a *Aceito* (com ajustes) depois de validação com o responsável pelo projeto e do protótipo cinza (ADR-16 §6).

## 5. Consequências (se aceito)
- O InputMap fica com `accelerate`, `brake`, `steer_left` e `steer_right` (mais as ações de UI).
- O minigame de câmbio (L-10) e a mira livre saem. Ficam registrados como perdas conscientes.
- O feedback precisa mostrar claramente "você está atacando" e "você está em guarda" na aproximação (cor da lança, som, postura do piloto).

## 6. Como verificar
Playtest no protótipo cinza: um jogador novo entende atacar e guardar em menos de 1 minuto, sem tela de manual, e consegue explicar por que ganhou ou perdeu cada encontro.

## 7. Quando revisitar
Depois do primeiro playtest.
