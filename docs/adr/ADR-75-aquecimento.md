# ADR-75: Aquecimento antes da luta

**Status:** Aceito

## Contexto

O jogo travava antes do primeiro impacto: o primeiro míssil, a primeira rajada, o primeiro golpe.
Medido na versão web, com um renderizador por software (os tempos servem para comparar, não são os
de um computador com placa de vídeo):

| Ação | Shaders compilados | Maior quadro |
|---|---|---|
| 1ª rajada da metralhadora | 19 | 856 ms |
| 1º míssil | 27 | 2564 ms |
| 2º míssil | 0 | 434 ms |
| 1º tiro de pistola | 5 | 876 ms |

O navegador só compila um shader quando ele aparece pela primeira vez, e o quadro espera. A luz do
clarão piora: um objeto tocado por uma luz pontual usa outra variante do shader, então o primeiro
clarão recompilava até o cenário. Além disso, os sons são sintetizados na primeira vez que tocam.

## Decisão

- **`FxWarmup`**: toda luta começa pausada atrás de uma capa curta ("LIGANDO OS MOTORES..."). Uma
  câmera própria desenha uma cópia de 5 cm de cada material da sessão, mesmo o das peças escondidas,
  e os efeitos de verdade (explosão, faíscas, sangue, queda, caixas, esfera, cápsulas), com e sem
  luz pontual, olhando para os quatro lados. Depois devolve a câmera e solta o jogo.
- Os materiais dos efeitos ficam guardados, um de cada tipo: sem uso, o motor descarta o shader.
- **`ShaderCache`**: shaders escritos no código são um só por texto. Antes, cada moto e cada luta
  criavam os seus, e o navegador compilava tudo de novo.
- **Sons** gerados um por quadro no menu; o que faltar sai atrás da capa.
- Sem tela (testes) não há aquecimento. Um teste confere que todo som tocado no código está na
  lista e que ninguém cria shader fora do `ShaderCache`.

Efeito novo com material diferente dos que já existem deve entrar em `FxWarmup._spawn_effects`.

## Também corrigido

- O primeiro traçante nascia com o material do laser (`pool == _lasers` compara o conteúdo, e as
  duas listas começam vazias).
- Começar por código numa luta avançada às vezes deixava o jogador sem uma das três armas.

## Consequências

- Mesma medição depois: nenhum shader compilado em nenhuma ação (1ª rajada 252 ms, 1º míssil
  337 ms, 1º tiro 229 ms, iguais aos seguintes), nem no primeiro combate da arena.
- A abertura da primeira luta compila 173 shaders em vez de 91 e demora mais. As seguintes quase
  não compilam nada.
- A espera existe do mesmo jeito, mas no carregamento da luta, onde não custa um golpe.
