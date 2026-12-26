# ADR-165 — Sandbox em qualquer mapa

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-26 |
| **Estende** | ADR-150 (sandbox), ADR-153 (bonecos), ADR-164 (LINHA ZERO) |

## 1. Contexto
O botão MAPA do sandbox só alternava entre o treino e a LINHA ZERO. O responsável pediu para escolher qualquer mapa por ele.

## 2. Decisão
- O botão abre uma tela com o treino e todos os mapas do jogo, nos mesmos quadros da sala online. O aceso é o atual.
- Escolher recarrega a cena no mapa novo, com os aprimoramentos ligados. O mapa escolhido vale até fechar o jogo.
- O sandbox parte da mesma base da corrida e do online (`map_session.gd`): pista, clima, faróis e trem são os de verdade. Um mapa novo em `CampaignRun.MAPS` aparece aqui sozinho.
- Os bonecos ficam nos mesmos lugares em todos os mapas, menos na LINHA ZERO, que é estreita. O vento e o gelo não mexem com eles. Quem parar fora da pista reaparece no lugar.

## 3. Consequências
- Cair do mapa na Serra ou no Universo Torcido não machuca: o jogador volta à pista, como na luta.
