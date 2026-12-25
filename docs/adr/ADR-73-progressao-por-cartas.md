# ADR-73 — Progressão por cartas, 94 melhorias e métricas de armas centralizadas

| Campo | Valor |
|---|---|
| **Status** | Aceito; as armas saíram das cartas no ADR-140; troca livre no ADR-141 |
| **Data** | 2026-12-22 |
| **Relacionados** | ADR-43 (aparada), ADR-45/64 (roguelike), ADR-54/72 (coldres), ADR-55 (caixas de munição), ADR-63 (espada), ADR-71 (bastão do Sahur). Substitui as partes de recompensa e de coldres do ADR-64 e do ADR-72 |

## 1. Contexto
Pedido do responsável pelo projeto:
1. A cada round vencido, escolher uma arma ou melhoria, no estilo do TFT, com sorteio. O primeiro round é só com o bastonete medieval.
2. "A cada 3, duas devem ser melhorias, e uma arma."
3. Respeitar os tipos: primárias (bastão, bastonete, espada), secundárias (pistola, chamas) e pesadas (metralhadora, bazuca).
4. Não repetir o tipo da arma oferecida antes de ter uma de cada tipo.
5. A metralhadora passa a precisar de munição, como a bazuca: cada caixa enche um pente.
6. Muitas melhorias, inclusive para as armas equipadas.
7. Mostrar dano, cadência etc. ao exibir as armas, com os números centralizados no repositório.

## 2. Decisão

### 2.1 Cartas
- **Três cartas depois de cada vitória: duas melhorias e uma arma**, em ordem sorteada. O jogador fica com uma. Foi assim que "a cada 3" foi lido: três cartas na mesa, não três rounds.
- As duas melhorias são do **mesmo nível** (PRATA, OURO ou PRISMÁTICA), e o nível melhora ao longo da corrida. Depois de um chefe, é OURO ou PRISMÁTICA.
- **Uma das melhorias é de uma arma equipada**, enquanto houver opção. Nenhuma melhoria se repete na corrida.
- **Cada carta pode ser trocada uma vez** (Q, W, E ou o botão), mantendo o nível da melhoria ou o tipo da arma.
- A tela é única: a antiga "COLDRE OCUPADO" saiu, porque a carta já diz o que será substituído.

### 2.2 Tipos de arma
- O bastonete deixa de ser uma arma fixa: é a **primária padrão**. Bastão ou espada entram **no lugar dele**.
- Teclas: **1 primária, 2 secundária, 3 pesada**.
- A carta de arma passa pelos tipos que faltam sem repetir. O bastonete padrão não conta como "ter uma primária". Quem recusa a primária e já tem os outros dois tipos passa a ver trocas de qualquer tipo. Com os três preenchidos, a carta alterna o tipo.
- Melhorias de uma arma trocada **ficam guardadas** e voltam se ela voltar.
- Como o bastonete pode sair, **toda primária apara**: espada e bastão sobem cruzados na frente do corpo. No meio de um golpe não dá para aparar.
- O bastão não corta balas (a espada corta), a não ser com HOME RUN.

### 2.3 Munição pesada
| Arma | Começo | Caixa | Reserva máxima |
|---|---|---|---|
| Metralhadora | pente de 45 + 1 | 1 pente | 3 pentes |
| Bazuca | 1 foguete | 1 foguete | 2 foguetes |

Sem reserva, a metralhadora não recarrega. As caixas só aparecem com uma arma pesada. No Sandbox, a munição pesada é infinita.

### 2.4 Métricas num lugar só
- **`src/weapons/weapon_stats.gd`** (`WeaponStats.TABLE`) é a única fonte dos números das armas. `JoustRules` lê dela, e as cartas também.
- `lines()` monta a ficha da carta, `compare()` o antes e depois, e `rules_for()` a cópia das regras com as melhorias de uma arma. Os rivais seguem nas regras base.
- **`src/campaign/upgrade_catalog.gd`** traz todas as melhorias como dados. Só as que mudam comportamento (`perk`) têm código, no árbitro ou na moto.
- Todo dano passa por `_hurt()` no árbitro, com o tipo (golpe, bala, fogo, explosão, choque, queda).

