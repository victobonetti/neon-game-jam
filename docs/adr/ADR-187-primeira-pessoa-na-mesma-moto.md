# ADR-187 — A primeira pessoa mostra a própria moto

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-29 |
| **Altera** | ADR-186 (a parte da primeira pessoa), ADR-24, ADR-85 |

## 1. Contexto
Na ADR-186 a primeira pessoa ficou com uma frente de moto feita à parte, que imitava seis peças. Era sempre a vermelha: no online, quem pilotava a verde ou a roxa via outra moto ao trocar de visão. Chapa perdida num lado continuava no outro. O responsável pediu para levar a primeira pessoa para a mesma tecnologia.

## 2. Decisão
- **Uma moto só.** O piloto vê a `MechBike` inteira, com o seu chassi e as suas cores. Em cima dela só há o painel: vida, câmera lenta, avisos e ponteiros.
- **Uma conta só.** O `BikeRig` do jogador é dividido entre as duas visões, assim como a suspensão. A moto de fora só desenha. Trocar de visão no meio do turbo não muda nada.
- **Chapas caem à vista.** A peça se solta da moto que está na tela, também na primeira pessoa.
- **Peças pensadas para o olho do piloto.** No freio, as bochechas sobem e abrem como guelras, dos dois lados do para-brisa. Ao acelerar, as ombreiras recuam e mostram a brasa. Vale para todas as motos. O painel ficou menor e mais baixo para não as cobrir.
- **Pintura por cima.** Cada chassi ganhou uma textura vista do alto (leão, estrela, javali), que as duas visões mostram.
- **Mãos e lança.** Os punhos passaram para o guidão da moto; mangas e lança seguem a cor dela.

## 3. Alternativas consideradas
- **Continuar com a frente à parte e copiar mais peças:** seriam três frentes para desenhar, e as duas visões voltariam a se separar.
- **Usar a mesma moto com um nó só, mudando de lugar:** a de fora vira com o casco e a de dentro com a cabeça do piloto; duas cópias da mesma malha são mais simples e só uma é desenhada.

## 4. Consequências
- A lateral, o chão e a traseira da moto existem na primeira pessoa e aparecem quando a câmera olha para baixo.
- No PvP a moto do jogador é montada de novo ao entrar, com as cores do lugar na sala, durante o carregamento.
- `top_lion.png` saiu; o desenho do leão ficou em `tools/art/leao.png`, e a arte de cima sai de `tools/art/moto.py`.
