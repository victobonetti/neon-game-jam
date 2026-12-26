# ADR-71 — Chefe raro: Tung Tung Tung Sahur de moto, com o bastão

| Campo | Valor |
|---|---|
| **Status** | Aceito (deixou de ser raro no ADR-169) |
| **Data** | 2026-12-22 |
| **Relacionados** | ADR-64 (roguelike), ADR-63 (espada de neon), ADR-68 (chefes por ato), ADR-69 (visual dos chefes) |

## 1. Contexto
Pedido do responsável pelo projeto: "Novo chefe (raro) TUNG TUNG SAHUR em uma moto. Ele se comporta igual um minion normal, mas com a skin do brainrot famoso. Ele usa seu bastao."

## 2. Decisão
### Quando aparece
- **Raro:** em 8% das corridas (`SAHUR_CHANCE`), toma o lugar do chefe do 1º ou do 2º ato. Nunca substitui o Blindado e não entra no sorteio normal dos chefes.
- O sorteio usa um gerador próprio, derivado da semente. A corrida que o tem continua com o mesmo código, e as outras corridas não mudam.
- **Código `SAHUR` (ou `SAHUR-N`)** leva direto a ele na luta 4. Na abertura o código mostrado passa a ser SAHUR-N.

### Como luta
- **Cérebro de lacaio:** lê pouco, finta pouco e erra a linha (os mesmos números do perfil `lacaio`). Tem a vida de um chefe fácil (170, vezes a escala da luta) e dano ×0,8.
- **O bastão** usa a mecânica da espada de neon (ADR-63): fica baixo à esquerda e desce num golpe vertical. Dá para aparar e o golpe corta balas. Ele bate em 90% das passadas.
- **Na metade da vida:** banner "TUNG TUNG TUNG!" e passa a acelerar sempre ao máximo (como os outros chefes).

### Visual e som
- **Corpo:** um **tronco de madeira** um pouco inclinado, com os anéis da madeira no topo e veios em volta.
- **Cara:** **olhos grandes arregalados** com pupila, **sobrancelhas grossas e bravas**, nariz e boca reta.
- **Braços e pernas de graveto.** A moto é marrom-escura com faixa vermelha.
- **O bastão (`BatModel`)** é um taco de madeira enorme, com cabo de fita, corpo que engorda até a ponta, anéis escuros e uma rachadura. Herda do `SwordModel`:
  - carregado, clareia e ganha um halo quente;
  - o golpe deixa um rastro claro;
  - raspando no chão, solta **lascas** em vez de faíscas.
- **Som `tung`:** três batidas ocas de madeira, sintetizadas como os outros sons (ADR-37). Toca na abertura, na metade da vida e em cada bastonada, acertando ou aparada.

## 3. Consequências
- É um respiro raro e engraçado no lugar de um chefe de verdade: fácil, mas o bastão pune quem não apara.
- O bastão é só visual. A regra é a da espada, então balanceamento e testes da espada valem para ele.
- O personagem é uma homenagem a um meme popular, feita do zero em low-poly. Nenhum asset dele foi copiado.
- Testes:
  - `tests/campaign/test_campaign_run.gd`: raridade, nunca no ato 3 e o código SAHUR;
  - `tests/characters/test_boss_looks.gd`: o tronco, o bastão e o som.
