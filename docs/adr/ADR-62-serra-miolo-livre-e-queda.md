# ADR-62: Serra — miolo livre com fenda e cristas naturais; cair do mapa custa moto e devolve à pista

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-21 |
| **Revisa** | ADR-52 (salto da represa: o desvio e a represa saem), ADR-50 (centro da Serra) |
| **Relacionados** | ADR-21 (simulação da moto), ADR-48 (boost), ADR-55 (explosões), ADR-57 (celular) |

## 1. Contexto
Pedido do responsável pelo projeto: "A segunda pista não está legal. Aquela esteira que faz o player voar, etc... quero algo mais natural, poder livremente ir pra rampa, e quero mais orgânico. Cair do mapa causa dano pra moto, e teletransporta o player de volta. Coloque uma animação com partículas e um aviso na tela."

O desvio do ADR-52 funcionava como uma esteira:
- só entrava por uma faixa marcada, numa junção;
- seguia por um aterro reto com guarda-corpo;
- tinha velocidade travada em 32 m/s;
- jogava a moto numa rampa listrada.
Era previsível, mas não parecia um lugar. Parecia um trilho.

## 2. Decisão

### 2.1 O miolo é um platô de neve livre
- **A borda de dentro da pista é aberta.** Quem sai por ela, em qualquer ponto das retas e do grampo sul, entra no platô. Quem volta à borda volta para a pista.
- No platô a moto anda em coordenadas do mundo (`BikeSim.Mode.FIELD`, no lugar do `ROUTE`):
  - **o guidão vira o rumo sem limite e sem voltar sozinho**;
  - freio e direção toda giram quase no lugar.
- **A neve segura:** acima de 32 m/s a moto perde embalo (16 m/s²). Em troca, vira mais fechado que no asfalto (até 1,9 rad/s devagar e 1,05 no limite), senão não caberia uma curva no miolo.
- **O relevo é orgânico:** ondulações suaves que crescem nos primeiros 6 m a partir da borda da pista. Subir custa embalo e descer devolve, como na parede inclinada.
- **Voltar para a pista atravessado** custa embalo: o rumo é limitado ao da pista e a moto balança.
- **Mureta só onde precisa:** na boca da fenda (ninguém cai da pista no abismo sem querer) e no grampo norte, que é túnel e galeria.

### 2.2 A fenda e as cristas
- **Uma fenda corta o platô de través**, perpendicular às retas. Ela serpenteia e tem de 9 a 12 m de largura.
- **As duas margens sobem numa crista de neve:** 13 m de subida até 1,3 m de altura na boca, mais íngreme perto dela (cerca de 8°).
- Não há faixa nem junção: dá para subir a crista **em qualquer ponto**, vindo de qualquer lado.
- **De frente e a uns 22 m/s ou mais, cruza.** Devagar, ou atravessado, cai.
- A crista do outro lado serve de rampa de pouso: na descida, o pouso é macio. O dano do pouso conta a velocidade contra o piso, não a vertical.
- Lombadas que caem mais rápido que a gravidade também fazem a moto descolar.
- **Bateu na parede do outro lado** (mais de 0,6 m abaixo da boca): ricocheteia, a moto leva 10 de dano e cai na fenda.

### 2.3 Cair do mapa
- Abaixo de 7 m (na fenda, ou jogado por uma explosão para fora do parapeito), a moto **caiu do mapa** (`Mode.FALLEN`).
- **Dano: 25 na moto, nada no piloto.** O boost continua imortal (ADR-48).
- **1,3 s depois volta à pista** no **último ponto seguro**: onde estava na pista antes de sair, longe da borda, a 8 m/s e meio zonza.
- Por **1,6 s fica imune e piscando**: sem colisão, golpe, tiro, fogo ou explosão.
- Uma moto sem piloto (rival eliminado) não volta.

### 2.4 Animação e aviso
- **Na queda:** a moto se desfaz em pixels ciano e magenta que sobem do abismo, com um clarão rosa e um assobio descendo.
- **Na volta:** uma coluna de luz ciano desce do céu, um anel magenta se abre no chão e faíscas sobem, com um brilho sonoro subindo (`WarpFx`).
- **Na tela** (`FallWarning`):
  - **"QUEDA!"** pisca grande;
  - embaixo, **"MOTO −25"**;
  - uma barra enche até a volta, com "VOLTANDO À PISTA";
  - as bordas ficam escuras e rosadas, com estática;
  - na volta, um clarão ciano e "DE VOLTA".
  - **Antes de cair:** na margem, indo para a fenda e devagar demais para o salto, **"FENDA!"** pisca em âmbar com "acelere ou desvie".

### 2.5 Cenário
- Malha de neve que segue a margem.
- A crista tem listras azuladas de vento e uma crosta de gelo na boca. Há manchas de rocha e montinhos de neve.
- Paredes de rocha em degraus descem até um mar de nuvens rosa a 15 m. Cristais de gelo acesos em ciano e rosa nas paredes.
- Luzes âmbar marcam a boca em toda a fenda, e bandeirinhas marcam onde a crista começa.
- Saem a represa, o aterro, as rampas listradas, as placas "SALTO" e a casinha que ficava no miolo.

### 2.6 IA
- Chegando à fenda numa reta, o rival decide uma vez se salta, com a mesma chance do ADR-52.
- Quem salta sai pela borda de dentro entre 30 e 85 m antes e mira a fenda de frente, na mesma altura em x, acelerando tudo.
- Depois do salto, ou se não quer saltar, mira um ponto da pista 35 m à frente e volta para ela.

## 3. Alternativas descartadas
- **Manter o desvio e só suavizar:** continuaria sendo um trilho com entrada marcada.
- **Física de corpo rígido (RigidBody3D):** quebraria a simulação determinística (ADR-21) e os testes.
- **Fenda ao longo das retas:** o salto sairia de través ao sentido da pista, e com a velocidade da moto não caberia a curva para se alinhar.
- **Cair na água sem sair do mapa (como no ADR-52):** o pedido é queda com volta à pista; a fenda funda deixa claro o que aconteceu.

## 4. Consequências
- O miolo vira um lugar para correr, cortar caminho pelo grampo sul e saltar, sem marcação de faixa.
- O risco de cair é real, mas avisado ("FENDA!"), e custa moto, não a luta.
- Testes: `tests/tracks/test_serra_field.gd`.
