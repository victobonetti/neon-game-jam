# ADR-55: Bazuca

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-21 |
| **Relacionados** | ADR-21 (simulação), ADR-35 (queda física), ADR-48 (boost), ADR-52 (voo e pouso), ADR-54 (arsenal) |

## 1. Contexto
Pedido do responsável pelo projeto: "Nova arma: BAZUCA. Apenas um disparo, e demora muito tempo pra recarregar. Precisa achar munições pela pista (se a bazuca estiver equipada). Mas é dano absurdo e faz geral voar."

## 2. Decisão

### 2.1 Arma e munição
- A bazuca é uma arma de coldre (ADR-54). Fica na mão da lança, com o tubo no ombro esquerdo (`bazooka_model.gd`).
- **Um foguete no tubo.** Um clique dispara. Sem foguete, o clique sai em seco.
- **Recarga de 5 s** (`bazooka_reload`). Ela só anda **com a bazuca na mão** e **com foguete de reserva**. Se guardar a bazuca no meio, a recarga recomeça. Na recarga o tubo desce, gira e o nariz do foguete reaparece no fim.
- **Reserva só nas caixas da pista** (`ammo_crates.gd`):
  - Aparecem **somente com a bazuca no arsenal**: no máximo 2 na pista, uma nova a cada 8 s, entre 60 e 200 m à frente do jogador.
  - São caixas verde-oliva com faixas amarelas e um foguete pintado, girando, com um facho de luz para serem vistas de longe.
  - Cada caixa dá 1 foguete. A reserva máxima é 2; com a reserva cheia, a caixa fica na pista.
- Sem aparada com ela na mão, como as outras armas de coldre.
- **Barra de armas:** um losango cheio quando está carregada, vazio quando não; "+N" para a reserva; um traço que enche durante a recarga.

### 2.2 Foguete
- Anda a 75 m/s, **lento de propósito**, para dar para ver e desviar. Tem corpo, aletas, chama e rastro de fumaça.
- Explode no primeiro piloto ou moto que tocar, no chão, no parapeito ou a 260 m.
- Mira como a pistola: para onde se olha (mouse preso) ou no rival à frente.

### 2.3 Explosão: dano absurdo e todo mundo voa
- **Raio de 8 m.** No centro tira 55 do piloto e 70 da moto, caindo com a distância (no mínimo 15%).
- **Acerto em cheio vale ×1,3**: 71 no piloto e 91 na moto, quase sempre derruba.
- **Todos no raio voam:**
  - `BikeSim.blast(empurrão)` põe a moto no modo AIR (ADR-52), para longe do ponto e **para cima**.
  - O empurrão para o lado é reduzido em 65%, para a moto não sair da pista.
  - O pouso cobra o dano normal de pouso duro ou torto.
  - Quem morre na explosão é arremessado com ela (`fall_push`).
- **Quem atirou não se machuca.** Quem está no **boost é imortal** (ADR-48). Quem está na água não é afetado.
- **Onde a moto cai:**
  - No anel, uma moto jogada para dentro cai no meio-fio interno, torta. Se cair abaixo da pista, volta para ela.
  - Na Serra o miolo é a represa: perto da pista cai no meio-fio, mais longe cai na água.
- **Na tela:**
  - Bola de fogo, faíscas, clarão, estrondo e fumaça.
  - Tranco na câmera de quem estiver a menos de 35 m.
  - "PELOS ARES!" (acerto em cheio) ou "BOOM!", com os números de dano contando como seus.

### 2.4 Campanha e arena
- A bazuca é o prêmio da **luta 6 (VETERANOS)**. Como a pistola e o rastro já ocupam os coldres, aparece a tela **ARSENAL CHEIO** (ADR-54). É a primeira vez que o jogador precisa escolher.
- **Pelos códigos** (ADR-47), quando os coldres enchem, a arma mais nova entra no lugar da mais velha. CROMO e COROA chegam com rastro e bazuca.
- **Arena livre:** começa com bazuca e rastro.

## 3. Alternativas descartadas
- **Foguete instantâneo como a bala:** com esse dano, seria injusto e sem graça. A lentidão é o equilíbrio.
- **Recarga sozinha, sem caixas:** contradiz o pedido. Achar munição faz o jogador mudar de rota na pista.
- **Caixas sempre, para todos:** poluiria a pista de quem não tem bazuca.
- **Empurrão lateral cheio:** as motos saíam do anel. O voo é para cima e para longe, não para fora.

## 4. Consequências
- Os rivais ainda não usam bazuca. Se usarem no futuro, o aviso de tiro (ADR-53) deve cobrir o foguete.
- Os testes estão em `tests/weapons/test_bazooka.gd`: um foguete, recarga só com reserva e na mão, reserva máxima, acerto e área, voo, quem atirou ileso, boost imortal, pouso de volta no anel, prêmio que enche os coldres e códigos.
