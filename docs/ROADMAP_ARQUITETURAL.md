# Roadmap — Data Lake Analytics GOV
### Plataforma de Análise de Pessoal da Administração Pública Federal
**Motivação:** PNUD BRA/21/011 — MGI/SETE/SGP  
**Última atualização:** 31/12/2026

---

## 1. Visão Geral do Projeto

Este projeto implementa uma **Plataforma de Dados Governamental** para consolidação, tratamento e análise da força de trabalho do Poder Executivo Federal, abrangendo quatro editais promovidos pelo PNUD em parceria com o MGI.

**Arquitetura:** Medallion (Bronze → Silver → Gold), implementada em Google Cloud Platform (GCS + BigQuery), orquestrada pelo Dagster e transformada via dbt Core.

**Bases de dados:** ingeridas: SIAPE, DEPRO e ENAP. Previstas e ainda não ingeridas: PEP (o Observatório de Pessoal é o portal desse dado), Pesquisa Vozes e Base de Currículos. ACT Lemann é insumo teórico, fora da ingestão.

**Princípios norteadores:**
- Segurança First: pseudonimização LGPD (SHA-256 + Salt) aplicada in-flight
- Analytics as Code: todo o fluxo versionado em Git
- Idempotência: reprocessamento sem duplicidade
- FinOps: custo mínimo, com Parquet particionado (Hive) no GCS e Coldline para a Bronze Raw; particionamento e clustering no BigQuery avaliados e adiados (ADR-018)

> Para detalhamento arquitetural completo, consulte `PROPOSTA_ARQUITETURA_MAPEAMENTO.md`.

---

## 2. Estrutura de Trilhas

O projeto opera em quatro trilhas com dependência em cascata:

```
Trilha A — Plataforma de Dados (Edital 01)
    └── alimenta
Trilha B — Estudos Analíticos: Remuneração e Trajetórias (Edital 02)
Trilha C — Estudos Analíticos: Competências e Diversidade (Edital 04)
    └── B e C concluídas alimentam
Trilha D — Supervisão e Integração Final (Edital 03)
```

**Trilhas B e C** são paralelas e independentes entre si, mas complementares no resultado final. Ambas dependem da Gold (Trilha A).  
**Trilha D** é ativada somente após a conclusão de B e C.

---

## 3. Estado Atual

### 3.1 Visão Macro por Fase

| Fase | Trilha | Descrição | Status | Atualizado em |
|:-----|:-------|:----------|:------:|:-------------:|
| Fase 0 | A | Auditoria Arquitetural da Camada Bronze | ✅ Concluída | Mar/2026 |
| Fase 1 | A | Expansão da Camada Bronze | ✅ Concluída | Jul/2026 |
| Fase 2 | A | Estabilização da Ingestão | ⏸️ Diferida (ADR-016) | Jul/2026 |
| Fase 3 | A | Reconstrução da Camada Silver (dbt) | ✅ Concluída | Ago/2026 |
| Fase 4 | A | Reconstrução da Camada Gold (Data Marts) | 🔄 Em andamento (Sprint 4.9/10 concluída) | Dez/2026 |
| Fase 5 | A | Infraestrutura como Código e CI/CD | ⏳ Pendente | — |
| Fase 6 | A | Observabilidade e FinOps | ⏳ Pendente | — |
| Bloco 1 | B | Estudos: Remuneração e Trajetórias (Edital 02) | ⏳ Aguarda Gold | — |
| Bloco 2 | C | Estudos: Competências e Diversidade (Edital 04) | ⏳ Aguarda Gold | — |
| Bloco 3 | D | Supervisão e Integração Final (Edital 03) | ⏳ Aguarda B e C | — |

---

### 3.2 Detalhamento por Fase

---

#### TRILHA A — Plataforma de Dados (Edital 01)

---

##### ✅ Fase 0 — Auditoria Arquitetural da Camada Bronze
**Objetivo:** Garantir que a fundação suporte ingestão massiva de 10+ anos de histórico.

| Sprint | Entrega | Status |
|:-------|:--------|:------:|
| 0.1 | Divisão lógica Bronze Raw / Bronze Normalized | ✅ |
| 0.2 | Padronização de estrutura de pastas (Hive Partitioning) | ✅ |
| 0.3 | Motor de ingestão (Polars) com pseudonimização LGPD in-flight | ✅ |
| 0.4 | Metadados universais e naming conventions (snake_case, Regex) | ✅ |
| 0.5 | ADRs 009–014 registradas | ✅ |

