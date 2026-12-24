# ADR-104 — Mapas e regras escolhidos na sala online

| Campo | Valor |
|---|---|
| **Status** | Aceito (morte súbita vira zona pelo ADR-124) |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-77 (regras do duelo), ADR-78 (arena e caçada) |

## 1. Contexto
O responsável pelo projeto pediu para escolher os mapas no online e ter mais personalização no duelo e na arena. Até aqui o dono da sala só mudava o número de rounds, e o mapa era sorteado entre todos.

## 2. Decisão
- **Mapas:** na sala com amigos, dos três modos, o dono acende os mapas que entram no sorteio. Um só aceso é o mapa de todos os rounds.
- **Regras do duelo e da arena:** rounds (1, 3, 5, 7), vida, dano, cartas (nenhuma, normal, em dobro), arsenal (todas, só corpo a corpo, sem pesadas, sem nuke), skills, boost na pista e morte súbita.
- **Atalhos:** PADRÃO, JUSTA CLÁSSICA (só bastonete, sem skill nem boost), LÂMINAS e CAOS.
- **Convidados veem o mesmo quadro**, com o que saiu do padrão em dourado.
- **O duelo espera o dono apertar COMEÇAR.** Antes começava quando o rival entrava, e não dava tempo de escolher.
- **MUDAR REGRAS** no fim da partida leva todos de volta à mesma sala.
- **A partida rápida não muda:** regras padrão e todos os mapas. A caçada só escolhe mapas, porque o equilíbrio dos chefes depende das regras.
- As cartas que as regras deixam sem uso (de skill, de esfera) saem do sorteio.
- O servidor valida tudo (`PvpRules.clean`): valor desconhecido vira o padrão.

## 3. Consequências
- Precisa de um deploy do Render. O protocolo continua o mesmo: com o servidor antigo, a sala mostra só os rounds, como antes.
- As últimas regras ficam guardadas no aparelho do dono.
- O equilíbrio foi feito para o padrão. DANO BRUTAL com VIDA FRÁGIL decide a luta em um golpe, de propósito.
- No menu principal, o roguelike não mostra mais o número de lutas.
