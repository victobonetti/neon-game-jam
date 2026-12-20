# ADR-32 — Legenda de comandos no PC e chão menos espelhado

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-27 (nenhum texto na tela durante a justa), ADR-30 (força do reflexo do chão) |
| **Relacionados** | ADR-19, ADR-28, ADR-29, ADR-31 |

## 1. Contexto
O responsável pelo projeto jogou no PC e não descobriu como ligar a câmera lenta: pediu **dicas dos comandos na tela**. Pediu também um **chão menos reflexivo**.

No celular os comandos já estão desenhados na tela (ADR-28). No teclado e no gamepad não havia nada.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | No PC e no gamepad, mostrar as teclas de cada comando | Must |
| R-02 | Não funcional | Não poluir a tela durante a batalha | Must |
| R-03 | Funcional | Deixar claro quando vale ligar a câmera lenta | Should |
| R-04 | Restrição | Teclas mostradas iguais às do `project.godot` | Must |
| R-05 | Funcional | Chão molhado com menos espelho | Must |

## 3. Opções consideradas
- **Tela de controles no menu:** o jogador não lê antes de jogar. Rejeitada.
- **Só ícones, sem palavras:** fiel ao ADR-27, mas foi o que deixou a câmera lenta escondida. Rejeitada.
- **Legenda pequena no canto, forte no começo e depois esmaecida (escolhida).**

## 4. Decisão
**Legenda (`src/ui/control_hints.gd`)**
- Canto inferior esquerdo, só na justa. Cada linha tem a tecla desenhada e uma palavra curta: acelerar · baixar lança, frear · aura, virar, mira capacete/moto, câmera lenta.
- As teclas vêm do InputMap. Com o gamepad em uso, mostra RT, LT, analógicos e A.
- Fica forte nos primeiros 12 s e depois esmaece para 40%.
- A tecla da câmera lenta fica **dourada** quando há energia para ligar e **pisca** quando o capacete está na mira (o mesmo aviso do brilho da lança).
- Some ao primeiro toque na tela (no celular os botões já explicam).
- É a única exceção ao "nenhum texto" do ADR-27: legenda de comandos, não aviso de jogo. Golpes, dano e zonas continuam sem texto.
- As setas são desenhadas como triângulos, porque a fonte da build web não tem esses glifos.

**Chão (`wet_asphalt.gdshader`)**
- Força do reflexo de 0,8 para 0,35.
- Asfalto fora das poças reflete 15% (antes 35%).
- Fresnel limitado a 0,6 no ângulo rasante (antes 1,0), que gerava as faixas fortes perto da moto.
- As poças escurecem menos o asfalto (15%, antes 35%).

## 5. Consequências
- **Positivas:** o jogador de PC descobre todos os comandos, e a hora da câmera lenta é ensinada pela própria tecla.
- **Negativas:** há texto na tela da justa no PC.
- **Riscos:** a legenda incomodar. **Mitigação:** ela esmaece; os números estão no topo do arquivo.

## 6. Como verificar
`tests/ui/test_control_hints.gd`: rótulos de teclado e gamepad vêm do InputMap; toda linha tem tecla. No navegador (1280×720): a legenda aparece no canto e o chão mostra só um brilho leve.

## 7. Quando revisitar
No próximo playtest: se a legenda deve sumir de vez depois que o jogador usa cada comando.
