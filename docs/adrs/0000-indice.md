# Índice de Decisões Arquiteturais (ADRs)

| ADR | Decisão | Status |
|---|---|---|
| [001](0001-polars-in-memory.md) | Processamento in-memory com Polars para ingestão massiva | Aceito |
| [002](0002-parquet-storage.md) | Persistência física da Bronze em Parquet antes do Data Warehouse | Aceito |
| [003](0003-dlt-apis-complexas.md) | Extração de APIs complexas com dlt | Substituído (ADR-001 e ADR-015) |
| [004](0004-bronze-raw-normalized.md) | Divisão da Camada Bronze em Raw e Normalized | Aceito |
| [005](0005-adocao-padrao-registry.md) | Padrão Registry para orquestração da Camada Bronze | Aceito |
| [006](0006-postergacao-pdfs-vozes.md) | Postergação da extração de dados não estruturados (PDFs) | Aceito |
| [007](0007-padronizacao-camada-bronze.md) | Padronização e governança da Camada Bronze | Aceito |
| [008](0008-inferencia-schema-raw.md) | Desativação de inferência de schema na Bronze Raw | Aceito |
| [009](0009-estrategia-chave-universal-record-linkage.md) | Estratégia de chave universal (Record Linkage) | Aceito |
| [010](0010-bigquery-como-data-warehouse.md) | BigQuery como Data Warehouse das camadas Silver e Gold | Aceito |
| [011](0011-dbt-core-como-motor-de-transformacao.md) | dbt Core como motor de transformação | Aceito |
| [012](0012-dagster-como-orquestrador.md) | Dagster como orquestrador de pipelines | Aceito |
| [013](0013-sha256-salt-estrategia-lgpd.md) | SHA-256 + Salt como pseudonimização LGPD | Aceito |
| [014](0014-gcs-como-storage-camada-bronze.md) | Google Cloud Storage como storage da Bronze | Aceito |
| [015](0015-motor-ingestao-polars-requests.md) | Motor de ingestão próprio com Polars e Requests | Aceito |
| [016](0016-diferimento-fase-2-estabilizacao.md) | Diferimento da Fase 2 para execução paralela com a Fase 3 | Aceito |
| [017](0017-nao-aplicacao-teste-unicidade-stg_siape__ativos.md) | Não aplicação de teste de unicidade em `stg_siape__ativos` | Aceito |
| [018](0018-materializacao-ouro-e-finops.md) | Materialização da Camada Ouro e estratégia de custo (FinOps) | Aceito |