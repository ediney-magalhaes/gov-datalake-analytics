# Data Lake Analytics GOV
### Plataforma de Análise de Pessoal da Administração Pública Federal

**Motivação:** PNUD BRA/21/011 — MGI/SETE/SGP  
**Responsável Técnico:** Ediney Magalhães Junior

---

## Visão Geral

Este projeto implementa uma **Plataforma de Dados Governamental** para consolidação, tratamento e análise da força de trabalho do Poder Executivo Federal, abrangendo quatro editais do PNUD em parceria com o MGI/SETE/SGP.

O pipeline ingere dados públicos do SIAPE, do DEPRO e da ENAP, aplica pseudonimização LGPD in-flight, grava Parquet particionado no Google Cloud Storage e modela tudo no BigQuery com dbt, na arquitetura Medallion (Bronze → Prata → Ouro).

**Camada Ouro hoje:** modelo dimensional Kimball com 8 dimensões e 8 fatos, cerca de 270 milhões de linhas nos fatos, cobrindo de 2015 a fevereiro de 2026.

A plataforma de dados não é o produto final — é a fundação que viabiliza os estudos analíticos e estatísticos exigidos pelos editais. Os dados tratados e modelados subsidiam diagnósticos, modelagem preditiva e recomendações estratégicas para a gestão de pessoas no Serviço Público Federal.

> Para contexto institucional, decisões arquiteturais e roadmap completo, consulte a pasta [`docs/`](docs/).

---

## Estudos e Produtos

O projeto é estruturado em quatro trilhas com dependência em cascata:

```mermaid
flowchart TD
    A["🏗️ Trilha A — Plataforma de Dados\nBronze → Prata → Ouro"]

    B["📊 Trilha B — Estudos Analíticos\nRemuneração e Trajetórias\nAnálise de Coorte · Modelagem Preditiva\nSéries Temporais · Análise de Redes"]

    C["📊 Trilha C — Estudos Analíticos\nCompetências e Diversidade\nMapeamento de Competências\nAnálise Interseccional · Perfil de Lideranças"]

    D["🎯 Trilha D — Supervisão e Integração\nValidação metodológica final\nEntrega consolidada MGI/SETE/PNUD"]

    A -->|"Gold disponível"| B
    A -->|"Gold disponível"| C
    B -->|"Estudos concluídos"| D
    C -->|"Estudos concluídos"| D
```

**Trilhas B e C** são paralelas e independentes entre si, mas complementares no resultado final. Ambas dependem da Camada Gold (Trilha A).  
**Trilha D** é ativada somente após a conclusão de B e C.

> Estado atual de cada trilha: [`docs/ROADMAP_ARQUITETURAL.md`](docs/ROADMAP_ARQUITETURAL.md)

---

## Arquitetura da Plataforma de Dados

```mermaid
flowchart TD
    A["🌐 Fontes Oficiais\nSIAPE · DEPRO · ENAP"]

    B["⚙️ Ingestão\nDagster: 8 assets, partições mensais\nPolars + Requests\nSHA-256 + Salt · LGPD in-flight"]

    C["🗄️ Bronze Raw\nGCS · Parquet · Coldline\nyear=YYYY/month=MM"]

    D["🗄️ Bronze Normalized\nGCS · Parquet\nsnake_case + metadados"]

    E["🔗 BigQuery · dataset bronze\n8 External Tables"]

    F["⚪ Prata · dataset prata\n8 views de staging\nTipagem · Deduplicação"]

    G["🥇 Ouro · dataset ouro\n8 dimensões + 8 fatos\nModelo Kimball"]

    H["📊 Estudos Analíticos (próxima etapa)\nCoorte · Modelagem Preditiva\nDiversidade · Competências"]

    A -->|"HTTP ZIP / TAR.GZ"| B
    B --> C
    C --> D
    D --> E
    E --> F
    F --> G
    G --> H
```

---

## Fontes de Dados

