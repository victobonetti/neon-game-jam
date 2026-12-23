# ADR-91 — Escopeta remendada

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Relacionados** | ADR-46 (pistola), ADR-73 (coldres e cartas), ADR-76 (online), ADR-86 (recargas com as duas mãos) |

## 1. Contexto
Pedido de uma arma secundária: escopeta com dois tiros quase sem espera entre um e outro e alcance médio. Na recarga, o piloto joga a arma para o alto, a pega de ponta-cabeça e, com a outra mão, coloca os dois cartuchos. Ela é remendada com um pano da cor do jogador.

## 2. Decisão
**Regras** (`ShotgunState`, números em `WeaponStats`):
- 2 cartuchos, 0,12 s entre eles; vazia, recarrega sozinha em 1,7 s. Guardar no meio da recarga faz recomeçar.
- 9 chumbos num cone de 4° de meia abertura. Dano cheio até 14 m (até 36 no peito por tiro), cai para 30% em 48 m, onde o chumbo some.
- Os chumbos que acertam no mesmo passo contam como **um golpe só**: um número de dano, um tranco, um aviso de rede. A aura e a lâmina param o tiro inteiro de uma vez.
- O desenho dos chumbos é fixo (girassol), sem sorteio: servidor e clientes calculam os mesmos, e só um tiro viaja na rede.

**Mira.** O círculo na tela é o cone de verdade. Fica vermelho quando há alguém no alcance. F aproxima.

**Recarga** (`ShotgunAnim`): solta, duas voltas no ar, a mesma mão a pega pelos canos com eles para baixo, os canos se abrem e os estojos saltam, a mão direita enfia os dois cartuchos, um tranco fecha e meia-volta devolve o punho. Os rivais online também aparecem jogando a arma para o alto.

**Pano:** cor do piloto; no online, a cor da moto de cada um.

**Cartas:**
- Prata: CHUMBO GROSSO (+3 chumbos), ESTRANGULADOR (cone 45% mais fechado, +40% de alcance), MALABARISTA (recarga 40% mais rápida).
- Ouro: COICE DE MULA (de perto, joga longe e atordoa), CARTUCHO DRAGÃO (põe fogo), SEGUNDA DOSE (+60% no segundo tiro seguido no mesmo rival).
- Prismática: QUATRO CANOS (quatro tiros), DISPARO NO AR (girando no alto, atira sozinha no rival mais perto).

## 3. Consequências
- A mão esquerda agora pode largar a arma: `RiderArmsModel.animate` aceita `left`.
- O protocolo online passou para a versão 6, junto com a NUKE: quem estiver com a página antiga aberta precisa recarregar.
- Os rivais controlados pelo jogo ainda não usam a escopeta.
