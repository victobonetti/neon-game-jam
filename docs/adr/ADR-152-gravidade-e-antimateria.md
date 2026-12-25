# ADR-152 — GRAVIDADE e ANTIMATÉRIA: a granada que puxa e a que destrói

| Campo | Valor |
|---|---|
| **Status** | Aceito (números revistos no ADR-154) |
| **Data** | 2026-12-25 |
| **Relacionados** | ADR-142 (granada de luz), ADR-149 (evolução só visual), ADR-151 (granada de aço) |

## 1. Contexto
O responsável quer que a granada possa chegar a "um buraco negro que suga e destrói outros players". A preocupação
dele é o balanceamento e a ordem das melhorias. A proposta de duas cartas foi aprovada.

## 2. Decisão
- **GRAVIDADE** (ouro): o estouro puxa os rivais perto dele uma vez. Não puxa chefe nem quem está no boost.
- **ANTIMATÉRIA** (prisma): só aparece para quem já tem duas cartas de granada. A 1ª granada de cada luta abre um buraco
  negro no lugar do clarão:
  - 1 s de aviso, com o ponto marcado no chão, e 3 s aberto;
  - arrasta quem estiver a até 24 m, inclusive quem jogou, e destrói quem chegar ao miolo (2,6 m);
  - o boost escapa. Chefes não são arrastados e perdem 50 + 50 uma vez; quem jogou perde 30 + 30 uma vez.
- Com as duas cartas, o alcance do buraco cresce 30%.
- A granada na mão fica violeta com um anel girando enquanto a de antimatéria está pronta. Nada avisa em texto.

## 3. Consequências
- Online: o servidor abre o buraco e decide quem cai; cada tela arrasta só a própria moto. `PvpWire.VERSION` = 20.
- Destruir na hora é forte: o freio é uma vez por luta, o aviso de 1 s, o boost e o risco para quem joga.
