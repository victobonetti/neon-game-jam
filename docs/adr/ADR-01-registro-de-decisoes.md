# ADR-01 — Registrar toda decisão em ADRs com análise de requisitos

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-00 (modelo), docs/adr/README.md |

## 1. Contexto
O legado não tem documentação de decisões. Só existe um manual de controles (`LEIA-ME.txt`), e os motivos por trás de constantes, regras e arquitetura se perderam. O projeto definitivo vai envolver mais pessoas e mais tempo, e precisa de memória institucional.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Restrição | Toda decisão de projeto (técnica, de design ou de processo) fica registrada num documento numerado `ADR-XX` | Must |
| R-02 | Não funcional | Cada decisão explicita os requisitos que atende e as alternativas rejeitadas | Must |
| R-03 | Não funcional | O histórico é imutável: decisões mudam por substituição, não por reescrita | Must |
| R-04 | Não funcional | Os documentos ficam versionados junto do código e são legíveis no GitHub | Must |
| R-05 | Não funcional | O processo é leve o bastante para não travar a iteração | Should |

## 3. Opções consideradas
- **A. ADRs em Markdown no repositório:** versionados, revisáveis em PR e sem ferramenta externa.
- **B. Wiki do GitHub:** fica fora do fluxo de PR e não versiona junto com o código.
- **C. Documento único de design (GDD):** vira texto desatualizado e não mostra quando nem por que algo mudou.

## 4. Decisão
**Opção A.** Os ADRs ficam em `docs/adr/`, com o nome `ADR-XX-titulo-em-kebab-case.md` e numeração sequencial de dois dígitos (três quando passar de 99). Todos seguem o modelo `ADR-00-modelo.md`, que inclui obrigatoriamente a seção **Análise de requisitos**.

Regras:
1. Um ADR por decisão. Decisões pequenas e correlatas podem ser agrupadas se compartilham contexto.
2. Estados: `Proposto` → `Aceito` → (`Substituído por ADR-YY` | `Obsoleto`).
3. Um ADR `Aceito` não é reescrito no mérito. Correções de texto são permitidas; mudar a decisão exige um novo ADR que o substitui.
4. Todo PR que introduz uma decisão nova inclui o ADR correspondente.
5. O índice em `docs/adr/README.md` é atualizado no mesmo PR.
6. Decisões de *game design* também entram (regras de combate, controles, progressão), não só arquitetura.

## 5. Consequências
- **Positivas:** rastreabilidade, onboarding rápido, discussão concentrada no PR.
- **Negativas:** custo de escrita em cada decisão.
- **Risco:** ADRs "proforma", vazios. **Mitigação:** a revisão de PR checa as seções 2 a 4.

## 6. Como verificar
- Todo arquivo em `docs/adr/` (exceto README e modelo) segue o padrão de nome e contém as seções do modelo.
- Nenhum PR muda configuração de projeto, arquitetura ou regras de jogo sem citar um ADR.

## 7. Quando revisitar
Se o volume de ADRs passar a atrapalhar a velocidade do time.