| Sistema | Descrição | Assets | Cobertura na Ouro | Status |
|:--------|:----------|:------:|:-----------------:|:------:|
| SIAPE | Servidores ativos, remuneração, aposentados, afastamentos | 4 | 2015-01 a 2025-12 | ✅ Bronze, Prata e Ouro |
| DEPRO | Alocação, cargos, aposentadorias previstas por órgão | 3 | 2020-02 a 2026-02 | ✅ Bronze, Prata e Ouro |
| ENAP | Matrículas e capacitação (Escola Virtual Gov) | 1 | 2015-02 a 2025-12 | ✅ Bronze, Prata e Ouro |
| PEP | Painel Estatístico de Pessoal (o Observatório de Pessoal é o portal) | — | — | ⏳ Previsto (Sprint 1.9) |
| Pesquisa Vozes | Clima organizacional | — | — | ⏳ Previsto |
| Base de Currículos | Perfil profissional dos servidores | — | — | ⏳ Previsto |

A ACT Lemann é insumo teórico dos estudos e está fora da ingestão.

> Detalhamento de schemas, URLs e regras de ingestão: [`docs/DICIONARIO_DE_DADOS_FONTES.md`](docs/DICIONARIO_DE_DADOS_FONTES.md)

---

## Camada Ouro

| Fato | Conteúdo | Linhas |
|:-----|:---------|------:|
| `fct_vinculo_ativos` | Vínculos ativos por mês | 96,6 milhões |
| `fct_situacao_vinculo` | Situação de vínculo (aposentados e pensionistas) | 76,3 milhões |
| `fct_remuneracao` | Remuneração mensal por servidor | 68,7 milhões |
| `fct_enap_capacitacao` | Matrículas em cursos | 19,3 milhões |
| `fct_afastamentos` | Afastamentos | 9,1 milhões |
| `fct_depro_aposentadorias` | Aposentadorias previstas por órgão | 258 mil |
| `fct_depro_cargos` | Cargos por órgão | 142 mil |
| `fct_depro_alocacao` | Alocação de servidores por órgão | 11 mil |

**Dimensões:** `dim_tempo`, `dim_servidor`, `dim_orgao_siape`, `dim_tipo_vinculo`, `dim_orgao_depro`, `dim_pessoa_enap`, `dim_curso_enap` e `dim_turma_enap`.

**Limitações conhecidas dos dados:**

- Há meses sem dados em 7 dos 8 fatos: as séries não são contínuas (detalhe no roadmap).
- A ENAP não se cruza com SIAPE e DEPRO no nível do servidor (ADR-009).
- Os dados abertos da ENAP não trazem data de conclusão dos cursos.
- As fontes do DEPRO são agregadas por órgão, sem identificador de servidor.

> Modelo completo: [`docs/MODELO_DIMENSIONAL_GOLD.md`](docs/MODELO_DIMENSIONAL_GOLD.md)

---

## Stack Tecnológica

| Camada | Tecnologia | Função |
|:-------|:-----------|:-------|
| Ingestão | Python, Polars, Requests | Extração e processamento in-memory |
| Segurança | hashlib (SHA-256 + Salt) | Pseudonimização LGPD in-flight |
| Orquestração | Dagster 1.13.2 | Partições mensais, backfill e monitoramento |
| Storage | Google Cloud Storage + gcsfs | Bronze em Parquet particionado |
| Transformação | dbt Core 1.12.0 + dbt_utils 1.3.0 | Prata, Ouro e testes de qualidade |
| Data Warehouse | BigQuery | Datasets `bronze`, `prata` e `ouro` |
| Configuração | python-dotenv | Variáveis de ambiente como contrato |

---

## Como Executar

### 1. Pré-requisitos

- Python 3.12+
- Miniconda ou venv
- Conta GCP com Service Account (`etl-robot`) com Storage Object Admin e acesso ao BigQuery

### 2. Configuração do Ambiente

```powershell
# Ativar ambiente virtual
.venv\Scripts\activate

# Instalar dependências
pip install -r requirements.txt
```

### 3. Variáveis de Ambiente

Crie um arquivo `.env` na raiz (não versionado), com um salt próprio e aleatório:

