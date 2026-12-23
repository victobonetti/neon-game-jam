# ADR-103 — Universo Torcido: a pista que se sobrepõe e vira a gravidade

| Campo | Valor |
|---|---|
| **Status** | Aceito (chefe do ato em aberto) |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-50, ADR-67 (mapas), ADR-64 (tamanho da corrida) |

## 1. Contexto
O responsável pelo projeto pediu um mapa novo, com imagem de referência: uma pista linear entre prédios cyberpunk altos, com carros voadores, que passa por cima dela mesma e muda de gravidade no caminho. Visual de anime, entre Akira e Blade Runner.

## 2. Decisão
### 2.1 A fita
- `TorcidoTrack` é um circuito fechado de cerca de 940 m e 20 m de largura, gerado de pontos de controle por uma B-spline cúbica e guardado em amostras de 2 m. Usa a mesma interface `(s, x)` das outras pistas.
- **Trechos:** NORMAL (reta com um vale), PAREDE (a curva sobe de lado), TETO (volta inteira de cabeça para baixo, 15 m acima da reta, de frente para ela), MERGULHO (meio looping para baixo) e SUBIDA (por baixo de tudo, de volta ao começo).
- **Folga:** mais de 8 m entre andares, com teste.

### 2.2 A gravidade
- "Para baixo" é o asfalto. A moto gruda na fita, e o que voa (moto, corpo, arma, caixa) cai no andar de onde saiu. A gravidade leva o voo junto na curva: só um empurrão de lado tira alguém da pista.
- **O que sobra da gravidade do mundo:** a descida embala, a subida segura e a parede puxa devagar para o lado de baixo.
- **Os andares seguram tiro, foguete e explosão.**
- **A câmera gira com a fita**, nas duas visões. Uma bússola no canto mostra onde está o chão do mundo, o trecho de agora e o próximo a 130 m. Setas vermelhas e pórticos avisam da virada.

### 2.3 O cenário
- Preto, carmim e roxo, com a lua vermelha. Torres com janelas desenhadas no shader (nítidas de perto), quatro outdoors de anime, letreiros, faixas de trânsito e carros voadores que acompanham a pista.
- São Paulo: Copan, Banespão, MASP e o mastro em X da Ponte Estaiada, com os cabos vermelhos.
- Um teste percorre a fita inteira e falha se qualquer peça da cidade atravessar a pista.

### 2.4 Na campanha
- É o 4º ato: a corrida passa de 12 para 16 lutas. Códigos novos: VERTIGEM, ABISMO, ECLIPSE e ZENITE. As 12 primeiras lutas de cada semente não mudam.
- **O chefe do ato fica em aberto**, para ser escolhido com o responsável pelo projeto. Até lá, a luta 16 repete o chefe do 1º ato com mais vida e mais dano.

## 3. Alternativas
- **Usar a física do motor:** mais cara no navegador e menos previsível no servidor. Rejeitada.
- **Gravidade do mundo fixa, com loopings por velocidade:** quem freasse no teto cairia, e a luta não caberia ali. Rejeitada.

## 4. Consequências
- No navegador, sem placa de vídeo, o quadro ficou mais rápido que o do Brejo (199 ms contra 239 ms na largada).
- O mapa entra no sorteio do online, o que precisa de um deploy do Render. O protocolo não muda.
- A câmera girando pode incomodar quem enjoa fácil. Falta testar com jogadores.
