# ADR-59: Bazuca — explosão colorida e ampla, tremor, foguete mais rápido, modelo e animações

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-21 |
| **Relacionados** | ADR-39 (feedback de dano), ADR-55 (bazuca, revisado aqui), ADR-58 (acertar no celular) |

## 1. Contexto
Pedido do responsável pelo projeto: "A bazuca, quero uma explosão mais colorida, mais ampla, quero que as coisas tremam, e quero que o projétil seja mais rápido. Deixe a bazuca mais detalhada e melhore as animações."

Na checagem no navegador apareceram mais dois problemas:
- **A fumaça saía toda do mesmo tamanho.** O material em modo "billboard" ignora a escala de cada baforada. Faltava `billboard_keep_scale`.
- **Com o mouse, o foguete estourava a uns 14 m.** A câmera tem uma leve inclinação para baixo, então o centro da tela fica no chão a uns 14 m. O foguete ia para lá e explodia perto demais.

## 2. Decisão

### 2.1 Foguete
- **Velocidade de 75 para 140 m/s.**
- Corpo com faixas amarelas, anel de aço, nariz vermelho e aletas. Ele gira em voo.
- A chama atrás tremula, e um risco de luz de 3 m fica atrás dela.
- O rastro tem brasa (fogo somado) que esfria para uma fumaça lilás e engorda.
- **Mira com o mouse:**
  - Se houver um rival a até 10° do centro da tela, o foguete trava nele.
  - Se não, segue o olhar sem a inclinação de base da câmera, ou seja, voa reto na altura do horizonte.
  - Sem o mouse, a mira continua como antes (ADR-46).

### 2.2 Explosão (`rocket_fx.gd`), em camadas e no neon da arena
1. Clarão branco no centro.
2. **Bola de fogo de baforadas macias em quatro camadas:** núcleo branco, amarelo, laranja e a borda **magenta**, que dura mais e é a última a sumir.
3. **Onda de choque:** um anel **ciano** rente ao chão, que corre até 2,2 × o raio.
4. Faíscas douradas, ciano e rosa, mais brasas que sobem.
5. **Pedaços** em brasa e escuros que voam, giram, quicam e soltam fumaça.
6. Coluna de fumaça acesa de laranja por baixo, que escurece para roxo enquanto sobe.
7. Duas luzes: laranja forte e rosa mais longa. Dois estrondos, um normal e um grave.

- O **raio do dano** passa de 8 para **10 m**.
- As bolas de fogo são menores que o raio do dano, para não engolir a câmera inteira de perto.

### 2.3 As coisas tremem
- `bike.quake(força)` faz a câmera **sacudir pesado, em ondas, por cerca de 1 s**, com um tremido fino por cima, um soco no campo de visão e vibração no celular.
- Explosão a até **75 m** sacode a câmera. A força cai com o quadrado da distância.
- Ser jogado pela explosão sacode no máximo.
- O próprio disparo dá um tranco menor.

### 2.4 Modelo da bazuca
Ganha:
- luva de proteção perfurada;
- punho dianteiro;
- guarda do gatilho;
- rebites nas emendas;
- argolas de bandoleira;
- etiqueta de perigo;
- **luneta com lente vermelha acesa** virada para o olho;
- **painel com luz de estado**: verde = pronta, vermelha piscando = recarregando, apagada = sem foguete.

### 2.5 Animações
- **Disparo:** um clarão em estrela (três lâminas que giram) e um **coice próprio** (`_tube_kick`). O tubo sobe e recua de uma vez e assenta suave em cerca de 0,5 s.
- **Recarga:**
  1. O tubo desce para a esquerda.
  2. Um **foguete novo aparece, sobe até a boca e desliza para dentro**, entre 35% e 80% da recarga.
  3. O tubo dá um tranco quando o foguete encaixa e volta ao ombro.

### 2.6 Base comum
`src/fx/puff_cloud.gd` (`PuffCloud`) é uma nuvem de baforadas macias numa só MultiMesh, em modo fumaça ou fogo somado. A bazuca e o lança-chamas (ADR-60) usam essa base.

## 3. Consequências
- A explosão aparece de longe e muda a cena por um instante. Perto, sacode a câmera de verdade.
- O foguete mais rápido é mais difícil de desviar. O rastro ainda mostra de onde ele veio.
- Testes: `tests/weapons/test_bazooka.gd` (`test_faster_rocket_and_quake_falloff`).
