# ADR-115 — O Antípoda: o chefe que vira a gravidade

| Campo | Valor |
|---|---|
| **Status** | Aceito (pilotagem e números revistos pelo ADR-131; gravidade e visual substituídos pelo ADR-169) |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-103 (o chefe do 4º ato estava em aberto), ADR-89 (cores do Machado do Vazio) |

## 1. Contexto
O responsável pelo projeto definiu o chefe do Universo Torcido: um robô enorme, grande demais para a moto dele, que inverte a gravidade e pula de uma pista para outra, com um machado de duas pontas parecido com o do vazio, mas azul. O nome não foi pedido: "antípoda" é quem vive do outro lado do mundo, com os pés virados para os seus.

## 2. Decisão
### 2.1 O robô
- Cerca de 3,6 m sentado, numa moto do tamanho das outras. Os joelhos sobram para os lados, os pés arrastam no chão soltando faíscas, a mão direita segura o guidão. Peças `LowPoly` com braços e pernas dobrados por `LimbIk` (`robot_model.gd`).
- Zonas de acerto proporcionais: em pé, a cabeça fica a mais de 3 m. Nenhum golpe o arranca da moto; vence quem zera o piloto ou a moto.

### 2.2 O machado
- O Machado do Vazio com uma lâmina de cada lado, azul e 1,7 vez maior. Os shaders do vazio ganharam a cor como parâmetro.
- Varre a frente inteira até 6 m. O preparo é de 0,6 s (o seu é 0,28 s). A aura segura o golpe inteiro.

### 2.3 A virada de gravidade
1. **Carga (1 s):** ele freia e o anel do peito acende.
2. **Voo (1,55 s):** a gravidade dele gira e ele cai em outro trecho da fita, à frente de quem joga. No asfalto aparece o alvo azul com um facho de luz; no ar, um rastro. O arco nunca atravessa um piso. Dá para acertá-lo no ar.
3. **Pouso:** solta uma onda no asfalto de 12 m. A aura segura; quem está no ar não sente.
4. **Preso (1,9 s):** dobrado sobre o machado, com a cabeça na altura das lanças. Leva 1,6 vez o dano.
- Ele alterna pousos perto (você chega com ele preso) e longe (ele se solta e recebe você com o machado).
- **Metade da vida:** salta com mais frequência e a onda vai a 34 m: é preciso aparar.

### 2.4 Na campanha
- É sempre a luta 16. Código: `ZENITE`. As lutas 1 a 15 de cada semente não mudam.
- Vida 250 (400 na luta 16), dano da luta 16 mantido (×1,25).
- Fica só na campanha: a Caçada online não o usa.

## 3. Alternativas
- **Pular só no ESPELHO,** a reta com o teto em frente: aconteceria poucas vezes por luta. Rejeitada: ele escolhe qualquer trecho com caminho livre.
- **Virar a gravidade de quem joga:** tira o controle e enjoa. Rejeitada.
- **Usar a explosão da bazuca no pouso:** joga a moto para o ar, e a aura não segurava. Rejeitada.

## 4. Consequências
- Em simulação de 2 minutos: 10 saltos na 1ª fase e 13 ou 14 na 2ª, metade ou mais de ponta-cabeça.
- `BikeSim.flip_up` guarda o "para cima" de quem está virando; fora do salto, nada muda para as outras motos.
- O equilíbrio foi medido com um piloto automático que não se defende. Falta ajustar com gente jogando.