---

##### ✅ Fase 1 — Expansão da Camada Bronze
**Objetivo:** Ingestão completa de todas as bases estruturantes com backfill histórico (2015–2026).

| Sprint | Entrega | Status |
|:-------|:--------|:------:|
| 1.1 | Assets Dagster: SIAPE (ativos, remuneração, aposentados, afastamentos) | ✅ |
| 1.2 | Assets Dagster: DEPRO (alocação, cargos, aposentadorias) | ✅ |
| 1.3 | Asset Dagster: ENAP (matrículas) com dupla descompactação TAR.GZ | ✅ |
| 1.4 | Particionamento mensal: 136 partições por asset (2015-01 a 2026-04) | ✅ |
| 1.5 | Integração GCS: motor de ingestão com destino configurável via `.env` | ✅ |
| 1.6 | Bucket `gov-datalake-analytics-bronze` provisionado (us-east1, Standard) | ✅ |
| 1.7 | Teste de escrita GCS validado: SIAPE Ativos jan/2025 (55MB raw + 55MB normalized) | ✅ |
| 1.8 | Backfill histórico completo — 8 assets × 136 partições | ✅ |
| 1.9 | Asset: PEP via Base dos Dados (BigQuery público) | ⏳ Pendente — não-bloqueante |
| 1.10 | Backfill histórico ENAP — cache local + `pl.scan_csv()` lazy + download manual (bloqueio anti-bot do servidor) | ✅ |
| 1.11 | Merge branch `feature/integracao-gcs` na main | ✅ |

**Bloqueios ativos:**
- Nenhum bloqueio técnico ativo na Fase 1.

**Nota de cobertura (31/12/2026):** as sprints 1.4 e 1.8 registram 136 partições (2015-01 a 2026-04). Os meses que de fato têm dados estão nos achados da Sprint 4.9.

**Nota de escopo (18/07/2026):** Investigação confirmou que "Observatório de Pessoal" e "PEP" são a mesma fonte (o Observatório é o portal, o PEP é o dado); consolidados em um único item. "ACT Lemann" foi identificado como produto analítico pronto (resultado de Acordo de Cooperação Técnica MGI + Fundação Lemann), sem estrutura tabular ou chave de cruzamento — reclassificado como insumo do Produto 2 (Fundamentação Teórico-Conceitual, Edital 04) e removido do escopo de ingestão Bronze.

---

##### ⏸️ Fase 2 — Estabilização da Ingestão (Diferida)
**Objetivo:** Confiabilidade operacional antes de promover dados para Silver.

Entregas previstas: validação de contract drift (mudanças de schema na origem), controle de volumetria, logs estruturados (JSON).

**Status:** Diferida para execução em paralelo com a Fase 3, conforme ADR-016. Bug de dual logging já corrigido em 26/04/2026 (consolidação do motor de ingestão em `resources/motor_ingestao.py` com logging centralizado) — item mantido nesta seção apenas por rastreabilidade histórica. Retomada condicionada a: nova execução do pipeline de ingestão, ou necessidade identificada ao final da Camada Gold.

**Dependência:** Fase 1 concluída.

---

##### ✅ Fase 3 — Reconstrução da Camada Silver (dbt Core)
**Objetivo:** Modelagem dimensional (Kimball) sobre a Camada Bronze homologada, aplicando a estratégia de chave definida na ADR-009.
 
