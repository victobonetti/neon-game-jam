# ADR-173 — Paredes de subir: aderência contínua e sinalização

| Campo | Valor |
|---|---|
| **Status** | Aceito como protótipo |
| **Data** | 2026-12-26 |
| **Revê** | ADR-172 (paredes de subir): a regra dos 100 km/h, o salto no freio e a sinalização |

## 1. Contexto
O responsável jogou o protótipo e reprovou: não havia indicação visual da parede, e quem saía dos 100 km/h "caía duro", sem sentido físico. Eram dois defeitos somados: um corte de velocidade, em vez de uma força, e o freio como salto, que atirava da parede quem só queria reduzir.

## 2. Decisão
- **Aderência de velódromo.** A curva aperta a moto contra a parede com v²/R e o pneu segura o resto: `ângulo = atan(v² / (45 m · g)) + 0,62 rad`. A 36 km/h ela se segura a 48°, a 72 a 78° e, de 90 em diante, em pé. O raio é menor que o das pistas para a mecânica caber no jogo.
- **Perder embalo.** Acima do ângulo que a velocidade segura, a moto desce até ele, em no máximo 5 m/s e com aceleração limitada. Nunca solta da parede por estar devagar.
- **Freio é só freio.** O salto saiu. Só uma explosão arranca alguém da parede, e o voo acompanha a curva até a pista.
- **Ver de longe.** Painel escuro com costelas de luz e borda rosa; faixa de setas no asfalto desde 60 m antes, nas duas pontas; placa com a seta que sobe.
- **Ver a regra.** As setas do painel acendem até a altura que a velocidade de agora segura.

- **Uma pista só por mapa (0.7.26).** `TrackOf.map(mapa)` é a única fonte, para a luta, a tela de carga e o servidor. Até a 0.7.25 a tela de carga montava o Anel sem paredes: a moto subia por cima da torcida e nada da sinalização aparecia. As fotos de teste abriam a luta direto e não mostravam o erro; agora passam pela tela de carga.
- **Nada na tela (0.7.26).** O marcador com a distância e os avisos em texto saíram a pedido do responsável: poluíam, e a parede desenhada basta.

## 3. Consequências
- Protocolo 30: a física da parede mudou.
- São três malhas por mapa, sem textura nova.
- Continua faltando teste com gente e no celular.
