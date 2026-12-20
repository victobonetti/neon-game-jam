# ADR-44 — Campanha roguelite: níveis, 2 chefes, melhorias e armas (proposta)

| Campo | Valor |
|---|---|
| **Status** | Proposto; implementado pelo ADR-45 e, nas armas de fogo, pelo ADR-46 |
| **Data** | 2026-12-20 |
| **Substitui** | ADR-26 (planejado no plano de implementação, nunca escrito) |
| **Relacionados** | ADR-16 (coliseu, campanha roguelite), legado L-08 (melhorias), ADR-35, ADR-42, ADR-43 |

## 1. Contexto
O responsável pelo projeto quer manter a mecânica roguelite de melhorias depois de cada batalha (L-08), planejar os primeiros níveis em conjunto, criar 2 chefes e ter outras armas, inclusive armas de fogo.

No legado, depois de cada vitória o jogador escolhia 1 entre 3 de 6 melhorias e recuperava 30 de vida do piloto e 25 da moto.

## 2. Estrutura da corrida (proposta)
Uma corrida é uma noite no coliseu: **8 lutas**, das quais **2 contra chefes**. Morrer recomeça do zero.

| # | Luta | Rivais | O que ensina | Novidade |
|---|---|---|---|---|
| 1 | Aquecimento | 1 | baixar a lança, acertar | — |
| 2 | Dupla | 2 | aparar (rivais começam a atacar com mais frequência) | — |
| 3 | Escudeiros | 2 | rival que apara bem: ler e fintar | rival "Muralha" |
| 4 | **Chefe 1: O Aríete** | 1 + 2 lacaios na fase 2 | aparada perfeita abre o capacete | chefe |
| 5 | Pólvora | 3 | o primeiro rival com arma de fogo | rival "Pistoleiro" |
| 6 | Chuva de óleo | 3 | perigos na pista | manchas de óleo, chuva |
| 7 | Elite | 2 elites | tudo junto | rivais com melhorias |
| 8 | **Chefe 2: A Rainha do Anel** | 1 | duelo final em 3 fases | chefe |

Depois de cada vitória: **escolher 1 entre 3 melhorias** e recuperar parte da vida (como no legado). Depois dos chefes, a escolha é de uma **arma** ou de uma melhoria rara.

## 3. Chefes (ideias)
**Chefe 1, O Aríete:** moto pesada e blindada com uma lança enorme.
- **Fase 1:** carga em linha reta, telegrafada com o farol piscando. Aparar no tempo atordoa o chefe e deixa o capacete aberto por 2 s. Golpes no corpo só arrancam placas.
- **Fase 2 (50% de vida):** as placas caem e ele fica mais rápido. Chama 2 lacaios.
- **Ensina:** a aparada perfeita como ferramenta de ataque.

**Chefe 2, A Rainha do Anel:** duelista com lança e pistola, que também usa câmera lenta.
- **Fase 1:** duelo de lança limpo. Ela apara bem e finta.
- **Fase 2:** saca a pistola e atira à distância. Aparada perfeita **devolve a bala**.
- **Fase 3:** as luzes do coliseu se apagam e só os faróis e os neons iluminam. Ela liga a câmera lenta dela; quem tiver energia guardada para a sua ganha a troca.
- **Ensina:** tudo, mais a gestão da energia da câmera lenta.

## 4. Armas (ideia)
**Limitação física:** uma mão fica no guidão e a outra segura a arma (ADR-17). Então **a arma ocupa a mão da lança**, e uma tecla (1/2 ou a roda do mouse) troca entre elas. A lança continua sendo a **única que derruba**; as outras desgastam, empurram ou controlam.

| Arma | Tipo | Ideia |
|---|---|---|
| Lança | corpo a corpo | a base: derruba, crítico no capacete |
| Pistola | fogo | mira com o mouse, 6 balas, recarrega no escudeiro; pouco dano, ótima na câmera lenta |
| Escopeta | fogo | curta distância, empurra a moto do rival; 2 tiros |
| Arpão | fogo/corrente | prende o rival: puxar arranca o piloto se ele estiver lento |
| Mangual elétrico | corpo a corpo | golpe lateral em arco, atordoa; não derruba |
| Minas/óleo | traseira da moto | larga atrás (tecla própria); bom contra quem persegue |

Balas são aparáveis: a aparada comum desvia, a perfeita devolve. Isso amarra as armas de fogo à mecânica de aparar.

## 5. Melhorias (primeiro conjunto)
| Categoria | Melhoria | Efeito |
|---|---|---|
| Lança | Ponta serrilhada | +20% de dano no piloto |
| Lança | Titânio | quebra 50% menos |
| Lança | Estocada dupla | a estocada acerta duas vezes |
| Aparada | Reflexo | janela perfeita +0,05 s |
| Aparada | Contragolpe | após aparada perfeita, o próximo golpe em 2 s é crítico |
| Aparada | Aura espinhosa | a aparada devolve 15 de dano |
| Aparada | Recarga curta | recarga da aura −30% |
| Foco | Célula extra | +40% de energia da câmera lenta |
| Foco | Tempo faminto | acertar na câmera lenta devolve 25% de energia |
| Moto | Chassi blindado | +25 de vida da moto |
| Piloto | Couraça | +25 de vida do piloto |
| Piloto | Adrenalina | abaixo de 30% de vida, +30% de dano |
| Moto | Nitro | toque duplo em W: arrancada curta |
| Armas | Pente estendido | +50% de munição |

## 6. Perguntas em aberto
1. Duração: 8 lutas está bom ou prefere mais curto (5–6)?
2. Morte: recomeça do zero (roguelite puro) ou existe um pouco de progresso permanente (desbloquear melhorias/armas)?
3. Armas na mão da lança, com troca, ou armas montadas na moto (atiram para a frente)?
4. Chefes: as duas ideias servem de base, ou há personagens dos esboços (Ren, Aoi, Serra) que deveriam ser os chefes?

## 7. Próximos passos
Fechar as perguntas e então dividir a implementação em etapas:
1. Corrida com sequência de lutas, melhorias e cura (sem armas novas).
2. Chefe 1.
3. Pistola e balas aparáveis.
4. Chefe 2 e as demais armas.
