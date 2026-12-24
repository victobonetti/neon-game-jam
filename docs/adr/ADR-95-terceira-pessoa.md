# ADR-95 — Terceira pessoa como opção

| Campo | Valor |
|---|---|
| **Status** | Aceito (a câmera de fora passou para o ombro: ADR-122; virou padrão: ADR-123) |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-24 (câmera somente em primeira pessoa) |
| **Relacionados** | ADR-48 (mirar), ADR-56 (celular), ADR-76 (online) |

## 1. Contexto
O jogo era só em primeira pessoa. O responsável pelo projeto pediu a terceira pessoa como **opção**, sem tirar a primeira.

## 2. Decisão
- **Troca a qualquer hora**, em todos os modos: **V**, clique no analógico direito ou o botão **VISÃO** no alto da tela (também no celular). A escolha fica guardada no aparelho. A primeira pessoa segue como padrão.
- **A mesma câmera** recua para trás e acima da moto. Assim a mira, a HUD e a lança continuam lendo um olho só. Olhar para os lados gira em volta da moto.
- **O tiro cruza o centro da tela** na distância do rival da frente, porque de fora a arma está abaixo da câmera.
- **Mirar (F) volta ao olho** enquanto o botão está seguro: as miras das armas são feitas para ele.
- **O piloto de fora** (`RiderOutside`) usa a escultura dos rivais, em vermelho; no online, na cor do lugar na sala. As armas na mão vêm de `HeldArms`, a mesma classe que veste os outros jogadores.
- **O painel da moto não aparece de fora.** Piloto, moto e foco vão para o pé da tela, e duas setas mostram rival fora da vista.
- **Na derrota**, o corpo voa e a câmera acompanha de longe, em vez de voar junto.

## 3. Consequências
- Quem não usa não paga: o modelo só é criado na primeira troca, o que pode dar um engasgo curto nesse instante.
- A câmera não desvia de paredes. Encostado num muro e olhando de lado, ela pode atravessá-lo.
- Nada muda nas regras nem no que vai pela rede.