| Sprint | Entrega | Status |
|:-------|:--------|:------:|
| 3.1 | Inicialização do projeto dbt Core — `profiles.yml` conectado ao BigQuery | ✅ Concluído |
| 3.2 | Primeira validação de conexão — `dbt debug` bem-sucedido | ✅ Concluído |
| 3.3 | Modelos de staging (`stg_`) — 8 assets (SIAPE ×4, DEPRO ×3, ENAP ×1), aplicando `id_servidor_portal` como chave de cruzamento (ADR-009). ENAP tratada como fato independente, sem linkage com SIAPE/DEPRO (ver correção da ADR-009 em 02/08/2026) | ✅ Concluído |
| 3.4 | Testes dbt de qualidade nos 8 modelos de staging: 48 testes (`not_null`, `dbt_utils.accepted_range`), mapeados coluna a coluna contra os estudos dos editais. Decisão de não aplicar teste de unicidade em `stg_siape__ativos` formalizada em ADR-017 (vínculos concomitantes legítimos). Bugfix aplicado em `stg_siape__remuneracao` (linha de rodapé de CSV) | ✅ Concluído (06/08/2026) |
| 3.5 | Modelagem dimensional Kimball concluída: 8 fatos e 7 dimensões definidos e documentados em `docs/MODELO_DIMENSIONAL_GOLD.md`. Fatos: Remuneração, Vínculo/Ativos, Situação de Vínculo (reaproveitamento de `stg_siape__aposentados`, 45 categorias), Afastamentos, Cargos DEPRO, Aposentadorias Previstas DEPRO, Alocação DEPRO, Capacitação ENAP. Três bugs técnicos descobertos e corrigidos durante a sprint: duplicação exata em `stg_siape__afastamentos` (fix `DISTINCT`), anomalia de grão em `stg_depro__alocacao` (agregação `SUM`), inconsistência de tipo `idade`/`carga_horaria` em `stg_enap__capacitacao` (132 partições Bronze reescritas). PEP mantido como fato independente, conforme já decidido | ✅ Concluído (07/08/2026) |
 
**Dependência:** Fase 1 concluída (✅), ADR-009 aceita (✅). Fase 2 diferida (ADR-016), não bloqueou o andamento da Fase 3.
 
**Bloqueios ativos:** Nenhum.
 
**Documentos gerados nesta fase:** `docs/MODELO_DIMENSIONAL_GOLD.md` (insumo direto para a Fase 4), `docs/TERMO_HOMOLOGACAO_PRATA.md` (reescrito com dados reais das Sprints 3.4/3.5), ADR-017.

---

##### 🔄 Fase 4 — Reconstrução da Camada Gold (Data Marts)
**Objetivo:** Modelos analíticos definitivos para consumo nos estudos e no Power BI, construídos a partir das decisões formalizadas em `docs/MODELO_DIMENSIONAL_GOLD.md`.
 
| Sprint | Entrega | Status |
|:-------|:--------|:------:|
| 4.1 | Dimensões compartilhadas: `dim_tempo`, `dim_servidor`, `dim_orgao_siape`, `dim_tipo_vinculo`, `dim_orgao_depro`, `dim_pessoa_enap`, `dim_curso_enap`. 7 dimensões construídas com SCD Tipo 1 nos atributos instáveis (identificados empiricamente, nao presumidos): `nome` (dim_servidor), `orgsup_lotacao` (dim_orgao_siape), praticamente todos os atributos de `dim_orgao_depro` (nenhum estável), `raca`/`uf_pessoa`/`municipio_pessoa`/`instituicao`/`poder`/`esfera` (dim_pessoa_enap), `nome_curso`/`conteudista`/`tematica` (dim_curso_enap). Configuração de schema por camada implementada (`macro generate_schema_name.sql` + `dbt_project.yml`, staging para `prata`, marts para `ouro`) | ✅ Concluído (08/08/2026) |
| 4.2 | Fato Remuneração (grão `id_servidor_portal + year + month`, sem chave surrogate) | ✅ Concluído (17/08/2026) |
| 4.3 | Fato Vínculo/Ativos (chave surrogate `sk_vinculo`, **8 colunas**, ADR-017 atualizado) | ✅ Concluído (21/08/2026) |
| 4.4 | Fato Situação de Vínculo (chave surrogate `sk_situacao_vinculo`, **7 colunas**, grão revalidado — não reaproveitou a chave de 8 colunas do ADR-017) | ✅ Concluído (21/08/2026) |
| 4.5 | Fato Afastamentos (grão de 5 colunas naturais, sem surrogate key — revalidado empiricamente) | ✅ Concluído (24/08/2026) |
| 4.6 | 3 Fatos DEPRO Alocação (grão `orgao + mês`, agregação `SUM`, achado de 7,97% de duplicidade de fonte), Cargos (grão de 6 colunas, exceção FUNAI/PECFUNAI), Aposentadorias Previstas (grão de 11 colunas, dois núcleos de classificação incompleta), nenhuma das 3 fontes possui `id_servidor_portal` (contradiz ADR-009, corrigido na revisão de 06/09/2026) | ✅ Concluído (06/09/2026) |
| 4.7 | Fato Capacitação ENAP (chave surrogate `sk_matricula`, 4 colunas: `codigo_pessoa + cod_curso + cod_turma + dt_matricula`; medida `carga_horaria`; 19.346.163 linhas) | ✅ Concluído (03/10/2026) |
| 4.8 | `dim_turma_enap` (1 linha por `cod_turma`, 40.635 turmas; `cod_curso`, `nome_turma`, `dt_inicio_inscricao`, `dt_fim_inscricao`; `select distinct` sobre `stg_enap__capacitacao`, 8/8 testes dbt) e `relationships` de `cod_turma` no `fct_enap_capacitacao` (15/15 testes dbt). Substitui a Ponte Capacitação × Mês, não construída em 27/12/2026 (`dt_fim` é janela individual do aluno, não data de conclusão; nenhum edital pede estoque mensal em ENAP; ver `MODELO_DIMENSIONAL_GOLD.md`, Seção 2.8) | ✅ Concluído (31/12/2026) |
| 4.9 | FinOps da Camada Ouro (ADR-018): fatos seguem como `table`, dimensões passam de `view` para `table`, sem particionamento ou clustering por ora; DDL das External Tables versionado; código legado removido | ✅ Concluído (31/12/2026) |
| 4.10 | Testes dbt nos marts da Gold, investigação dos meses sem dados e emissão do Termo de Homologação Ouro | ⏳ Pendente |