### 2.5 As 94 melhorias
Entre colchetes, onde ela vale.

#### PRATA

- [PILOTO E MOTO] **COURAÇA**: +25 de vida máxima do piloto
- [PILOTO E MOTO] **CHASSI BLINDADO**: +25 de vida máxima da moto
- [PILOTO E MOTO] **REMENDO**: Recupera 60 de piloto e de moto agora
- [PILOTO E MOTO] **KIT DE CAMPANHA**: +20 de cura (piloto e moto) depois de cada luta
- [PILOTO E MOTO] **AURA LIGEIRA**: A aura de aparar recarrega 40% mais rápido
- [PILOTO E MOTO] **REFLEXO**: Aparada perfeita: janela +0,05 s
- [PILOTO E MOTO] **AURA LONGA**: A aura fica acesa 0,25 s a mais
- [PILOTO E MOTO] **CÉLULA EXTRA**: A câmera lenta gasta 35% menos energia
- [PILOTO E MOTO] **MOTOR ENVENENADO**: +8% de velocidade máxima, +20% de aceleração
- [PILOTO E MOTO] **PNEUS MACIOS**: Curvas 25% mais fechadas e freio 25% mais forte
- [PILOTO E MOTO] **PARA-CHOQUE**: Choques entre motos doem metade; raspar no muro não dói
- [PILOTO E MOTO] **FERRO-VELHO**: Cada rival que você derruba conserta 25 da moto
- [PILOTO E MOTO] **SEGUNDO FÔLEGO**: Cada rival que você derruba cura 15 do piloto
- [PILOTO E MOTO] **COLETE À PROVA**: Balas causam 40% menos dano em você
- [PILOTO E MOTO] **JAQUETA DE AMIANTO**: Fogo e explosões causam 60% menos dano em você
- [PILOTO E MOTO] **BOTAS DE ÍMÃ**: 40% mais difícil ser arrancado da moto
- [BASTONETE MEDIEVAL] **PONTA SERRILHADA**: +25% de dano do bastonete
- [BASTONETE MEDIEVAL] **BRAÇO DE FERRO**: Aguenta o dobro do tempo nivelado e treme metade
- [BASTONETE MEDIEVAL] **PONTA MAGNÉTICA**: A ponta acerta 20 cm mais longe do alvo; estocada +60 cm
- [BASTÃO TUNG TUNG] **PREGOS ENFERRUJADOS**: +25% de dano do bastão
- [BASTÃO TUNG TUNG] **MADEIRA DE LEI**: Carrega em metade do tempo
- [ESPADA DE LUZ] **FIO DE PLASMA**: +25% de dano da espada
- [ESPADA DE LUZ] **LÂMINA FAMINTA**: Carrega 2x mais rápido raspando
- [ESPADA DE LUZ] **LÂMINA LONGA**: +80 cm de alcance
- [PISTOLA] **PENTE ESTENDIDO**: +4 balas no pente
- [PISTOLA] **MÃO LEVE**: Recarrega 45% mais rápido
- [PISTOLA] **CALIBRE .50**: +45% de dano, cadência 15% menor
- [CHAMAS] **TANQUE RESERVA**: +60% de tanque e enche 50% mais rápido
- [CHAMAS] **MISTURA RICA**: +40% de dano do jato e do rastro
- [CHAMAS] **ASFALTO EM BRASA**: O rastro dura 80% mais
- [CHAMAS] **BOCAL ABERTO**: Jato 50% mais longo e mais largo
- [METRALHADORA] **TAMBOR DUPLO**: +30 balas por pente
- [METRALHADORA] **MÃOS LIGEIRAS**: Recarrega 45% mais rápido
- [METRALHADORA] **CANO DE TUNGSTÊNIO**: Metade do erro e quase não abre com o calor
- [BAZUCA] **PORTA-FOGUETES**: Começa com +1 foguete de reserva; cabe +1
- [BAZUCA] **CARREGADOR VELOZ**: Recarrega 45% mais rápido

