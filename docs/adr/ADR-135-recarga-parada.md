# ADR-135 — Recarga automática depois de um tempo sem atirar

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-46 (pistola), ADR-91 (escopeta) |

## 1. Contexto
A arma só recarregava vazia. Dava para chegar ao cruzamento com uma bala sobrando e ficar 1,3 s sem atirar logo depois dela. O responsável pediu recarga automática após um tempo parado.

## 2. Decisão
- **Pistola e escopeta:** 2 s sem atirar e com o pente incompleto, recarregam sozinhas, no tempo de recarga de sempre.
- **Atirar cancela** essa recarga e o tiro sai na hora, com as balas que restavam. Pente vazio continua sem escapatória.
- A pistola completa também no coldre, como já recarregava. A escopeta só na mão: é um malabarismo.
- O DISPARO NO AR da escopeta continua só para quem esvaziou os canos.
- Vale na campanha e no online, com a mesma conta no servidor. Os rivais da campanha não mudam.

**Metralhadora fica de fora:** os pentes dela vêm das caixas da pista, e trocar um pela metade jogaria balas fora. Bazuca já recarrega sozinha.

## 3. Consequências
- Guardar a última bala para a melhoria ÚLTIMA BALA exige atirar em até 2 s.
- Até todos atualizarem, uma versão antiga contra o servidor novo pode perder um ou outro tiro.