**Dependência:** Fase 3 concluída (✅, 07/08/2026).

**Bloqueios ativos:** Nenhum.

**Achados da Sprint 4.1, relevantes para as próximas sprints:** múltiplas suposições de estabilidade se mostraram falsas ao testar com população completa (nome de servidor pode mudar por casamento/retificação; nome/sigla de órgão DEPRO muda por reforma administrativa; `raca` em ENAP é resposta declarada por matrícula, não atributo fixo). Princípio reforçado para as sprints 4.2 em diante: nenhuma coluna descritiva deve ser tratada como estável em fato ou dimensão sem teste empírico prévio.
**Achados da Sprint 4.2, relevantes para as próximas sprints:** confirmada cobertura de 100% entre `stg_siape__remuneracao` e `stg_siape__ativos` na tríade `id_servidor_portal + year + month` (68.693.256 combinações, 0 órfãos) — decisão que permite enriquecimento via `LEFT JOIN` sem perda de linhas. Identificada e tratada a concomitência de vínculo (273.249 servidores, 26,8M linhas em `stg_siape__ativos`, fora do sentinela `-11`): quando um servidor tem mais de um vínculo ativo no mesmo mês, `cod_org_lotacao`/`cod_tipo_vinculo` ficam `NULL` em `fct_remuneracao`, preservando o fenômeno de mobilidade institucional que os Estudos 3 (Editais 02 e 04) investigam, em vez de atribuir um órgão arbitrário. Essa mesma concomitência é a origem estrutural do ADR-017, que a Sprint 4.3 vai formalizar como grão do Fato Vínculo/Ativos.
**Achados da Sprint 4.3, relevantes para as próximas sprints:** o ADR-017 original (6 colunas, Sprint 3.5) estava desatualizado, o schema real de `stg_siape__ativos` na Fase 4 é mais rico (43 colunas, incluindo blocos de cargo, função comissionada e exercício não mapeados em detalhe na Sprint 3.5). Validação incremental em população completa (nunca por amostra) revelou que `sk_vinculo` precisa de **8 colunas**, não 6: `id_servidor_portal, year, month, cod_org_lotacao, cod_tipo_vinculo, matricula, situacao_vinculo, cod_uorg_exercicio`. Processo de descoberta: 6 colunas → 242.588 grupos duplicados; +`matricula` → 324; +`situacao_vinculo` → 9 residuais (investigados individualmente, não descartados por amostra); +`cod_uorg_exercicio` → 0 grupos duplicados, confirmado em população completa. **Implicação analítica crítica para os Estudos B e C:** como `situacao_vinculo` e `cod_uorg_exercicio` compõem a chave, `sk_vinculo` muda quando a pessoa muda de situação/exercício, não é identificador estável de pessoa ao longo do tempo (só `id_servidor_portal` cumpre esse papel, exceto no subconjunto `-11`). Isso é intencional e útil para o Estudo 3 (mobilidade), mas é uma armadilha para quem for construir o Estudo 1 (trajetória/coorte) sem saber disso. `fct_vinculo_ativos` materializado com 96.563.830 linhas, validado como 100% da população de origem (excluído `-11`). Padrão de teste `relationships` composto (via coluna derivada `ano_mes` em `dim_tempo`) estabelecido como solução para FKs de chave composta, reaproveitável em qualquer fato futuro que precise validar integridade contra `dim_tempo`.
**Achados da Sprint 4.4, relevantes para as próximas sprints:** confirmado que nenhuma composição de chave é transferível entre fontes sem revalidação, mesmo quando o fenômeno (vínculos concomitantes) é o mesmo `stg_siape__aposentados` não possui `cod_uorg_exercicio`, tornando a chave de 8 colunas de Ativos inaplicável. Além disso, a coluna dominante na resolução do resíduo se inverteu entre as duas fontes: `situacao_vinculo` era dominante em Ativos (-97,2% do resíduo), enquanto `cod_tipo_vinculo` foi dominante em Aposentados (-87,4%), reforça que nenhuma coluna deve ser presumida "forte" só por analogia com um fato anterior. `fct_situacao_vinculo` materializado, 76.314.587 linhas, 13/13 testes dbt aprovados.
**Achados da Sprint 4.5, relevantes para as próximas sprints:** primeiro fato da Fase 4 onde a revalidação empírica confirmou a hipótese da Sprint 3.5 sem alteração, grão de 5 colunas continua fechando 100% do resíduo, sentinela `-11` continua ausente. Critério de decisão para uso de surrogate key formalizado: chave natural enxuta (até ~5 colunas legíveis) não justifica `sk_*`; chaves mais extensas (7-8 colunas, casos de Vínculo/Ativos e Situação de Vínculo) sim. `fct_afastamentos` materializado, 9.069.323 linhas, 5/5 testes dbt aprovados.
**Achados da Sprint 4.6, relevantes para as próximas sprints:** primeira sprint da Fase 4 a sair do padrão "grão individual por servidor" (id_servidor_portal + tempo) que dominou 4.2-4.5 — os 3 fatos DEPRO são inerentemente pré-agregados por órgão, confirmado via schema real (nenhuma das 3 fontes possui `id_servidor_portal`, contradizendo o ADR-009, corrigido na revisão de 06/09/2026). Grãos variam fortemente entre as 3 fontes de uma mesma origem (SEGES/Raio-X): Alocação fecha em 2 colunas com agregação SUM obrigatória (7,97% da população em duplicidade de fonte sem coluna discriminante, causa raiz não determinável); Cargos fecha em 6 colunas sem duplicidade nenhuma; Aposentadorias fecha em 11 colunas, também sem duplicidade, mas carrega duas dimensões temporais distintas (`year`/`month` de apuração vs. `ano_aposentadoria` de projeção) — nenhuma DEPRO herdou a composição de outra, mesmo princípio já visto entre Ativos e Aposentados na Sprint 4.4. Vocabulário de `grupo_cargo`/`cargo` testado entre Cargos e Aposentadorias mostrou 100% de divergência (0 sobreposição), decidindo por dimensões degeneradas em vez de uma `dim_cargo_depro` compartilhada — mesma lógica de incompatibilidade já registrada para órgão (SIAPE vs. DEPRO, Sprint 3.5). Dois núcleos de nulos não explicáveis por nenhuma coluna disponível na Prata foram isolados por padrão temporal (jul/2025-fev/2026, fev-mai/2024) e tratados via exclusão pontual no teste (`where`), preservando a linha em vez de descartar dado real. **Implicação para a Sprint 4.7 (Capacitação ENAP):** ao decidir as FKs e possíveis dimensões degeneradas de ENAP, testar explicitamente a sobreposição de vocabulário com outras fontes antes de presumir dimensão compartilhada — não repetir a suposição que só foi corrigida aqui por teste empírico direto. `fct_depro_alocacao` (10.937 linhas, 5/5 testes), `fct_depro_cargos` (142.404 linhas, 8/8 testes) e `fct_depro_aposentadorias` (257.547 linhas, 13/13 testes) materializados.
**Achados da Sprint 4.7, relevantes para as próximas sprints:** identificadores tipo hash truncado (10 caracteres hex) não garantem unicidade global em bases de dezenas de milhões de linhas, `cod_matricula` colidiu em 172 grupos por paradoxo do aniversário, mesmo sendo 100% não nulo; qualquer fonte futura com identificador desse formato deve ser tratada com a mesma suspeita, nunca presumida única sem teste empírico. Confirmado também um princípio de revisão cruzada: `modalidade_turma` foi incluída por engano na primeira versão do fato e só foi pega ao cruzar o modelo com a documentação já existente de `dim_curso_enap` (Seção 3.7), reforça que toda lista de colunas de um fato novo deve ser conferida contra as dimensões já documentadas, não só contra a staging de origem. Para a Sprint 4.8: a Ponte Capacitação × Mês foi descartada em 27/12/2026 e substituída por `dim_turma_enap`. `dt_inicio`/`dt_fim` permanecem no `fct_enap_capacitacao` como atributos da matrícula (janela individual do aluno, não data de conclusão), e `sk_matricula` (não `cod_matricula`) continua sendo a chave correta do fato.
**Achados da Sprint 4.8, relevantes para as próximas sprints:** `dt_fim` da ENAP não é data de conclusão: o dicionário da EV.G não traz conclusão, certificação, prazo, progresso nem nota, e a distribuição indica a janela individual do aluno. Consequência: tempo até a conclusão não pode ser estudado com os dados abertos (limitação a registrar no Produto 1), e a Ponte Capacitação × Mês foi descartada. `dt_inicio`/`dt_fim` variam dentro de 98% das turmas (são da matrícula); a janela de inscrição é constante nas 40.635 turmas e passou ao Ouro pela `dim_turma_enap`. 5,6% das matrículas ocorrem antes da abertura da inscrição (causa não apurada). As dimensões são `view` por configuração do `dbt_project.yml` (os fatos são `table`), então a `dim_turma_enap` recalcula o `select distinct` sobre a staging a cada leitura: avaliar na Sprint 4.9. Observações sem investigação: bloco de 110.741 linhas com duração de 13 meses, durações em dias fora do múltiplo de 10 e 3 linhas com `dt_fim < dt_inicio` (pessoa 72439416ca).

