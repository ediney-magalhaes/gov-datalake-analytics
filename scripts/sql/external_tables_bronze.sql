-- External Tables da camada Bronze (BigQuery sobre Parquet no GCS).
-- Origem: coluna ddl de bronze.INFORMATION_SCHEMA.TABLES, extraida em 31/12/2026.
-- IF NOT EXISTS: rodar este script nunca sobrescreve uma tabela existente.
--
-- ENAP: o DDL gerado pelo BigQuery trazia a lista de colunas de particao vazia,
-- o que o proprio BigQuery rejeita. Sem as particoes, a tabela fica com 31 das
-- 33 colunas. year e month foram declaradas como nas demais (este ajuste final
-- nao foi reexecutado).

CREATE EXTERNAL TABLE IF NOT EXISTS `gov-datalake-analytics.bronze.siape_ativos`
WITH PARTITION COLUMNS (
  year INT64,
  month INT64
)
OPTIONS(
  format="PARQUET",
  hive_partition_uri_prefix="gs://gov-datalake-analytics-bronze/bronze_normalized/siape_ativos/",
  uris=["gs://gov-datalake-analytics-bronze/bronze_normalized/siape_ativos/*"]
);

CREATE EXTERNAL TABLE IF NOT EXISTS `gov-datalake-analytics.bronze.siape_aposentados`
WITH PARTITION COLUMNS (
  year INT64,
  month INT64
)
OPTIONS(
  format="PARQUET",
  hive_partition_uri_prefix="gs://gov-datalake-analytics-bronze/bronze_normalized/siape_aposentados/",
  uris=["gs://gov-datalake-analytics-bronze/bronze_normalized/siape_aposentados/*"]
);

CREATE EXTERNAL TABLE IF NOT EXISTS `gov-datalake-analytics.bronze.siape_afastamentos`
WITH PARTITION COLUMNS (
  year INT64,
  month INT64
)
OPTIONS(
  format="PARQUET",
  hive_partition_uri_prefix="gs://gov-datalake-analytics-bronze/bronze_normalized/siape_afastamentos/",
  uris=["gs://gov-datalake-analytics-bronze/bronze_normalized/siape_afastamentos/*"]
);

CREATE EXTERNAL TABLE IF NOT EXISTS `gov-datalake-analytics.bronze.siape_remuneracao`
WITH PARTITION COLUMNS (
  year INT64,
  month INT64
)
OPTIONS(
  format="PARQUET",
  hive_partition_uri_prefix="gs://gov-datalake-analytics-bronze/bronze_normalized/siape_remuneracao/",
  uris=["gs://gov-datalake-analytics-bronze/bronze_normalized/siape_remuneracao/*"]
);

CREATE EXTERNAL TABLE IF NOT EXISTS `gov-datalake-analytics.bronze.depro_alocacao`
WITH PARTITION COLUMNS (
  year INT64,
  month INT64
)
OPTIONS(
  format="PARQUET",
  hive_partition_uri_prefix="gs://gov-datalake-analytics-bronze/bronze_normalized/depro_alocacao/",
  uris=["gs://gov-datalake-analytics-bronze/bronze_normalized/depro_alocacao/*"]
);

CREATE EXTERNAL TABLE IF NOT EXISTS `gov-datalake-analytics.bronze.depro_aposentadorias`
WITH PARTITION COLUMNS (
  year INT64,
  month INT64
)
OPTIONS(
  format="PARQUET",
  hive_partition_uri_prefix="gs://gov-datalake-analytics-bronze/bronze_normalized/depro_aposentadorias/",
  uris=["gs://gov-datalake-analytics-bronze/bronze_normalized/depro_aposentadorias/*"]
);

CREATE EXTERNAL TABLE IF NOT EXISTS `gov-datalake-analytics.bronze.depro_cargos`
WITH PARTITION COLUMNS (
  year INT64,
  month INT64
)
OPTIONS(
  format="PARQUET",
  hive_partition_uri_prefix="gs://gov-datalake-analytics-bronze/bronze_normalized/depro_cargos/",
  uris=["gs://gov-datalake-analytics-bronze/bronze_normalized/depro_cargos/*"]
);

CREATE EXTERNAL TABLE IF NOT EXISTS `gov-datalake-analytics.bronze.enap_capacitacao`
WITH PARTITION COLUMNS (
  year INT64,
  month INT64
)
OPTIONS(
  enum_as_string=false,
  enable_list_inference=false,
  format="PARQUET",
  hive_partition_uri_prefix="gs://gov-datalake-analytics-bronze/bronze_normalized/enap_capacitacao/",
  uris=["gs://gov-datalake-analytics-bronze/bronze_normalized/enap_capacitacao/*"]
);