#### OURO

- [PILOTO E MOTO] **PLACAS REATIVAS**: -20% de dano recebido
- [PILOTO E MOTO] **AURA ESPINHOSA**: Aparar causa 20 de dano em quem bateu
- [PILOTO E MOTO] **CONTRAGOLPE**: Após aparada perfeita: dano dobrado por 3 s
- [PILOTO E MOTO] **TEMPO FAMINTO**: Acertar na câmera lenta devolve 25% de energia
- [PILOTO E MOTO] **ADRENALINA**: +30% de dano com menos de 30% de vida
- [PILOTO E MOTO] **VAMPIRO DE NEON**: Cura 10% de todo o dano que você causa
- [PILOTO E MOTO] **GELO NAS VEIAS**: Aparada perfeita enche a câmera lenta e cura 8
- [PILOTO E MOTO] **LARGADA QUEIMADA**: Começa toda luta com boost: imortal e atropelando
- [PILOTO E MOTO] **ÍMÃ DE ESFERAS**: Esferas de boost em dobro, alcance maior e +2 s de boost
- [PILOTO E MOTO] **CHIFRES DE NEON**: Atropelar no boost causa 80% mais dano
- [PILOTO E MOTO] **EXECUTOR**: +40% de dano em rival com menos de 35% de vida
- [PILOTO E MOTO] **PRIMEIRO SANGUE**: O primeiro golpe em cada rival causa +60%
- [PILOTO E MOTO] **CERCADO**: +15% de dano por rival de pé além do primeiro
- [PILOTO E MOTO] **CAÇA-CHEFES**: +25% de dano contra chefes
- [PILOTO E MOTO] **FRENESI**: Derrubou um rival: +40% de dano por 6 s
- [PILOTO E MOTO] **TROCA RÁPIDA**: Trocar de arma: +35% de dano por 3 s
- [PILOTO E MOTO] **SOBREVIVENTE**: Nunca começa uma luta com menos de 70% de vida
- [PILOTO E MOTO] **PACTO DE NEON**: -20 de vida máxima. Ganha uma PRISMÁTICA sorteada
- [ARMA PESADA] **INTENDENTE**: Caixas de munição em dobro; cada uma conserta 10 da moto
- [BASTONETE MEDIEVAL] **HASTE DE TITÂNIO**: O bastonete quebra metade das vezes
- [BASTONETE MEDIEVAL] **HASTE RESERVA**: Quebrou? Outro bastonete na mão em 3 s, sem escudeiro
- [BASTONETE MEDIEVAL] **CARGA DE CAVALARIA**: O bônus de velocidade do golpe quase dobra
- [BASTONETE MEDIEVAL] **QUEBRA-ELMO**: Capacete: dano ×3 em vez de ×2
- [BASTONETE MEDIEVAL] **PERFURA-AURA**: Aparado, o golpe ainda passa com 50% do dano
- [BASTÃO TUNG TUNG] **NOCAUTE**: Com carga cheia, derruba na hora rival com menos de 50% de vida
- [BASTÃO TUNG TUNG] **HOME RUN**: Bastonada no ar rebate balas de volta em quem atirou
- [ESPADA DE LUZ] **PUNHO SOLTO**: Volta do golpe em metade do tempo
- [ESPADA DE LUZ] **LADRÃO DE LUZ**: Cada corte cura 7 do piloto
- [ESPADA DE LUZ] **LÂMINA ELÉTRICA**: O corte atordoa por 1 s e freia o rival
- [PISTOLA] **GATILHO LEVE**: +60% de cadência
- [PISTOLA] **TIRO NA TESTA**: Capacete: dano ×3,2 em vez de ×1,8
- [PISTOLA] **ÚLTIMA BALA**: A última do pente causa ×4
- [PISTOLA] **RICOCHETE**: A bala que acerta salta para outro rival com 80% do dano
- [PISTOLA] **BALA INCENDIÁRIA**: Quem leva tiro pega fogo por 3 s
- [CHAMAS] **NAPALM**: Queimadura dura o dobro e dói 60% mais
- [CHAMAS] **NITRO**: Soltando fogo: +18% de velocidade e aceleração dobrada
- [METRALHADORA] **CINTO DE MUNIÇÃO**: Caixa vale 2 pentes; +1 no começo e +2 de reserva
- [METRALHADORA] **PÓLVORA QUENTE**: +35% de dano por bala
- [METRALHADORA] **GIRO RÁPIDO**: +40% de cadência
- [METRALHADORA] **BALA PERFURANTE**: As balas atravessam o rival e acertam quem vem atrás
- [BAZUCA] **OGIVA GORDA**: +45% de raio da explosão
- [BAZUCA] **CARGA OCA**: +35% de dano da explosão
- [BAZUCA] **TERRA ARRASADA**: A explosão deixa um círculo de fogo na pista

