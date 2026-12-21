# ADR-53: Aviso de tiro grande na tela e esquiva lateral

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-21 |
| **Revisa** | ADR-46 (laser como único aviso), ADR-48 (tempo de aviso) |
| **Relacionados** | ADR-17 (aura), ADR-39/40 (retorno de combate) |

## 1. Contexto
Retorno do responsável pelo projeto: a mecânica de tiros recebidos não estava boa. Era difícil ver de onde vinha o tiro. O pedido foi "algo bem visual, como um alvo bem grande na câmera, pra eu entender que preciso desviar".

O que havia antes:
- O único aviso era um laser vermelho fino saindo da arma do rival. Em primeira pessoa, quando o atirador estava longe, atrás ou no canto da tela, o laser quase não aparecia.
- Desviar não adiantava. A mira do rival corrigia a cada quadro e a bala anda a 600 m/s, então a única resposta era aparar.

## 2. Decisão

### 2.1 Mira grande na tela (`src/ui/incoming_fire.gd`)
Enquanto um pistoleiro mira **em você**:
- **A mira se fecha.** Uma mira vermelha enorme, com quatro arcos girando, setas para dentro, cantos de "alvo travado" e cruz no centro, começa com quase a altura da tela e se fecha sobre você até o tiro. Ela gira e pisca cada vez mais rápido.
- **A borda pulsa.** A borda da tela fica vermelha, mais forte conforme o tiro se aproxima.
- **Trava.** Nos últimos **0,35 s** antes do tiro, a mira trava: fica cheia, pisca forte e soa um bipe duplo. É o momento de cortar de lado.
- **Esquiva visível.** Quando você sai da linha, a mira **escorrega para o lado** na tela. Quando o tiro já vai errar, ela fica **cinza** e apagada.
- **De onde vem.** Um **losango vermelho** marca o atirador na tela. Se ele estiver fora da tela ou atrás, uma **seta grande na borda** aponta para ele.
- **Som.** Bipes de radar aceleram até a trava.
- **Tempo real.** O aviso roda em tempo real e não fica lento na câmera lenta.
- Mira em outro piloto não gera aviso para você.

O laser vermelho continua no mundo, como antes.

### 2.2 Esquiva de verdade (`rival_bike.gd`)
- **Atraso lateral.** A mira do rival segue a sua **posição lateral com atraso** (`gun_track_lag` = 0,22 s). Na frente e atrás ela continua exata, porque a bala é rápida.
- **Trava.** Nos últimos `gun_lock_time` = 0,35 s, a lateral **trava** e o tiro sai nesse ponto.
- **Resultado:**
  - Quem anda reto leva o tiro.
  - Quem começa a cortar no aviso escapa com folga, cerca de 4 m.
  - Quem corta no instante da trava ainda escapa, por cerca de 0,65 m (medido a 35 m/s).
  - O corpo tem cerca de 0,45 m de meia-largura.
- **Fora da pista** (estrada da represa, no ar), a mira não tem atraso.
- Aparar com a aura (F) continua valendo, e a aparada perfeita devolve a bala.

### 2.3 Tempos
| Valor | Antes | Agora |
|---|---|---|
| `gun_telegraph` (mira antes do tiro) | 0,55 s | **0,8 s** |
| `gun_max_distance` | 95 m | **120 m** |
| Mira de frente | Abortava perto de 0,8 s do contato | Só **começa** se o tiro sai com folga. Mira começada vai até o tiro, salvo se o contato ficar a menos de 0,35 s |

O aviso quase nunca é falso: a mira que aparece termina em tiro, salvo se o rival perder o alvo, cair ou o contato ficar perto demais.

### 2.4 Dica da luta 5 (PÓLVORA)
A dica passa a ser "Mira vermelha fechando = tiro em você. Corte de lado ou apare."

## 3. Alternativas descartadas
- **Só engrossar o laser:** continua invisível quando o atirador está fora da tela.
- **Câmera lenta automática no tiro:** tira o controle e já existe a câmera lenta por energia (ADR-29).
- **Bala lenta e visível para desviar no olho:** contradiz o ADR-48/49, que pediu bala muito rápida.

## 4. Consequências
- Pistoleiros ficam previsíveis e justos: aviso claro, janela de reação e duas respostas (cortar ou aparar).
- Os rivais erram mais em quem muda de faixa, o que recompensa pilotar.
- Os testes estão em `tests/weapons/test_incoming_fire.gd`: reto leva; cortar no aviso ou na trava escapa; o aviso só lista quem mira em você.
