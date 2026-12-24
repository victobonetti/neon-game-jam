# ADR-120 — Pilotagem nova, derrapagem que ataca e câmera firme

| Campo | Valor |
|---|---|
| **Status** | Aceito; virou padrão e as opções antigas saíram (ADR-123): a seção 3 não vale mais |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-84 (guidão), ADR-72 e ADR-74 (cavalo de pau), ADR-24 e ADR-49 (câmera) |

## 1. Contexto
Um amigo do responsável pelo projeto fez uma variação do jogo, a edição Véspera 0.2.3, com outra pilotagem. As três ideias abaixo vêm dela, reescritas aqui para valer no teclado, no controle, no celular e no online. O responsável pediu só a movimentação, e de um jeito que dê para desfazer. A oficina de peças fica para depois.

## 2. Decisão
- **Guidão ágil no lado oposto.** Virar para o outro lado responde a 15/s (era 2,9 a 6), e a moto deita junto. Passar de deitada à direita para deitada à esquerda cai de cerca de 0,4 s para 0,2 s. Entrar numa curva continua gradual, como pedido no ADR-84.
- **Derrapagem que ataca.** No primeiro segundo do cavalo de pau, quem joga encosta no rival com a moto atravessada e sai inteiro.
  - O rival perde de 12 a 24 na moto, conforme a velocidade do choque (ADR-118), além de velocidade e linha.
  - Entre 0,2 e 0,6 s é a DERRAPADA PERFEITA: dano × 1,5.
  - Uma vez por rival em cada derrapagem, a 9 m/s ou mais. Boost, caminhão e invulnerabilidade seguem as regras deles. Os bots não usam.
- **Câmera firme.** Acompanha 12% da inclinação por dentro (era 65%) e 6% por fora (era 25%), com 30% do balanço da cabeça. A moto deita; o horizonte fica.

**Não veio da Véspera:** rumo sem volta para a pista (pesa no celular e no Universo Torcido), freio dianteiro separado, ré, arsenal por pontos, chuva e a oficina.

## 3. Como voltar atrás
- **Cada pessoa:** em CONFIGURAÇÕES, PILOTAGEM (NOVA ou CLÁSSICA) e CÂMERA (FIRME ou INCLINA COM A MOTO). Vale na hora e fica guardado no aparelho.
- **Para todos:** trocar o padrão de `nimble` e `steady` em `ViewMode`.
- **De vez:** reverter o PR desta decisão, que não traz mais nada.

## 4. Consequências
- Online, o guidão e a câmera valem já. A derrapagem que ataca é do servidor: precisa do deploy manual no Render e vale para todos na sala, qualquer que seja a chave de cada um.
- Os números estão em `BikeStats` (`counter_*`) e `JoustRules` (`slide_*`).
