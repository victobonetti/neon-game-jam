# ADR-56: Celular — o polegar esquerdo pilota, o direito luta

| Campo | Valor |
|---|---|
| **Status** | Aceito (aceleração automática, botão de freio e dedo da mira revistos pelo ADR-130) |
| **Data** | 2026-12-21 |
| **Relacionados** | ADR-28 (controles na tela, revisado aqui), ADR-29 (câmera lenta), ADR-31 (mira da lança), ADR-34 (modo mouse), ADR-43 (aparar), ADR-46/54/55 (armas), ADR-53 (aviso de tiro) |

## 1. Contexto
Pedido do responsável pelo projeto: "Vamos melhorar a compatibilização com o mobile novamente. Pensemos juntos como melhorar a gameplay." Depois de ver a proposta, ele escolheu "Implementar proposta".

O que estava ruim no celular:
- O polegar direito precisava segurar o acelerador o tempo todo. Por isso não sobrava dedo para lutar.
- A lança baixava junto com o acelerador. Não havia estocada nem aparada.
- Não havia como trocar de arma (a troca era por tecla, roda ou 1/2/3).
- A câmera ficava presa à frente.
- Os textos e as barras eram pequenos numa tela de 6 polegadas.

## 2. Decisão

### 2.1 Modo celular (`mobile_mode.gd`)
- **Liga** em aparelho de toque, quando o navegador ou o sistema é Android ou iOS, ou no primeiro toque na tela.
- **Desliga** quando o jogador usa teclado ou gamepad, ou prende o mouse.
- Um notebook com tela de toque só entra no modo celular se alguém tocar na tela.

### 2.2 A moto acelera sozinha
- No modo celular, o acelerador fica sempre cheio.
- Um **freio pequeno** fica no canto de baixo à direita (duas barras ciano) e corta o acelerador enquanto está apertado.

### 2.3 Polegar esquerdo: pilotar (como no ADR-28)
- Volante flutuante: arrastar para os lados vira.
- Arrastar para cima ou para baixo escolhe a altura da lança (ADR-31).

### 2.4 Polegar direito: lutar, por gestos em qualquer lugar da metade direita
| Gesto | Lança na mão | Pistola / bazuca | Lança-chamas |
|---|---|---|---|
| **Toque** (menos de 0,2 s) | estocada | um tiro | um sopro |
| **Segurar** | lança baixada | (sem efeito extra) | fogo contínuo |
| **Deslizar para cima** (34 px, rápido) | aparar por 0,35 s | mirar (ADR-48) | — |

- Ao segurar, aparece um anel vermelho sob o dedo. Ao aparar, uma seta ciano sobe.
- Com a mão parada, fica uma dica discreta no lugar do polegar: um ponto e uma seta para cima. **Não há texto.**

### 2.5 Botões de arma
- A barra de armas (ADR-54) vira uma **coluna de botões grandes** na direita, acima da câmera lenta, com os nomes LANÇA, PISTOLA, FOGO e BAZUCA.
- Tocar num botão saca aquela arma.
- A barra continua mostrando munição, tanque e recarga.

### 2.6 Mira automática forte
- A pistola, a bazuca e o fogo já miravam sozinhos no peito do rival à frente quando o mouse não está preso (ADR-46).
- No celular, a lança recebe o **ímã forte desde a aproximação** (`magnet_decision`), não só na reta final.
- **Escolher capacete ou peito:** na câmera lenta, tocar no **capacete** do rival marca o capacete; tocar no **corpo** marca o peito.
  - A marca vale 4 s e soa um bipe de trava.
  - O toque vira marca, não estocada.
  - O polegar esquerdo, se estiver mirando, manda mais que a marca.

### 2.7 Câmera
- Sem olhar livre no toque.
- A câmera vira **um pouco sozinha** (60% do ângulo, no máximo 22°) para o rival que vem de frente, só quando ele está à frente e dentro da janela de aviso.
- Fora disso, a câmera volta para a frente.

### 2.8 Interface
- Os números de dano, o total, as barras sobre os rivais e os números de vida ficam **1,5× maiores e mais grossos**.
- A legenda de teclas some.
- O aviso de tiro (ADR-53) continua como está, porque já é grande.
- O aparelho vibra quando o jogador acerta ou é acertado. Explosões contam como acerto (já existia).

### 2.9 Desempenho
- No celular, a câmera vê até **420 m** em vez de 900 m. A névoa esconde o corte.
- O **público da arena cai pela metade**.

### 2.10 Não adotado
- **Mirar inclinando o aparelho:** atrapalha a direção e cansa. A inclinação segue só como opção de direção (ADR-28).

## 3. Consequências
- O celular joga sem segurar o acelerador e com as mesmas ações do PC: estocada, lança baixada, aparar, troca de arma e escolha de alvo.
- O ADR-28 continua valendo para o volante e para a câmera lenta. O pedal de acelerar sai.
- Testes: `tests/controls/test_touch_controls.gd` cobre:
  - a coluna da direita;
  - o acelerador automático e o freio;
  - toque, segurar e deslizar;
  - os botões de arma;
  - o controlador no modo celular;
  - a câmera que vira para o rival.
