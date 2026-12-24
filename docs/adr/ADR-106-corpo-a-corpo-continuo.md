# ADR-106 — Corpo a corpo contínuo e lança que quebra menos

| Campo | Valor |
|---|---|
| **Status** | Aceito (giro com limite de voltas pelo ADR-124) |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-63, ADR-89, ADR-94 (golpes), ADR-98 (perseguição), ADR-102 (bastonete se refaz) |

## 1. Contexto
O responsável pelo projeto achou o corpo a corpo em grande desvantagem frente às armas de fogo, por exigir o tempo exato, e a lança quebrando demais. Os números confirmam: num encontro de frente o rival cruza o alcance em cerca de 0,1 s, e o corte valia 0,2 s de um ciclo de 1 s. A lança quebrava em todo golpe no peito ou no capacete e ficava 10 s fora.

## 2. Decisão
**Espada, bastão e machado: segurar o ataque gira sem parar.**
- A lâmina dá a volta pela esquerda; o machado varre de um lado ao outro. Fere quem estiver no alcance, uma vez por volta.
- Uma volta: espada 0,5 s, bastão 0,65 s, machado 0,8 s. Dano ×0,7, o de um golpe sem carga.
- O toque continua a dar um golpe só, com a carga (até ×1,3).
- O preço: girando não se apara nem se carrega. Pedir para aparar solta o giro. A aura do rival trava quem gira, como antes.
- A lâmina só corta balas quando passa pela frente (cerca de 40% da volta).

**Lança de quem joga**
- Aguenta um golpe no peito e quebra no segundo. No capacete quebra na hora.
- Refaz-se em 4 s (eram 10); com HASTE RESERVA, em 1,5 s (eram 3).
- Aguenta 3,2 s nivelada antes de pesar (eram 1,6), e espeta quem vai no mesmo sentido a cada 0,9 s (eram 1,4).
- A dos rivais da campanha continua a quebrar no primeiro golpe e a demorar 10 s.

## 3. Números
Simulação de 1500 passadas de frente a 60 m/s, com erro de tempo de 0,15 s no clique:

| Arma | Toque carregado: acerta / dano médio | Segurando: acerta / dano médio |
|---|---|---|
| Espada | 63% / 42 | 100% / 34 |
| Bastão | 65% / 50 | 100% / 41 |
| Machado | 64% / 50 | 100% / 44 |

Segurar é o caminho seguro; acertar o tempo ainda rende mais.

## 4. Consequências
- Online precisa de um deploy do Render. Com o servidor antigo, segurar repete golpes separados e a lança demora 10 s, como antes.
- Os números ficam em `WeaponStats.TABLE` e `JoustRules`, para ajustar depois de jogar.
