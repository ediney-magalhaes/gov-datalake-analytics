# ADR 0018: Materialização da Camada Ouro e estratégia de custo (FinOps)

**Data:** 31 de Dezembro de 2026

**Status:** Aceito

**Decisores:** Ediney Magalhães

## Contexto
A Sprint 4.9 precisava decidir como materializar a Camada Ouro e se os marts seriam particionados ou clusterizados. O projeto usa uma conta de faturamento ativa e, apesar da premissa de custo zero, dezembro de 2026 teve cobrança de R$ 4,65, toda de armazenamento:

| Item | Uso no mês | Custo |
|---|---|---|
| BigQuery, armazenamento *long term* | 50,32 GiB-mês | R$ 2,63 |
| Cloud Storage Standard | 17,12 GiB-mês | R$ 1,58 |
| Cloud Storage Coldline | 16,79 GiB-mês | R$ 0,44 |
| BigQuery, armazenamento ativo | 3,55 GiB-mês | R$ 0,00 |
| BigQuery, consultas | 0,06 TiB | R$ 0,00 |

Medição em 31/12/2026: os oito fatos somavam 56,13 GiB, e três deles (`fct_vinculo_ativos`, `fct_situacao_vinculo` e `fct_remuneracao`) concentravam 93% desse total.

## Decisão

**1. Fatos permanecem como tabelas nativas (`table`).**

**2. Dimensões passam de `view` para `table`.** Como `view`, cada leitura recalculava a dimensão sobre a staging (a construção de `dim_servidor` processa 15,7 GiB). As oito dimensões somam 0,51 GiB, com custo estimado de no máximo R$ 0,05 por mês.

**3. Nenhum particionamento ou clustering por enquanto.** As consultas dos estudos e o layout do painel ainda não existem. Partições mensais do maior fato teriam cerca de 0,2 GiB, bem abaixo da referência do Google (preferir clustering quando as partições ficam abaixo de cerca de 10 GB). Aplicar depois exige a mesma reconstrução das tabelas.

Quando rever:
- quando houver consultas dos estudos ou painel: avaliar clustering nas colunas de fato filtradas;
- quando a ingestão mensal for automatizada: avaliar carga incremental e particionamento.

**4. A regra de ciclo de vida do bucket é mantida.** Ela move os arquivos de `bronze_raw/` para Coldline desde o primeiro dia. No pipeline atual, só a normalização lê esses arquivos, e o preço por GiB da Standard é cerca de 5 vezes maior.

**5. As External Tables da Bronze passam a ser versionadas** em `scripts/sql/external_tables_bronze.sql`. Todas leem `bronze_normalized/`.

## Alternativas consideradas
- **Fatos como External Tables:** Rejeitada. Os dados passariam para o Cloud Storage, que já está acima da cota gratuita, e aumentariam o trabalho de controle.
- **Fatos como `view`:** Rejeitada, mantendo a decisão da Sprint 4.2. Cada consulta recalcularia o fato inteiro.
- **Cobrança do BigQuery por bytes físicos (comprimidos):** Não adotada. A taxa de compressão não foi medida.
- **Particionar e clusterizar tudo agora:** Rejeitada. Seria escolher colunas sem conhecer as consultas.

## Consequências
- O custo mensal continua acima de zero, concentrado em armazenamento.
- A premissa da ADR-010, de manter Silver e Gold dentro de 10 GB, não se confirmou: a Gold com histórico individual mensal ocupa mais que isso.
- Recriar um fato devolve a tabela à tarifa ativa, cerca do dobro, por 90 dias. Evitar `dbt run` desnecessário nos fatos.
- Se o custo incomodar depois da divulgação dos resultados, os fatos podem ser excluídos e recriados com o dbt, a partir da Bronze.
- Arquivos em Coldline têm taxa de leitura e permanência mínima de 90 dias. Reprocessar muitas partições antigas a partir de `bronze_raw/` tem custo.