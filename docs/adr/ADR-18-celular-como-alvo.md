# ADR-18 — Jogável no celular: três comandos (acelerar, frear, direção)

| Campo | Valor |
|---|---|
| **Status** | Aceito (a direção pela inclinação foi removida: ADR-28 e ADR-121) |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-07, ADR-08, ADR-15, ADR-17 |

## 1. Contexto
O objetivo da simplificação é permitir que o jogo seja jogado **até no celular**. O responsável pelo projeto definiu o esquema: **um botão para frear, um para acelerar e a direção pela rotação do aparelho**. A filosofia é "manter simples e divertido". O build web (ADR-08) já roda em navegador de celular, e a estética PS1 (ADR-15) deixa a renderização leve.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Restrição | O jogo inteiro é jogável com **3 comandos:** acelerar, frear, direção | Must |
| R-02 | Funcional | No celular: dois botões de toque (acelerar e frear) e direção pelo acelerômetro/giroscópio | Must |
| R-03 | Funcional | Alternativa de direção por toque, para quem não quer inclinar o aparelho ou quando o navegador nega o sensor | Must |
| R-04 | Funcional | Teclado e gamepad mapeiam os mesmos 3 comandos (mais menus e pausa) | Must |
| R-05 | Não funcional | 60 fps (meta) ou 30 fps estáveis (mínimo) em celular médio, no navegador | Must |
| R-06 | Não funcional | Orientação paisagem; UI de toque legível em telas de 6" | Must |
| R-07 | Não funcional | Toda mecânica de combate é expressa pelos 3 comandos (ver ADR-17) | Must |

## 3. Opções consideradas
- **Direção por inclinação** (escolhida como padrão no celular): natural para moto e libera os polegares para acelerar e frear.
- **Direção por joystick virtual:** preciso, mas ocupa um polegar. Fica como alternativa (R-03).
- **Aceleração automática** (só frear e direção): ainda mais simples, mas perde o controle de ritmo, central para a Pressão (ADR-14). Pode virar opção de acessibilidade.

## 4. Decisão
- **Comandos de jogo:** `accelerate`, `brake`, `steer` (analógico, de −1 a 1). Mais nada durante a corrida.
- **Celular:** botão de acelerar à direita, botão de frear à esquerda, inclinação para dirigir (com sensibilidade e zona morta configuráveis e recalibração do "centro" ao iniciar). Alternativa: arrastar o polegar numa área de direção.
- **Desktop:** W/S/A/D ou setas; gamepad com gatilhos e analógico.
- O **ADR-07 fica restrito**: o InputMap final terá essas 3 ações de jogo mais as de interface. Remover as ações extras (`brake_rear`, `shift_up`, `shift_down`, `lance_attack`, `lance_parry`) depende da aceitação do ADR-17.

## 5. Consequências
- **Positivas:** alcance enorme (link aberto no celular), aprendizado imediato, design forçado à clareza.
- **Negativas:** profundidade tem que vir de posicionamento, ritmo e timing, não de comandos.
- **Riscos:**
  - **navegador gira junto (playtest 2026-12-19):** ao inclinar o aparelho para virar, o sistema troca a orientação e o navegador gira. **Mitigação:** no primeiro toque o jogo pede tela cheia e trava em paisagem (`screen.orientation.lock`), o que funciona no Chrome Android; no iOS não há trava pela web, então o jogador precisa desligar a rotação automática (ver docs/guias/deploy.md, seção do celular);
  - **sensores na web:** o iOS Safari exige permissão explícita (gesto do usuário) para movimento do aparelho, e o suporte do Godot web ao acelerômetro precisa ser validado. **Mitigação:** a alternativa por toque (R-03) e uma tela de permissão no início;
  - **desempenho no celular** single-thread. **Mitigação:** ADR-15 e o limite de 5 motos (ADR-16);
  - **calor e bateria:** limitar fps a 30 como opção.

## 6. Como verificar
- Build publicado jogável do início ao fim num celular Android e num iPhone, só com toque e inclinação.
- Nenhuma mecânica exige comando fora dos 3.

## 7. Quando revisitar
Se o playtest mostrar que 3 comandos não sustentam profundidade suficiente, ou se o sensor se mostrar inviável no navegador.

## 8. Revisões
- **2026-12-19 — sensibilidade da inclinação.** No playtest em celular a direção ficou sensível demais. O curso foi de 30° para **40°**, a zona morta de 2° para **3°**, entrou uma **curva de resposta** (expoente 1,7: metade do curso dá menos de um terço da direção, fina perto do centro) e um **filtro passa-baixa** de 10/s no sensor para tirar o tremor. Código em `tilt_steering.gd` (`response_curve`, `smooth`) e `tilt_reader.gd`; testes em `tests/controls/`.
- **2026-12-19 — iOS.** O giro veio invertido no iPhone: o Safari entrega o eixo com sinal oposto ao do Android. O padrão de `invert` segue a plataforma (iOS = invertido) e a escolha do INVERTER e a calibração ficam salvas no aparelho (`user://settings.cfg`). Na tela inicial do iOS havia uma barra preta no topo: o HTML exportado ganhou as meta tags de web app (`apple-mobile-web-app-capable`, barra de status `black-translucent`, `viewport-fit=cover`) em `export_presets.cfg` (`html/head_include`).
- **2026-12-19 — revisado pelo ADR-28.** A direção pela inclinação falhou no playtest em celular. O padrão passou a ser controles na tela (volante flutuante no polegar esquerdo, acelerar e frear no direito); a inclinação ficou como opção no botão DIREÇÃO.
- **2026-12-19 — quarto comando (ADR-29).** A pedido do responsável pelo projeto entrou um quarto comando, opcional: ligar a câmera lenta (botão dourado no celular, Espaço no teclado, A no gamepad). Os três comandos continuam bastando para jogar.
- **2026-12-20 (ADR-34):** o celular fica de lado por enquanto; o teste atual é o modo mouse no PC.
