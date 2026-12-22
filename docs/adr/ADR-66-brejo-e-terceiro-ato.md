# ADR-66 — O Brejo, o 3º ato do roguelike (12 lutas), à noite e com faróis

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-22 |
| **Revisa** | ADR-64 (8 lutas viram 12), ADR-65 (tabela de vida ganha o 3º ato) |
| **Relacionados** | ADR-50 (Serra: traçado estádio), ADR-15 (luz pintada nos vértices), ADR-67 (o Blindado), ADR-35 (paleta pastel) |

## 1. Contexto
Pedido do responsável pelo projeto: "Cria uma nova pista, para ser a do ato 3, baseado na arte original. Pode ser um bosque meio parecido com um pantano, com uma aurora boreal em cima. Mais escuro mesmo, e as motos com farois."

Nenhuma arte do Legado mostra um pântano. As artes trazem outros elementos: arena.webp tem treliça de aço vermelho, pendões do leão e do sol e postes de luz laranja. serra.webp tem palafitas e luz baixa. aoi.webp tem os faróis duplos amarelos da moto.

## 2. Decisão
### Corrida
- O roguelike passa a ter **12 lutas em 3 atos de 4**: Anel (1–4), Serra (5–8) e **Brejo (9–12)**. A 4ª luta de cada ato é chefe.
- `MAP_ORDER`, `CODES` (+ BREJO, AURORA, FAROL, SUCATA) e os nomes de luta ganham o Brejo.
- A tabela de vida (ADR-65) segue no 3º ato: ×1,25, ×1,35, ×1,45 e o chefe final ×1,0 (o Blindado já vem com 380 de vida).
- O orçamento de ameaça dos comuns sobe até 16.
- Com 12 lutas cabem as **4 armas** (lutas 2, 4, 6 e 9).

### Traçado (`BrejoTrack`)
- Mesmo estádio da Serra, com reta de 150 m e grampos de 52 m, sem platô.
- **Poças d'água** no asfalto (6 retângulos): seguram a moto (arrasto de 0,35/s) e tiram aderência (grip 0,8).
- Quem passa numa poça espirra água atrás.

### Cenário (`BrejoArena`)
- Um aterro de asfalto velho sobre água preta, entre ciprestes com raízes de escora, copa em camadas e barba-de-velho pendurada.
- Troncos caídos, vitórias-régias, juncos e guarda-corpo de madeira torto.
- Da arte original:
  - pórtico de treliça **vermelha** na largada e no meio da reta, com os **pendões do leão e do sol**;
  - **postes de sódio** com cone de luz na névoa;
  - **palafitas** com janelas acesas e torcida na varanda.
- Céu estrelado e **aurora boreal**: 4 cortinas verde→violeta em arco que ondulam e têm raios (shader aditivo, sem névoa). Vaga-lumes piscam em volta do jogador.
- **Escuro de verdade**:
  - ambiente baixo, névoa verde-escura e só uma luz direcional fraca da aurora;
  - o cenário tem luz pintada, quase preta longe dos postes;
  - o **asfalto é a exceção**: é a única malha com luz de verdade (shader com luz, molhado), para os faróis aparecerem nele;
  - as poças são espelhos escuros com reflexo verde da aurora.

### Faróis (`Headlights`)
- No Brejo toda moto (e o caminhão) acende **um SpotLight3D**. A GL Compatibility tem poucas luzes por malha, por isso um só por veículo.
- O seu é mais forte e mais longo (48 m). O dos rivais tem 28 m e um **clarão** que encara a câmera, para ver quem vem de longe no escuro.
- O farol do Blindado é branco e mais largo.
- Lacaios que chegam no meio da luta também acendem.

## 3. Consequências
- A corrida fica 50% mais longa. Os códigos de luta continuam valendo: SUCATA-N pula direto para o chefe final.
- O Brejo é o mapa mais difícil de ler: você vê o rival pelo clarão do farol antes de ver a moto. É intencional e combina com o 3º ato.
- O asfalto com luz custa mais que o resto do cenário. São uma malha e poucas luzes, e no navegador ficou fluido.
- Testes: `tests/tracks/test_brejo.gd`, `tests/campaign/test_campaign_run.gd` (12 lutas) e `tests/tracks/test_serra.gd` (`map_of`).
