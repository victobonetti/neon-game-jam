# ADR-146 — O drone evolui a cada carta

| Campo | Valor |
|---|---|
| **Status** | Aceito; o visual foi refeito no ADR-148; níveis, números e sorteio, no ADR-149 |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-142 (cartas e números do drone), ADR-144 (visual), ADR-141 (sorteio das cartas de arma), ADR-76 (rede: versão 18) |

## 1. Contexto
O responsável quer que o drone comece bem pequeno e evolua visualmente com os aprimoramentos, com o fluxo das cartas repensado. Antes, as cartas mudavam só números, e o drone podia passar a partida inteira sem receber nenhuma.

## 2. Decisão

**Cada carta do drone é um nível.** Não há carta de "subir de nível", nem ordem obrigatória: pegou uma carta dele, ele evolui.

| Nível | Forma | Corpo | Largura no ar |
|---|---|---|---|
| 1 | MICRO | casco curto, quatro hélices nuas, um olho | 0,5 m |
| 2 | VESPA | aros de aço, barra de luz | 0,8 m |
| 3 | CAÇADOR | aros vermelhos e acesos, faixa, luz de cauda | 1,2 m |
| 4 | PREDADOR | lâminas na frente e duas barbatanas | 1,6 m |
| 5 | COLOSSO | seis hélices, ombreiras, segunda barra de luz | 2,2 m |

- Cada nível dá +10% de dano e +20% de resistência sobre o de fábrica. O dano de fábrica caiu de 60 para 54 por drone, para o começo ser mesmo pequeno.
- O micro é mais difícil de acertar com bala; o colosso, mais fácil.
- Cada carta também prende uma peça: pilhas, chapas, radar, canhão longo, carga explosiva, olhos extras, marca lilás, dois canos, trem de pouso, anel verde ou turbina.

**Fluxo.** Com o drone no coldre, a carta de arma de cada rodada é dele até o nível 5, na raridade da rodada (sem carta dele nessa raridade, vale o sorteio de sempre). As outras duas cartas não mudam. Depois do nível 5, as que sobram podem continuar saindo, sem subir de nível.

**Na carta.** O 3D mostra o drone como ele vai ficar, a etiqueta diz a forma ("EVOLUI: VESPA") e a ficha mostra o nível.

**Cartas novas.** DOCA DUPLA (ouro: começa com um a mais e cabe mais um), ELO VITAL (prismática: cada tiro certo cura 1 do piloto e da moto) e NÚCLEO DE GUERRA (prismática: +30% de dano e +3 s de fogo).

**Código.** `DroneForm` guarda formas, peças e números. As cartas viram um bit cada em `drone_parts`, dentro das regras da arma, então o drone de cada jogador aparece igual em todas as telas sem mensagem nova na rede.

## 3. Consequências
- Quem tem o drone vê menos cartas da primária e da secundária até o nível 5.
- Carta nova do drone precisa entrar em `DroneForm.PARTS`, sempre no fim (há teste).
