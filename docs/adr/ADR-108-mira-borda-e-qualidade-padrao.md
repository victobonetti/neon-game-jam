# ADR-108 — Mira no centro, borda que não prende e qualidade BAIXA por padrão

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-86 (peso da arma), ADR-103 (física da fita torcida), ADR-107 (qualidade) |

## 1. Contexto
Três pontos do playtest: a mira das armas fora do centro com o botão direito; a moto que perdia o movimento na borda do Universo Torcido até o fim da curva; e o pedido de começar em qualidade baixa.

## 2. Causas e decisões
- **Mira.** A cabeça segue o tronco, que se mexe com a velocidade e a curva, mas a arma era alinhada com o olho sem esse desvio. Medido: 2° a 4° em reta e até 15° em curva. Mirando, o olho agora fica atrás da mira e a mola da arma quase não cede. O coice continua.
- **Borda.** O puxão lateral da fita encostava a moto no muro sem parar, e o atrito fixo de 10 m/s² vencia o acelerador fraco ou a moto desequilibrada. O puxão agora some nos últimos 3 m, e o atrito do muro (em todos os mapas) e a subida quase não seguram quem está devagar. Em alta, tudo freia como antes.
- **Qualidade.** Sem escolha guardada, o jogo abre em BAIXA. Quem já escolheu um nível fica com ele.

## 3. Conferência
- `test_sights.gd`: pistola, metralhadora e escopeta, em seis situações, a menos de 0,6° do centro (medido: 0,01°).
- `test_torcido.gd`: a fita inteira, nos dois sentidos e nas duas bordas, saindo a 2 m/s. O pior caso com meio acelerador foi de 6 m para 82 m em 6 s.

## 4. Consequências
- BAIXA é um nível fixo: não se ajusta sozinha. Para isso há o AUTO.