**Achados da Sprint 4.9, relevantes para as próximas sprints:** dezembro/2026 teve cobrança de R$ 4,65, toda de armazenamento (consultas dentro da cota gratuita). As 8 dimensões passaram a `table` (55/55 testes, 0,51 GiB); os fatos somavam 56,13 GiB antes da remoção de `nome_turma` do `fct_enap_capacitacao` (o nome da turma fica só na `dim_turma_enap`). Particionamento e clustering ficam para quando houver consultas dos estudos ou painel (clustering) e ingestão mensal automatizada (carga incremental e particionamento), ver ADR-018. O DDL das 8 External Tables está em `scripts/sql/external_tables_bronze.sql`. O protótipo `analytics_gov/` e a pasta `legado_pandas/` foram removidos; `fase3_upgrade_ingestao/` foi mantida, porque tem o único código de ingestão por API (dlt) e a configuração dos microdados da Pesquisa Vozes, ainda não migrados para o Dagster.

**Cobertura temporal da Ouro, medida em 31/12/2026:**

| Fato | Primeiro mês | Último mês | Meses com dados | Meses sem dados no intervalo |
|:-----|:------------:|:----------:|:---------------:|:----------------------------:|
| `fct_situacao_vinculo` | 2015-01 | 2025-12 | 132 | 0 |
| `fct_vinculo_ativos` | 2015-01 | 2025-12 | 131 | 1 |
| `fct_remuneracao` | 2015-01 | 2025-12 | 131 | 1 |
| `fct_afastamentos` | 2015-04 | 2025-12 | 127 | 2 |
| `fct_enap_capacitacao` | 2015-02 | 2025-12 | 126 | 5 |
| `fct_depro_alocacao` | 2020-02 | 2026-02 | 60 | 13 |
| `fct_depro_cargos` | 2024-02 | 2026-02 | 12 | 13 |
| `fct_depro_aposentadorias` | 2024-02 | 2026-02 | 12 | 13 |

