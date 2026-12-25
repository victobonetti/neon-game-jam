# ADR-97 — Três skills, uma por partida, com melhorias próprias

| Campo | Valor |
|---|---|
| **Status** | Aceito; Fantasma e Pulso revistos pelo ADR-138 |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-29 e ADR-35 (energia e recarga da câmera lenta), ADR-73 (cartas), ADR-81 (carga de 20 s no online) |
| **Relacionados** | ADR-48 (boost), ADR-57 (ajuda do celular), ADR-76 (servidor), ADR-78 (arena e caçada) |

## 1. Contexto
A câmera lenta recarregava em cerca de 3 s no roguelike e em 20 s no online. O responsável pelo projeto pediu que ela virasse um golpe especial, escolhido antes da partida junto com duas skills novas, com a mesma recarga nos dois modos (maior que a da campanha, principalmente na parada de tempo) e com melhorias para todas.

## 2. Decisão
**Escolha.** Uma tela (`SkillSelect`) abre antes do roguelike, do código de luta, da arena, do sandbox e de entrar numa partida online. Na sala de espera ainda dá para trocar. A escolha vale até o fim da partida e fica guardada no aparelho.

**Uso.** O mesmo botão para as três (ESPAÇO, A ou o botão do toque). Só funciona com a carga cheia e gasta tudo. A carga começa na metade em cada luta, sobe com o tempo real e também quando você acerta ou apara.

| Skill | Recarga | O que faz |
|---|---|---|
| **Parada de tempo** | 28 s | O mundo quase para por uns 3 s. No roguelike dá para desligar antes e guardar o resto da carga. No online vale para todos, com pausa de 6 s entre dois usos |
| **Fantasma** | 22 s | Por 3 s os rivais andam na metade do ritmo (chefes, a 70%), armas inclusive. Você vai a 130% da velocidade máxima, atravessa motos, nada te fere e pode atacar |
| **Pulso** | 18 s | Num raio de 30 m, apaga a aura e não deixa acender por 5 s; quem foi pego recebe +40% de dano, de quem quer que seja. As placas do Aríete não protegem enquanto isso |

**Melhorias.** Uma de cada raridade para cada skill. Só aparecem para quem a escolheu:

| | PRATA | OURO | PRISMÁTICA |
|---|---|---|---|
| Parada de tempo | AMPULHETA: dura 35% mais | TEMPO ROUBADO: cada golpe certeiro cura 8 | SENHOR DO TEMPO: custa 40% menos, +30% de dano |
| Fantasma | VULTO: +1 s | MUNDO PESADO: rivais ainda mais lentos | ASSOMBRAÇÃO: atravessar fere 18, +25% de dano |
| Pulso | ONDA LARGA: +40% de alcance | DESCARGA: a onda causa 15 | PONTO FRACO: +80% de dano, por 7 s |

Servem para qualquer uma: CÉLULA EXTRA (custa 25% menos), REFLUXO (o antigo TEMPO FAMINTO: acertar com a skill valendo devolve 15%), BATERIA CHEIA (começa carregada e recarrega 20% mais rápido). GELO NAS VEIAS agora enche metade da carga. A carta de piloto e moto tem 35% de chance de ser trocada por uma de skill.

**Um lugar só para os números**: `SkillCatalog`, lido pelo árbitro do roguelike, pelo servidor e pelas telas.

**Online.**
- O relógio é de todos, então o Fantasma não mexe nele: cada moto tem um ritmo (`time_rate`) que multiplica o passo dela. A moto do rival desacelera no aparelho dele, no servidor e na tela dos outros.
- O servidor confere a carga, aplica e avisa a hora exata em que cada efeito acaba.
- Na caçada, Fantasma e Pulso não atingem companheiros.
- Protocolo 8.

## 3. Consequências
- A câmera lenta deixa de servir para toda passada: vira decisão.
- Os números de equilíbrio são de partida e foram conferidos por testes, não por partidas longas entre pessoas.
- No Fantasma, como no boost, a moto não freia.
- No celular a recarga com o tempo é 25% mais rápida no roguelike (antes, 50%); no online é igual para todos.
- Os rivais controlados pelo jogo não usam skills.
