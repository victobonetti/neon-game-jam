# ADR-124 — Equilíbrio das armas, giro que cansa e zona que fecha

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-119, ADR-109, ADR-89 (números), ADR-106 (giro sem fim), ADR-17 (dano de raspar no muro), ADR-77, ADR-98 e ADR-104 (morte súbita) |

## 1. Contexto
Pedido do responsável: bazuca e machado com dano absurdo; pistola e metralhadora fracas; corpo a corpo ferindo menos no PvP; fim do dano de raspar no muro; no lugar da morte súbita, uma arena que encolhe, como no Fortnite. "Machado com golpes infinitos ganha de qualquer arma."

O machado ganhava por soma: segurando o ataque ele nunca parava, acertava o capacete em toda a frente, atravessava a aura, cortava balas em metade da volta e ainda tinha a couraça de quem segura arma de golpe.

## 2. Decisão

### Giro que cansa
Segurar o ataque dá um número de voltas; depois o braço cansa e a arma demora mais a voltar, sem aparar. Soltar antes não cansa. A ficha da arma mostra as voltas.

| Arma | Voltas | Descanso a mais |
|---|---|---|
| Espada | 4 | 0,3 s |
| Bastão | 3 | 0,4 s |
| Machado | 3 | 0,7 s |

FOME e ECO valem metade nos golpes de giro.

### Machado
Raio 3,7 → 3,4 m; capacete 56 → 48, peito 38 → 33, moto 34 → 29; cada volta 70% → 60% do golpe; atravessa 35% → 20% da aura; girando, não corta mais balas.

### Tiros
| Arma | Antes → agora |
|---|---|
| Pistola | Peito 12 → 14, moto 9 → 10,5 |
| Metralhadora, por bala | 4,3 → 4,9 no peito |
| Queda com a distância (as duas) | Cheio até 25 m (era 20); 40% a 85 m (era 30% a 75 m) |
| Couraça contra bala | Passa 60 → 75% (escopeta 80 → 85%) |
| Bazuca | Piloto 46 → 34, moto 54 → 38, em cheio × 1,3 → 1,25, raio 8 → 7 m |

Escopeta (38 por tiro) e nuke não mudam. Tiros dos rivais e do Blindado foram compensados para a campanha não endurecer.

### PvP
No duelo e na arena, toda arma de golpe (bastonete incluído) fere × 0,75. As fichas das cartas já mostram esse número. Na caçada, contra chefes, vale inteiro.

### Muro
Raspar não tira mais vida, em nenhum modo; só a velocidade. PARA-CHOQUE fica com a metade do dano de choques.

### Zona no lugar da morte súbita
- O servidor sorteia um centro na pista e manda com o começo do round. Servidor e clientes calculam o resto pelo relógio da luta, sem mensagens a mais.
- Aviso aos 40 s; começa a fechar aos 50 s e vai a 60%, 35%, 18% e 0% da pista, com pausas, em 62 s. A regra da sala vira ZONA FECHA (cedo, normal, tarde). Na caçada começa 140 s mais tarde e só fere jogadores.
- Fora dela, a perda vai de 3% a 12% da vida por segundo, e segue subindo: todo round termina.
- Esferas e caixas de munição nascem dentro.
- Na tela: duas cortinas roxas atravessadas na pista, uma faixa com a parte a salvo e a posição de quem joga, contagem para o próximo passo e, fora dela, borda roxa e o caminho de volta.
- São dois retângulos com um shader sem textura, incluídos no aquecimento.

## 3. Medição
Simulação no PvP, contra quem segura arma de golpe. "Antes" são as regras anteriores.

| Arma | Antes → agora |
|---|---|
| Machado, uma passada girando a 100 km/h: chance de acertar / dano médio | 98% / 48 → 96% / 26 |
| Espada, idem | 94% / 43 → 94% / 32 |
| Machado, 10 s colado | 350 → 151 |
| Espada, 10 s colado | 480 → 308 |
| Pistola, 10 s atrás do alvo | 107 → 169 |
| Metralhadora, 10 s atrás do alvo | 136 → 210 |

A bazuca precisa agora de três foguetes em cheio (eram dois) em quem tem 100 de vida; o teste automático confere.

## 4. Consequências
- O dano, o giro e a zona rodam no servidor: só valem no online depois do deploy manual do Render. O jogo novo num servidor antigo funciona, sem a zona na tela e com a morte súbita antiga sem aviso.
- Clientes antigos num servidor novo perdem vida fora da zona sem vê-la; basta recarregar a página.
- Números em `weapon_stats.gd`, `armor.gd`, `PvpRun.MELEE` e `arena_zone.gd`.
