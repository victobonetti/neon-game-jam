# ADR-98 — Ajuda de acerto, armas mais fortes e partidas mais curtas

| Campo | Valor |
|---|---|
| **Status** | Aceito (morte súbita vira zona pelo ADR-124) |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-37 (ponta sem ímã no mouse), ADR-57 (números do celular), ADR-82 (retomada após a derrapada), ADR-84 (direção), ADR-91 e ADR-46 (dano das armas de fogo) |
| **Relacionados** | ADR-76 (servidor), ADR-78 (arena e caçada), ADR-97 (skills), ADR-99 (desempenho) |

## 1. Contexto
Com a câmera lenta virando skill (ADR-97), as lutas passaram a ser em tempo normal. As motos se cruzam a mais de 100 m/s, e o responsável pelo projeto relatou que ficou muito difícil acertar, principalmente online, que a maioria das armas dá pouco dano, que a metralhadora ficou muito mais fraca que a escopeta e que as partidas e a direção podiam ser mais vivas.

## 2. Decisão
### Ajuda de acerto (`AimHelp`)
Vale para quem joga, em qualquer controle, na campanha e no servidor. Os rivais não têm.

| Ajuda | Como funciona |
|---|---|
| **Alvo folgado** | 0,35 m a mais para arma branca e 0,3 m para bala; online 0,5 m nos dois, por causa do atraso. O raspão conta como peito ou moto, nunca capacete. Se o golpe ainda vai pegar em cheio, o raspão espera |
| **Ímã da bala** | O tiro que sai quase na mira dobra para o peito, já com o avanço. Pistola: age até 4°, dobra 2,6°. Metralhadora: 4,5° e 2,4°. Escopeta: 8° e 5°. Bazuca: 6° e 4°. Tiro que já ia acertar não muda, então o do capacete continua valendo |
| **Mira que acompanha** | Com arma de fogo na mão, o olhar segue 60% do movimento de quem está a até 13° do centro. O mouse soma por cima |
| **Ponta que encaixa** | Olhando a até 17° da linha do golpe, a lança encaixa nela, na altura mais próxima do olhar |
| **Linha de passagem** | De mãos soltas e com arma branca, a moto vai para a distância certa. Qualquer toque na direção desliga |
| **Lança por trás** | Dá para espetar quem vai no mesmo sentido, com 55% da força, uma vez a cada 1,4 s |

O servidor aplica as mesmas regras, por isso a versão do protocolo foi para 9.

### Armas
| | Antes | Agora |
|---|---|---|
| Lança (parado → rápido) | 16 → 36, capacete ×2 | 26 → 54, capacete ×1,8 |
| Espada (peito) | 28 | 42 |
| Bastão / machado (peito) | 33 / 30 | 48 / 44 |
| Pistola (peito) | 8 | 14 |
| Metralhadora (por bala) | 4,4; espalha até 3,0°; recarga 3,4 s; 1 pente de reserva | 7; até 1,8°; 2,4 s; 2 pentes |
| Escopeta (tiro cheio) | 36 | 42 |
| Bazuca (piloto / moto) | 55 / 70 | 68 / 84 |

As armas dos rivais são as mesmas, então na campanha e na caçada quem joga recebe 68% do dano: o que ele sofre fica perto do que era.

### Direção
Aceleração 16 → 21 m/s², guidão e curva em alta mais vivos, freio mais forte, muro que raspa menos, retomada um pouco mais curta depois da derrapada (continua gradual, ADR-82). A máxima cai de 62 para 58 m/s: o encontro dura um pouco mais.

### Ritmo online
Cartas 35 → 20 s, primeira escolha 60 → 35 s, contagem 3,6 → 3 s, resultado 4,5 → 3,2 s (7 → 5 s com mais gente), morte súbita aos 65 s em vez de 100 s, partida rápida espera 10 s em vez de 15.

## 3. Medição
Simulação de 60 passagens de frente por arma, com erro humano de mira. O acompanhamento da câmera não entra na conta:

| Erro de mira | Arma | Acerto antes → agora | Dano por passagem antes → agora |
|---|---|---|---|
| ±2° | Pistola | 17% → 76% | 12 → 43 |
| ±2° | Metralhadora | 10% → 61% | 13 → 66 |
| ±2° | Escopeta | 96% → 100% | 13 → 52 |
| ±4° | Pistola | 5% → 52% | 8 → 31 |
| ±4° | Metralhadora | 7% → 40% | 11 → 46 |
| ±4° | Escopeta | 65% → 95% | 10 → 49 |

## 4. Consequências
- É simulação: a sensação de verdade ainda precisa de gente jogando, principalmente online com atraso real.
- Todos no online têm a mesma ajuda, então ninguém leva vantagem por jogar no celular ou no PC.
- Cliente e servidor precisam ser publicados juntos. Versões diferentes não jogam.