A causa dos meses sem dados (fonte ou ingestão) ainda não foi investigada: entra na Sprint 4.10, antes do Termo de Homologação Ouro. Os estudos de série temporal não podem presumir séries contínuas.

---

##### ⏳ Fase 5 — Infraestrutura como Código e CI/CD
**Objetivo:** Gerenciar infraestrutura GCP de forma auditável e automatizar o ciclo de vida do dado.

Entregas previstas: Terraform para buckets, datasets e Service Accounts; GitHub Actions para CI (dbt test em PRs) e CD (deploy para produção); GitHub Secrets e Secret Manager.

**Dependência:** Fase 4 concluída.

---

##### ⏳ Fase 6 — Observabilidade e FinOps
**Objetivo:** Monitoramento de saúde, qualidade e custos em produção.

Entregas previstas: dashboards de custo BigQuery, alertas de latência e falha de pipelines, monitoramento de data drift.

**Dependência:** Fase 5 concluída.

---

#### TRILHA B — Estudos Analíticos: Remuneração e Trajetórias (Edital 02)

**Dependência:** Gold (Fase 4 da Trilha A) concluída.

| Produto | Descrição | Status |
|:--------|:----------|:------:|
| Produto 1 | Relatório de Diagnóstico e Formulação Analítica | ⏳ Pendente |
| Produto 2 | Relatório de Fundamentação Teórico-Conceitual | ⏳ Pendente |
| Produto 3 | Plano de Trabalho e Metodologia Validada | ⏳ Pendente |
| Produto 4 | Estudo 1: Trajetórias no SPF — Análise de Coorte (sobrevivência, Markov) | ⏳ Pendente |
| Produto 5 | Estudo 2: Modelagem Preditiva de Gastos com Pessoal e Aposentadorias | ⏳ Pendente |
| Produto 6 | Estudo 3: Fluxos e Fronteiras — Mobilidade Funcional e Institucional | ⏳ Pendente |
| Produto 7 | Estudo 4: Contratações Temporárias — Séries Temporais e Quebras Estruturais | ⏳ Pendente |
| Produto 8 | Relatório Final e Recomendações Estratégicas | ⏳ Pendente |

