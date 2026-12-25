# ADR-141 — Melhorias mais variadas: roleta livre e alterações

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-73 (cartas e troca), ADR-140 (mão de cartas), ADR-76 (rede: versão 15) |

## 1. Contexto
Com as armas fixas (ADR-140), a variedade da partida passou a vir só das melhorias. O responsável pediu:
- manter as cartas de número, vida inclusive, porque são úteis;
- muita variação: trocar uma carta de arma pode dar qualquer outra coisa, até de outra arma;
- alterações que mudam o jeito de jogar, "com cuidado"; fusões entre armas ficam para depois;
- uma carta trocada não pode reaparecer em outro lugar da mesma mão.

## 2. Decisão
**A mão.** Uma carta de arma equipada, uma de piloto, moto ou skill, e uma de qualquer assunto.

**A troca** dá qualquer assunto, na mesma raridade enquanto houver. Os assuntos (primária, secundária, pesada, skill, piloto e moto) têm a mesma chance, tenham muitas ou poucas cartas. "Outra arma" é outra arma **equipada**: melhoria de arma que o jogador não tem seria uma carta morta.

**Sem repetição.** `CampaignRun.shown` guarda tudo que a mão mostrou, e nada disso volta até a próxima. Vai junto na corrida guardada.

**Alterações** (`alter`): dão uma coisa e cobram outra, com etiqueta na carta. Cuidados:
- só uma por arma, uma por skill e uma de piloto e moto;
- `not_with` impede pares perigosos (TIRO ÚNICO com ÚLTIMA BALA, BALOTE com CHUMBO GROSSO) ou que se anulam;
- as de arma e de moto são só números já existentes, sem código novo de combate; só as três de skill têm código;
- um teste exige ganho e preço em cada uma, e mantém o dano por segundo entre 0,6 e 1,45 vezes o da arma original.

## 3. As cartas novas
| Carta | De | Tipo | Efeito |
|---|---|---|---|
| REFORÇO | piloto e moto | número | +15 de vida máxima do piloto e da moto |
| MÃO PESADA | piloto e moto | número | +10% de dano com qualquer arma |
| CORAÇÃO DE AÇO | piloto e moto | número | +45 de vida máxima do piloto |
| CASCO DE GUERRA | piloto e moto | número | +45 de vida máxima da moto |
| PESO PENA | piloto e moto | alteração | +14% de velocidade e +30% de aceleração, mas -30 de vida máxima da moto |
| LASTRO | piloto e moto | alteração | -25% de dano recebido e difícil de arrancar da moto, mas -8% de velocidade |
| VARA DE JUSTA | lanca | alteração | Estocada 1,6 m mais longa, mas -15% de dano |
| CABO LONGO | bastao | número | +80 cm de alcance |
| BRAÇO DE ARENA | bastao | número | O giro aguenta 3 voltas a mais |
| TACADA | bastao | número | +80% de empurrão e +15% de dano |
| TACO OCO | bastao | alteração | Golpes bem mais rápidos, mas -25% de dano e metade do empurrão |
| DEMOLIDOR | bastao | alteração | +60% de dano na moto, mas -25% no piloto |
| MONTANTE | espada | alteração | +40% de dano e +40 cm, mas o golpe fica bem mais lento |
| BAILARINA | espada | alteração | O giro dá 5 voltas a mais e roda mais rápido, mas o golpe carregado perde 25% |
| LUA MINGUANTE | machado | alteração | Golpes bem mais rápidos, mas -25% de dano |
| LANÇADOR | escudo | alteração | Arremesso 60% mais forte e mais rápido, mas a batida perde 40% |
| BROQUEL | escudo | alteração | +35% na batida e força de volta mais rápido, mas o escudo cobre só 72° |
| TIRO ÚNICO | pistola | alteração | +80% de dano por bala, mas metade do pente e cadência bem menor |
| RAJADA | pistola | alteração | O dobro de balas e de cadência, mas cada uma fere 45% menos e erra mais |
| CANO SERRADO | escopeta | alteração | +4 chumbos, mas o cone dobra e o alcance cai 40% |
| BALOTE | escopeta | alteração | Só 3 chumbos, retos e longe, mas -15% de dano no total |
| COMBUSTÃO LENTA | rastro | número | A queimadura dura 2 s a mais |
| MAÇARICO | rastro | alteração | Jato 60% mais forte, mas 40% mais curto, e o rastro some logo |
| TRILHA DE FOGO | rastro | alteração | O rastro fere 80% mais e dura mais, mas o jato perde metade do dano |
| FUZIL | metralhadora | alteração | +80% de dano por bala e mira firme, mas metade da cadência |
| PICOTADOR | metralhadora | alteração | +60% de cadência e +30 balas, mas -20% de dano e o dobro do erro |
| LANÇA-GRANADAS | bazuca | alteração | Recarga veloz e +2 foguetes, mas a explosão é bem menor |
| OGIVA TÁTICA | nuke | alteração | Mais bombas e mais rápidas, mas -45% de dano e raio |
| TEMPO PICADO | tempo | alteração | A parada custa metade da carga, mas dura metade |
| VOLTA EXPLOSIVA | fantasma | alteração | Quando o Fantasma acaba, você explode e joga longe quem está perto. Ele dura 1 s a menos |
| BURACO NEGRO | pulso | alteração | O Pulso puxa os rivais para perto de você, em vez de deixar as motos lentas |

## 4. Consequências
- São 167 melhorias. O bastão, que tinha 5, tem 10.
- BURACO NEGRO não puxa chefes: neles o Pulso segue deixando lento.
- O equilíbrio foi conferido por conta, com cada alteração sozinha. As somas com outras cartas pedem partidas de verdade.
