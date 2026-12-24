# ADR-136 — Escudo de choque

| Campo | Valor |
|---|---|
| **Status** | Aceito; comandos revistos pelo ADR-137 |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-35 (choque entre motos), ADR-73 (só a primária apara), ADR-76 (rede: versão 10) |

## 1. Contexto
O responsável pediu uma arma nova: um soco inglês que abre um escudo holográfico na frente da moto, segura quase todo o dano frontal e machuca na batida, desde que em alta velocidade. O risco era virar escudo aberto a luta inteira. Ele decidiu que a força cai com o tempo aberto **e** com o dano segurado, e que uma bazucada pode zerar.

## 2. Decisão
Arma **primária**. Segurar o ataque (ou aparar) abre. *(ADR-137: aparar abre, atacar arremessa.)*

**Uma reserva só**, em `ShieldState`:
- aberto, acaba em 2,5 s; a força é cheia nos primeiros 0,6 s e depois cai junto;
- segurar 120 de dano gasta tudo; explosão gasta o triplo, então um foguete em cheio zera;
- fechado, enche em 3 s. Reabrir logo não devolve a força, e precisa de 15% para abrir;
- zerou, fecha sozinho e só abre soltando e apertando de novo.

**Defesa:** até 95% do dano e do tranco, só num leque de 120° à frente. Lados, costas, fogo, queda e nuke passam. O machado atravessa em parte. Do Blindado, um terço passa e o escudo acaba.

**Batida:** dano = velocidade de quem bate × força. No piloto: 3 a 80 km/h, 12 a 130, 25 a 170, 42 a 209; na moto, até 36. Quem bate não sofre, mantém 70% da velocidade e joga o rival para o lado. Pega 80 cm mais longe que a moto.

**Escudo contra escudo:** vence velocidade × força; o outro perde o escudo. Diferença menor que 6%: os dois zeram, sem dano.

**Não apara.** A aura junto com o escudo seriam duas defesas na mesma mão. No lugar, um golpe nos primeiros 0,15 s é **defesa perfeita**: nada passa, nada gasta e valem as melhorias de aparada perfeita. As cartas que só mexem na aura não são oferecidas a quem está de escudo.

**Melhorias:** LUZ DENSA, CÉLULA FRIA, ARÍETE (prata); VIDRO TEMPERADO, MURALHA, EMBALO (ouro); ESPELHO, ESTILHAÇO (prismática).

**Visual:** um painel de favos que passa de ciano a dourado conforme a velocidade e cujos favos se apagam conforme a força cai. Uma malha e um shader, só desenhados com o escudo aberto.

## 3. Consequências
- A conta é a mesma na campanha e no servidor; o servidor manda a reserva certa a cada golpe segurado.
- `PvpWire.VERSION` passou a 10 (11 no ADR-137): a arma nova não existe para as versões antigas. Quem não atualizar não entra no online.
- Os rivais da campanha ainda não usam o escudo.