```env
HASH_SALT=sua_chave_de_anonimizacao
DESTINO_BRONZE=gs://seu-bucket
GOOGLE_APPLICATION_CREDENTIALS=caminho/para/service_account.json
CACHE_LOCAL=pasta/local/para/o/arquivo/da/enap
ENAP_URL_BASE_COMPLETA=url_do_tar_gz_da_enap
```

### 4. Subir o Dagster

```powershell
dagster dev
```

Acesse `http://localhost:3000` para visualizar os assets, disparar materializações e monitorar o backfill.

### 5. Criar as External Tables

Execute [`scripts/sql/external_tables_bronze.sql`](scripts/sql/external_tables_bronze.sql) no BigQuery, depois de criar o dataset `bronze` e carregar o bucket. Ajuste os nomes do projeto e do bucket para os seus.

### 6. Construir a Prata e a Ouro

Configure no `profiles.yml` do dbt um profile chamado `gov_datalake_analytics` e rode:

```powershell
cd gov_datalake_analytics
dbt deps
dbt build
```

O `dbt build` reconstrói os fatos inteiros. Veja na ADR-018 o efeito disso no custo de armazenamento.

---

## Estrutura do Repositório

```
/
├── dagster_pipelines/           # Orquestração: assets da Bronze
│   ├── assets/bronze/           # siape.py, depro.py, enap.py
│   ├── resources/               # motor_ingestao.py (Polars + Requests)
│   └── __init__.py              # Definitions: registro dos 8 assets
├── gov_datalake_analytics/      # Projeto dbt
│   ├── models/staging/          # Prata: 8 modelos
│   ├── models/marts/            # Ouro: dimensoes/ e fatos/
│   └── macros/
├── scripts/                     # Scripts auxiliares
│   └── sql/                     # DDL das External Tables
├── fase3_upgrade_ingestao/      # Ingestão por API (dlt), ainda não migrada para o Dagster
├── docs/                        # Documentação técnica e ADRs
├── .env.example
├── CONTRIBUTING.md
├── pyproject.toml
├── requirements.txt
└── README.md
```

---

## Documentação

| Documento | Descrição |
|:----------|:----------|
| [`ROADMAP_ARQUITETURAL.md`](docs/ROADMAP_ARQUITETURAL.md) | Estado atual do projeto: 4 trilhas, fases e sprints |
| [`MODELO_DIMENSIONAL_GOLD.md`](docs/MODELO_DIMENSIONAL_GOLD.md) | Fatos, dimensões, grãos e decisões de modelagem |
| [`PROPOSTA_ARQUITETURA_MAPEAMENTO.md`](docs/PROPOSTA_ARQUITETURA_MAPEAMENTO.md) | Proposta arquitetural inicial |
| [`DICIONARIO_DE_DADOS_FONTES.md`](docs/DICIONARIO_DE_DADOS_FONTES.md) | Schemas, URLs e regras de ingestão por fonte |
| [`RELATORIO_DIAGNOSTICO.md`](docs/RELATORIO_DIAGNOSTICO.md) | Diagnóstico das bases de origem |
| [`TERMO_HOMOLOGACAO_BRONZE.md`](docs/TERMO_HOMOLOGACAO_BRONZE.md) | Validação da Camada Bronze |
| [`TERMO_HOMOLOGACAO_PRATA.md`](docs/TERMO_HOMOLOGACAO_PRATA.md) | Validação da Camada Prata |
| [`docs/adrs/`](docs/adrs/) | Decisões arquiteturais (ADR-001 a 018) |

---

## Princípios Arquiteturais

- **Segurança First**: o CPF, que já chega mascarado do Portal da Transparência, é convertido em hash antes de qualquer persistência
- **Analytics as Code**: todo o fluxo versionado em Git com Conventional Commits
- **Idempotência**: partição já gravada é pulada, sem duplicidade no reprocessamento
- **FinOps**: Parquet particionado no GCS e Coldline para a Bronze Raw; particionamento e clustering no BigQuery adiados até haver consultas que os justifiquem (ADR-018)

> Decisões técnicas detalhadas nos ADRs em [`docs/adrs/`](docs/adrs/)