---

#### TRILHA C — Estudos Analíticos: Competências e Diversidade (Edital 04)

**Dependência:** Gold (Fase 4 da Trilha A) concluída. Paralela à Trilha B.

| Produto | Descrição | Status |
|:--------|:----------|:------:|
| Produto 1 | Relatório de Diagnóstico e Formulação Analítica | ⏳ Pendente |
| Produto 2 | Relatório de Fundamentação Teórico-Conceitual | ⏳ Pendente |
| Produto 3 | Plano de Trabalho e Metodologia Validada | ⏳ Pendente |
| Produto 4 | Estudo 1: Competências no SPF — Mapeamento, Alinhamento e Lacunas | ⏳ Pendente |
| Produto 5 | Estudo 2: Competências para Entregar Resultados — Alinhamento Estratégico | ⏳ Pendente |
| Produto 6 | Estudo 3: Diversidade e Desigualdades — Análise Interseccional | ⏳ Pendente |
| Produto 7 | Estudo 4: Quem Lidera o Estado? — Perfil e Diversidade das Lideranças | ⏳ Pendente |
| Produto 8 | Relatório Final e Recomendações Estratégicas | ⏳ Pendente |

---

#### TRILHA D — Supervisão e Integração Final (Edital 03)

**Dependência:** Trilhas B e C concluídas. Não iniciada.

Papel: supervisão técnica da integração dos resultados analíticos das Trilhas B e C, validação metodológica final e entrega consolidada ao MGI/SETE/PNUD.

---

## 4. Próximos Passos
 
Ações imediatas desbloqueadas hoje (31/12/2026):

1. **Sprint 4.10**, testes dbt nos marts da Gold, investigação dos meses sem dados em 7 dos 8 fatos e emissão do Termo de Homologação Ouro (com a cobertura temporal declarada).
2. **Sprint 1.9**, asset PEP via Base dos Dados (não bloqueante, pode correr em paralelo à Fase 4).
3. **Sessão de Documentação Reversa (Produto 1)**, permanece planejada para o final da Camada Gold (Fase 4), conforme Seção 5. Deve incluir a limitação registrada para a ENAP: os dados abertos não trazem data real de conclusão.

---

## 5. Pendências Estratégicas de Longo Prazo

