# ADR-29 — Câmera lenta acionada pelo jogador com energia; 3 rivais todos contra todos

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Revisa** | ADR-27 (câmera lenta automática), ADR-18 R-01 (só 3 comandos) |
| **Relacionados** | ADR-16, ADR-17, ADR-28 |

## 1. Contexto
O responsável pelo projeto pediu:
1. uma opção para **ligar a câmera lenta**, gastando uma **energia acumulada**, para acertar os inimigos;
2. **mais inimigos na arena**.

O ADR-16 já previa até 4 oponentes e o ADR-27 ligava a câmera lenta sozinha quando o capacete entrava na mira.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | O jogador liga e desliga a câmera lenta quando quiser | Must |
| R-02 | Funcional | A câmera lenta gasta uma energia que se ganha jogando bem | Must |
| R-03 | Não funcional | Energia legível sem texto (ADR-27) | Must |
| R-04 | Funcional | Mais de um rival por batalha, todos contra todos, último de pé (ADR-16) | Must |
| R-05 | Funcional | Rivais distinguíveis entre si | Should |
| R-06 | Restrição | Continuar jogável no celular com os dois polegares (ADR-28) | Must |

## 3. Opções consideradas
- **Energia só passiva (enche com o tempo):** simples, mas não premia jogar bem.
- **Energia só por golpe:** premia, mas o jogador pode nunca ter a primeira carga.
- **Golpes e aparadas enchem, com um ganho passivo pequeno (escolhida).**
- **Rivais só contra o jogador:** mais fácil, mas vira um enxame.
- **Todos contra todos (escolhida):** coliseu de verdade; o jogador pode aproveitar a briga dos outros.

## 4. Decisão
**Câmera lenta**
- Quarto comando, opcional: botão dourado de **ampulheta** acima do acelerar (celular), **Espaço** (teclado), **A** (gamepad). Um toque liga, outro desliga.
- O tempo do jogo vai a **×0,3**. A energia cheia dura ~3,3 s de tempo real (gasto de 0,3/s). Só liga com pelo menos 15%. Ao zerar, desliga sozinha.
- **Ganhos:** crítico no capacete +45%, peito +30%, moto/roda +15%, braço +12%, haste +3%; aparar +20%, aparada perfeita +40%; passivo +1%/s. Começa com 50%.
- **Leitura sem texto:** anel dourado em volta do botão, barra dourada no meio do painel da moto (entre a do piloto e a da moto) e borda dourada da tela enquanto a câmera lenta está ligada.
- A câmera lenta automática do ADR-27 sai. O **brilho dourado da lança** continua avisando que o capacete está na mira: é a hora de gastar.

**Vários rivais**
- **3 rivais** por padrão (`rival_count`, até 4 posições de largada no anel), todos contra todos. Vence o último de pé; o jogador caído encerra a batalha.
- Cada rival escolhe como alvo o piloto mais próximo vindo de frente; sem ninguém de frente, o mais próximo no anel. Não há preferência pelo jogador.
- Paletas: **Aoi** (branco, azul, dourado), **verde** (preto, verde, prata) e **roxa** (amarelo, roxo, branco).
- Um marcador (chevron) por rival vivo. Golpes entre rivais não piscam a tela do jogador.
- Rival eliminado some depois de 5 s.

## 5. Consequências
- **Positivas:** decisão de quando gastar a câmera lenta; acertar e aparar viram recompensa dupla; batalhas mais vivas.
- **Negativas:** um comando a mais; mais motos custam desempenho no celular.
- **Riscos:** câmera lenta forte demais ou rivais demais. **Mitigação:** números em `joust_rules.gd` (grupo "Câmera lenta do jogador") e `rival_count` em `joust_session.gd`.

## 6. Como verificar
`tests/joust/test_referee.gd`: escolha de alvo (de frente, ignorando caídos), energia mínima para ligar, ganho por golpe e aparada, último de pé. Smoke sem tela com jogador roteirizado: golpes entre rivais, energia subindo após crítico, fim da batalha. No navegador (Pixel 7 emulado): tocar a ampulheta liga a borda dourada e o anel esvazia.

## 7. Quando revisitar
No próximo playtest: duração da câmera lenta, ganhos de energia e número de rivais.

## 8. Revisões
- **2026-12-20 (ADR-35):** recarga passiva 35%/s em tempo real (antes 1%/s) e mínimo para ligar 8% (antes 15%).
- **2026-12-20 (ADR-37):** escala da câmera lenta ×0,15 (antes ×0,3); o braço do jogador anda em tempo real nela.
