# ADR-107 — Painel de vídeo: níveis de qualidade, tela cheia e FPS

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-83 e ADR-99 (qualidade que se ajusta sozinha) |

## 1. Contexto
O responsável pelo projeto relatou desempenho baixo num desktop sem placa de vídeo dedicada e com 8 GB de memória, e pediu opções de qualidade e de tela cheia. Medido: cada mapa tem poucos desenhos (24 a 29). O peso está nos pontos da tela (resolução, suavização, shaders do asfalto, das motos e do cenário) e, no anel, na torcida, quase metade dos triângulos.

## 2. Decisão
Painel **VÍDEO**, no canto do menu e durante o jogo. Vale na hora e fica guardado.

| Nível | Linhas de 3D em 1080p | Suavização | Efeitos |
|---|---|---|---|
| ALTA | 1080 | 4× | todos |
| MÉDIA | 756 | 2× | todos |
| BAIXA | 540 | 2× | modo leve, metade da torcida, visão até 420 m |
| MÍNIMA | 389 | não | modo leve, sem torcida nem enfeites, visão até 300 m |

- **AUTO** continua o padrão e ganhou dois degraus no fim, com o modo leve.
- **Modo leve:** um valor global dos shaders (`lite`) pula reflexos, texturas finas, relevo e hachura. Nenhum material novo, então trocar de nível não trava.
- **Tela cheia** por botão. No iPhone o botão não aparece, porque o navegador não permite.
- **Mostrar FPS** traz também o tempo da lógica do jogo e as linhas desenhadas.
- Se o navegador desenha sem a placa (SwiftShader e parecidos), o menu avisa.

## 3. Números
Tempo por quadro desenhado por software a 1280×720 (só serve para comparar os níveis entre si):

| Mapa | ALTA | BAIXA | MÍNIMA |
|---|---|---|---|
| Anel | 510 ms | 345 ms | 133 ms |
| Brejo | 671 ms | 346 ms | 151 ms |
| Torcido | 706 ms | 314 ms | 135 ms |

O anel foi medido antes de simplificar as malhas distantes.

## 4. Consequências
- Falta medir numa placa integrada de verdade.
- A MÍNIMA fica serrilhada, o que o ADR-83 evitava. É escolha de quem joga; o AUTO nunca chega a ela.
- Se o tempo "jogo" passar de 16 ms, o limite é o processador, e baixar a imagem não resolve.