| Pendência | Contexto |
|:----------|:---------|
| Produto 1 — Edital 01 | Relatório de diagnóstico das bases não foi formalmente finalizado. Sessão de Documentação Reversa planejada ao final da Camada Gold (Fase 4). |
| Material ACT Lemann | Fora da ingestão desde 18/07/2026: é insumo teórico do Produto 2 (Edital 04). Acesso ao material não confirmado. |
| Microdados da Pesquisa Vozes | A ADR-006 registra que não há microdados em formato estruturado, mas `fase3_upgrade_ingestao/` traz uma configuração comentada que aponta para um ZIP de microdados em CSV. Verificar o endereço antes da ingestão. |
| Base de Currículos | Prevista nas fontes do projeto, ainda sem ingestão. |
| Record Linkage ENAP | Confirmado em 02/08/2026 (ADR-009): `codigo_pessoa` é ID proprietário da EV.G, sem relação com CPF. ENAP não participa do JOIN nível-servidor com SIAPE/DEPRO. Estudos de capacitação (Trilhas B/C) ficam limitados a análises agregadas, salvo decisão futura por linkage probabilístico com validação de precisão. |
| Tabela de-para SIAPE↔SIORG | Confirmado em 07/08/2026 (Sprint 3.5): `cod_org_lotacao` (SIAPE) e `orgao_codigo_siorg` (DEPRO) são taxonomias de órgão incompatíveis, sem tabela de-para nas fontes atuais. Não bloqueia os estudos mapeados nos 4 editais atualmente, mas reaparece se o Estudo 2 (Trilha B) evoluir para cruzamento de custo por órgão entre SIAPE e projeções DEPRO. |


---

## 6. Gestão de Riscos Técnicos e Mitigações

| Risco Técnico | Impacto | Mitigação Implementada |
|:--- |:--- |:--- |
| **Bloqueio por Rate Limit (Erro 403)** | Alto | Pausas estruturadas e headers simulando navegadores reais. |
| **Inconsistência de schemas (Colunas)** | Médio | Filtro `Regex (Whitelist)` e isolamento da camada Bronze Normalized. |
| **Estouro de Memória (OOM)** | Alto | Motor vetorizado Polars, processamento colunar in-memory sem carregar o arquivo inteiro na RAM. |
| **Instabilidade de APIs e Firewalls (Timeouts, Erros 5xx)** | Alto | Blocos `try...except` e Graceful Degradation no motor de ingestão próprio. |
| **Duplicidade de registros** | Médio | Chave composta/surrogate por fonte (ver ADR-017 e `MODELO_DIMENSIONAL_GOLD.md`), `dbt tests`, e correções pontuais (`DISTINCT` em Afastamentos, `SUM` em Alocação DEPRO). |
| **Custo excessivo de processamento** | Alto | `Hive Partitioning` no Data Lake e dimensões materializadas como `table`, sem recálculo a cada leitura. Particionamento e clustering no BigQuery adiados, com gatilhos de revisão (ADR-018). |
| **Mudança de schema na origem (Contract Drift)** | Médio | Detecção planejada para Fase 2, validação de colunas a cada ingestão. |
| **Separador/encoding incorreto na origem (DEPRO)** | Alto | Descoberto em 02/08/2026 durante construção da Silver: os 3 CSVs do DEPRO usam `,` e `utf-8`, não `;`/`latin1` como documentado originalmente. Corrigido no código de ingestão (`depro.py`) e partições históricas reprocessadas via backfill Dagster. Risco geral para o projeto: parâmetros de ingestão documentados devem ser tratados como hipótese até validados contra o cabeçalho real do arquivo de origem, não como fato assumido. |
| **Inferência de tipo inconsistente entre partições (ENAP)** | Alto | Descoberto em 07/08/2026: `pl.scan_csv()` sem `schema_overrides` gerou schemas Parquet divergentes entre as 132 partições de `enap_capacitacao` (`idade`/`carga_horaria` como `INT64` em algumas, `STRING` em outras). Corrigido via reescrita pontual das partições e External Table recriada sem `autodetect`. Risco geral: qualquer ingestão futura via `pl.scan_csv()`/`pl.read_csv()` deve declarar `schema_overrides` explícito para colunas numéricas, para não repetir o problema. |

---

*Documento de estado do projeto — atualizar a cada sessão de trabalho.*  
*Para visão arquitetural e decisões técnicas, consulte `PROPOSTA_ARQUITETURA_MAPEAMENTO.md` e os ADRs em `docs/adrs/`.*
---