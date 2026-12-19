# ADR-03 — Godot 4.8 estável com GDScript estaticamente tipado

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-04, ADR-08 |

## 1. Contexto
O legado usa Godot 4.x com GDScript sem tipos. O time já conhece Godot. Hoje (dezembro de 2026) a versão estável é a **4.8** (`4.8.stable.official.6b1d9928d`), e os testes do legado passam nela sem falhas.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Restrição | Exportar para Web (ADR-08) e desktop | Must |
| R-02 | Não funcional | Continuidade com o conhecimento do time e com o legado | Must |
| R-03 | Não funcional | Detectar erros de tipo cedo e ter autocompletar confiável | Should |
| R-04 | Não funcional | Build reproduzível: versão da engine fixa em CI | Must |

## 3. Opções consideradas
- **GDScript tipado:** nativo, exporta para Web sem restrições, iteração rápida.
- **C# (.NET):** tipagem forte, mas **o export Web de projetos C# não é suportado de forma estável** no Godot 4, o que viola R-01.
- **GDExtension (C++/Rust):** desempenho, mas o export web single-thread (ADR-08) roda sem suporte a GDExtension, e o custo de build é alto. Pode entrar no futuro, pontualmente.

## 4. Decisão
**Godot 4.8 estável + GDScript com tipagem estática.**
- A versão fica fixa em `GODOT_VERSION` no workflow e em `config/features` do `project.godot`. Atualizar a engine exige um ADR.
- O aviso `untyped_declaration` fica ligado como *warning*, assim como `unsafe_property_access` e `unsafe_method_access`.
- Usar `class_name` só para tipos reutilizados. Não poluir o namespace global.

## 5. Consequências
- **Positivas:** export web garantido, erros detectados no editor.
- **Negativas:** desempenho menor que C++ em física intensiva. **Mitigação:** a física pesada fica com o Jolt (ADR-05), e o GDScript só orquestra.

## 6. Como verificar
- O CI usa exatamente `4.8-stable`.
- Um script novo sem tipos gera warning no editor (revisão de PR).

## 7. Quando revisitar
Num novo release estável do Godot com ganho relevante (por exemplo, renderer web mais avançado), ou num gargalo de CPU comprovado por profiling.
