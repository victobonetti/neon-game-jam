# Playtest — 2026-12-19 — M1, spike de inclinação

| Campo | Valor |
|---|---|
| Build | https://victobonetti.github.io/neon-game-jam/ → botão **TESTE DE INCLINAÇÃO (M1)** |
| Objetivo | Descobrir se o jogo publicado consegue ler a inclinação do celular (risco nº 1 do ADR-18) |

## Como testar (em cada celular)
1. Abra o link **com o celular deitado (paisagem)** e toque em **TESTE DE INCLINAÇÃO (M1)**.
2. **iPhone:** toque uma vez em qualquer lugar e aceite o pedido de acesso a "Movimento e orientação", se aparecer.
3. Segure como um volante e gire para os lados. A barra amarela e o retângulo vermelho devem acompanhar.
4. Se girar para a direita mover para a esquerda, toque em **INVERTER**. Segure numa posição confortável e toque em **CALIBRAR**.
5. Encoste os dois polegares nas áreas FREAR e ACELERAR **ao mesmo tempo**, enquanto inclina.
6. Tire um print da tela.

## Resultados (preencher)
| Pergunta | Android (modelo / navegador) | iPhone (modelo / navegador) |
|---|---|---|
| "fonte usada" mostrada | | |
| `Godot get_gravity` muda ao inclinar? | | |
| `navegador devicemotion` muda ao inclinar? | | |
| Permissão iOS (texto mostrado) | n/a | |
| Precisou de INVERTER? | | |
| Direção responde rápido e sem tremer? | | |
| Dois toques simultâneos funcionam? | | |
| fps aproximado | | |
| Confortável? Comentários | | |

## Verificação prévia (emulador, 2026-12-19)
Chromium emulando um Pixel 7 em paisagem, com eventos sintéticos:
- a leitura pelo navegador (`devicemotion`) recebe os eventos e move a direção;
- dois toques simultâneos são reconhecidos;
- a leitura nativa do Godot ficou zerada, o que **não conclui nada** porque o emulador não tem sensor real;
- o pedido de permissão do iOS não pôde ser testado.

## Conclusão
*(pendente: registrar no ADR-18 qual fonte usar e se a direção por toque vira o padrão)*
