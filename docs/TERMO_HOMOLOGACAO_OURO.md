# Termo de Homologação Técnica — Camada Ouro

**Projeto:** Data Lake — Plataforma de Análise de Pessoal da Administração Pública Federal  
**Contrato:** PNUD BRA/21/011 — MGI/SETE/SGP  
**Referência:** Edital 01/2026 — Pipeline Analítico e Base Final  
**Data:** 31/12/2026  
**Responsável Técnico:** Ediney Magalhães Junior  
**Status:** Homologada

---

## 1. Entrega

Base dimensional analítica de gestão de pessoas do governo federal, no dataset `ouro` do BigQuery:

- 8 dimensões e 8 fatos em modelo Kimball, materializados como tabelas (ADR-018);
- modelos dbt que constroem essa base a partir da Camada Prata;
- 116 testes de qualidade;
- documentação do modelo e das decisões de arquitetura.

Fontes: dados abertos do SIAPE (Portal da Transparência), DEPRO (Raio-X) e ENAP (Escola Virtual Gov).

## 2. Modelos homologados

### Dimensões

| Modelo | Chave |
|:--|:--|
| `dim_tempo` | `year`, `month` |
| `dim_servidor` | `id_servidor_portal` |
| `dim_orgao_siape` | `cod_org_lotacao` |
| `dim_tipo_vinculo` | `cod_tipo_vinculo` |
| `dim_orgao_depro` | `orgao_codigo_siorg` |
| `dim_pessoa_enap` | `codigo_pessoa` |
| `dim_curso_enap` | `cod_curso` |
| `dim_turma_enap` | `cod_turma` |

### Fatos

| Modelo | Grão | Linhas |
|:--|:--|--:|
| `fct_vinculo_ativos` | 8 colunas (`sk_vinculo`) | 96.563.830 |
| `fct_situacao_vinculo` | 7 colunas (`sk_situacao_vinculo`) | 76.314.587 |
| `fct_remuneracao` | servidor + ano + mês | 68.693.256 |
| `fct_enap_capacitacao` | pessoa + curso + turma + data da matrícula | 19.346.163 |
| `fct_afastamentos` | servidor + ano + mês + datas do afastamento | 9.069.323 |
| `fct_depro_aposentadorias` | 11 colunas | 257.547 |
| `fct_depro_cargos` | 6 colunas | 142.404 |
| `fct_depro_alocacao` | órgão + ano + mês | 10.937 |

Detalhamento em `MODELO_DIMENSIONAL_GOLD.md`.

## 3. Qualidade

116 testes dbt executados em 31/12/2026: 115 aprovados, 1 aviso e nenhum erro.

Cobertura: unicidade do grão, campos obrigatórios, integridade entre fatos e dimensões, domínio de valores e coerência entre datas.

Aviso: 3 matrículas da ENAP com `dt_fim` anterior a `dt_inicio`.

## 4. Cobertura temporal

| Fato | Período | Meses sem dados |
|:--|:--|--:|
| `fct_situacao_vinculo` | 2015-01 a 2025-12 | 0 |
| `fct_vinculo_ativos` | 2015-01 a 2025-12 | 1 |
| `fct_remuneracao` | 2015-01 a 2025-12 | 1 |
| `fct_afastamentos` | 2015-04 a 2025-12 | 2 |
| `fct_enap_capacitacao` | 2015-02 a 2025-12 | 5 |
| `fct_depro_alocacao` | 2020-02 a 2026-02 | 13 |
| `fct_depro_cargos` | 2024-02 a 2026-02 | 13 |
| `fct_depro_aposentadorias` | 2024-02 a 2026-02 | 13 |

Nas bases DEPRO, a fonte não publicou os meses de 2024-06 a 2025-06. Análises de série temporal devem considerar os meses sem dados.

## 5. Orientações de uso

- Para acompanhar a pessoa ao longo do tempo, use `id_servidor_portal`, não `sk_vinculo`.
- O grupo sigiloso (`-11`) não é individualizável.
- Em `fct_remuneracao`, órgão e tipo de vínculo ficam nulos quando há mais de um vínculo no mês.
- `fct_situacao_vinculo` abrange 45 categorias de situação, não só aposentados.
- A ENAP não se cruza com SIAPE e DEPRO no nível do servidor (ADR-009) e não traz data de conclusão.
- Os dados da DEPRO são agregados por órgão, com códigos próprios, diferentes dos do SIAPE.
- `fct_depro_alocacao` soma as linhas paralelas da fonte.
- `fct_depro_aposentadorias` tem períodos sem cargo, grupo e plano de carreira.

## 6. Conclusão

A base dimensional da Camada Ouro está construída, testada e homologada, pronta para os estudos analíticos.