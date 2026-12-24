# ADR-119 — Papel de cada arma de golpe, e tiros mais fracos

| Campo | Valor |
|---|---|
| **Status** | Aceito (números pelo ADR-124) |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-63, ADR-89, ADR-106, ADR-118 (golpes), ADR-27 (estocada), ADR-72, ADR-98, ADR-109 (tiros) |

## 1. Contexto
Pedido do responsável pelo projeto: espada e bastão mais rápidos, por alcançarem menos; bastonete com o maior alcance de todos; o machado é hoje o mais forte em amplitude, alcance e dano; armas de fogo fortes demais, sobretudo a metralhadora. A simulação confirmou os dois diagnósticos (seção 3).

## 2. Decisão
| Arma | Papel | Antes → agora |
|---|---|---|
| Espada | Rápida | Ciclo do golpe 1,02 → 0,75 s; volta do giro 0,5 → 0,4 s |
| Bastão | Rápido e pesado | Ciclo 1,28 → 0,89 s; volta 0,65 → 0,5 s |
| Machado | Amplo e seguro de acertar | Raio 4 → 3,7 m; capacete 64 → 56, peito 44 → 38, moto 40 → 34; volta 0,8 → 0,85 s; bônus de velocidade 35 → 30% |
| Bastonete | O mais longo | Estocada 5,25 → 5,95 m, com folga de contato 15 cm maior para quem joga |

- **Haste telescópica.** Alongar a haste inteira foi testado e descartado: ela chega mais rasa, bate no braço antes do peito e encolhe a janela do capacete. A lança nivelada fica igual; na estocada a mão avança 0,7 m e a haste estica o resto. Os rivais não dão estocada, então nada muda neles.

| Tiro | Antes → agora |
|---|---|
| Pistola | Peito 14 → 12, moto 10 → 9 |
| Metralhadora, por bala | 5,9 → 4,3 no peito; erro 0,9° → 1,1°, e até 2,4° com o cano quente (era 1,8°) |
| Queda com a distância (as duas) | Cheio até 20 m (era 25); 30% a 75 m (era 40% a 90 m) |
| Escopeta, por tiro | 42 → 38 |

Bazuca e nuke não mudam. Os rivais de pistola também ferem menos. A torre do Blindado foi compensada para ficar igual.

## 3. Medição
Corpo a corpo: dano médio de um golpe carregado de frente a 100 m/s, e dano em 10 s girando ao lado do rival.

| Arma | De frente | 10 s juntos |
|---|---|---|
| Espada | 60 → 60 | 397 → 480 |
| Bastão | 73 → 73 | 387 → 454 |
| Machado | 78 → 63 | 449 → 350 |

Tiro: dano em 10 s de perseguição entre 8 e 60 m, com erro humano de mira.

| Arma | Contra arma de golpe | Contra arma de fogo |
|---|---|---|
| Pistola | 135 → 107 | 225 → 179 |
| Metralhadora | 202 → 136 | 336 → 227 |
| Escopeta | 40 → 37 | 50 → 46 |

## 4. Consequências
- Girando, o machado ainda acerta 98% das passadas de frente, contra 91 a 94% das outras: perde em dano, não em segurança.
- Os rivais de espada usam os números da espada: o preparo deles cai de 0,16 para 0,13 s, um pouco menos de tempo para aparar.
- A simulação não mede gente fugindo nem erro de rede: falta jogar.
- O servidor decide o dano online: vale depois do deploy manual no Render.