#### PRISMÁTICA

- [PILOTO E MOTO] **FÊNIX**: Uma vez por luta: cair de vez vira levantar com 40% de vida, explodindo
- [PILOTO E MOTO] **CANHÃO DE VIDRO**: +60% de dano, -30 de vida máxima (piloto e moto)
- [PILOTO E MOTO] **FORTALEZA**: +70 de vida máxima (piloto e moto), -6% de velocidade
- [PILOTO E MOTO] **SENHOR DO TEMPO**: Câmera lenta gasta 60% menos e dá +30% de dano
- [PILOTO E MOTO] **REFLEXO TOTAL**: Toda aparada é perfeita
- [PILOTO E MOTO] **REAÇÃO EM CADEIA**: Rival derrubado por você explode e leva os vizinhos
- [PILOTO E MOTO] **PILHAGEM**: Ganha agora duas melhorias de OURO sorteadas
- [BASTONETE MEDIEVAL] **PONTA EXPLOSIVA**: Cada acerto do bastonete explode: 25 em área e todo mundo voa
- [BASTÃO TUNG TUNG] **TUNG TUNG TUNG**: A cada 3 acertos, o terceiro causa ×2,5 e atordoa
- [ESPADA DE LUZ] **ONDA CORTANTE**: Golpe com carga cheia lança um leque de luz à frente
- [PISTOLA] **CANO DUPLO**: Cada disparo solta duas balas pelo preço de uma
- [CHAMAS] **SANGUE DE DRAGÃO**: Soltando fogo você se cura 5 por segundo
- [METRALHADORA] **MOEDOR**: Quanto mais quente o cano, mais dano: até ×2
- [BAZUCA] **FOGUETE TELEGUIADO**: O foguete persegue o rival mais próximo do rumo dele
- [BAZUCA] **FOGUETE DE CACHO**: A explosão solta mais 4 explosões menores em volta

## 3. Alternativas consideradas
- **Um round de arma a cada dois de melhoria:** mais fácil de equilibrar, mas metade das escolhas ficaria sem decisão entre arma e melhoria.
- **Manter o bastonete sempre na mão:** contraria a lista de primárias do pedido e deixaria duas primárias ao mesmo tempo.
- **Perder as melhorias da arma trocada:** pune a troca e desestimula experimentar.

## 4. Consequências
- Um `CampaignRun` com código pula lutas escolhendo cartas sozinho; as lutas geradas pelos códigos antigos continuam iguais.
- Os números das melhorias são um primeiro ajuste e precisam de teste em jogo, principalmente as combinações de prismáticas.
- Corrigido no caminho: um comentário engolia parte do perfil do Blindado, que entrava na luta sem os parâmetros de leitura e velocidade. Um teste agora confere todos os perfis.
- Corrigido no caminho: um rival derrubado gerava erro a cada quadro depois que o corpo sumia.
- Testes: `tests/campaign/test_cards.gd`, `tests/joust/test_perks.gd`. O runner aceita `-- 1/4` para rodar em partes.
