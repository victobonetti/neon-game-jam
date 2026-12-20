# ADR-43 — Aparada com golpe da lança para cima e comando próprio

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-42 (relógio da aura), ADR-17 (aura no freio) |
| **Relacionados** | ADR-34, ADR-37 |

## 1. Contexto
O responsável pelo projeto pediu:
- uma animação da aparada feita com a lança, como se o piloto batesse para cima na lança do outro. O raio azul (aura) continua só como aviso visual;
- que a aparada deixe de acontecer automaticamente ao desacelerar.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Animação própria da lança na aparada, legível em primeira pessoa e nos rivais | Must |
| R-02 | Funcional | Frear não apara | Must |
| R-03 | Funcional | Aparar tem comando próprio no teclado, no mouse e no gamepad | Must |
| R-04 | Não funcional | A animação não muda o resultado do golpe | Must |

## 3. Decisão
- **Golpe de aparar:** ao acender, a lança dá um tapa para cima (+55°), para dentro, por cima da moto (28°), com um giro do punho (25°).
  - Sobe em 0,06 s, segura até 0,2 s com um pequeno tranco e volta até 0,5 s.
  - Vale para o jogador e para os rivais (`LanceState.parry_basis`). É só visual: os pontos de golpe da lança não mudam.
- **Som:** um sopro curto e agudo no aperto.
- **Comandos:** clique direito (mouse preso), **F** ou **LB** (ação `parry`). **Frear não apara mais.**
- **Relógio da aura do jogador:** passa a usar o do braço, isto é, tempo real também na câmera lenta (revisa o ADR-42). Com a câmera lenta a ×0,07, a aura no tempo do jogo duraria mais de 6 s reais e voltaria a ser uma aparada garantida. Na câmera lenta a janela continua curta, mas o contato chega devagar e fica fácil ver a hora certa.
- **Dicas na tela:** "frear" deixa de citar a aura; aparece a linha "aparar".

## 4. Consequências
- Frear e aparar viram decisões separadas: dá para frear em curva sem gastar a aparada.
- No celular, o botão de frear deixou de aparar e ainda não há botão de aparar (o celular está pausado, ADR-34).

## 5. Como verificar
- `tests/joust/test_lance_strike.gd::test_parry_swings_the_lance_up_and_back`
- `tests/test_project_config.gd`: `parry` tem tecla e gamepad.
- Jogar: F ou clique direito levanta a lança num tapa; segurar S não acende a aura.
