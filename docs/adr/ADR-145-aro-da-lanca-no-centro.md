# ADR-145 — O aro da lança fica no centro

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-34 (retículo da mira livre) |

## 1. Contexto
Um print mostrou um círculo solto no alto à esquerda, longe do pontinho do centro. O círculo marcava a ponta da lança o tempo todo. Com ela erguida, a ponta fica a uns 145 px do centro (tela de 640×360); com outra arma na mão, a lança nem aparece, mas o círculo continuava no mesmo lugar. Parecia uma mira torta. Com a lança baixada os dois coincidem (diferença de 1 px): o golpe sempre foi para o centro, só o desenho enganava.

## 2. Decisão
- O aro só aparece com a lança na mão.
- Com ela erguida, o aro espera no centro. Baixando, passa a seguir a ponta, para mostrar o cansaço e o ímã.
- Com arma de golpe na mão, o ponto do centro ganha contorno escuro, para aparecer sobre o asfalto claro.
