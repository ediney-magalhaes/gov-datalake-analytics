# Modelo Dimensional — Camada Ouro (Gold)

**Projeto:** Data Lake Analytics — Gestão de Pessoal (PNUD BRA/21/011 — MGI/SETE/SGP)
**Sprint de origem:** 3.5 — Modelagem Dimensional Kimball
**Status:** 8 fatos e 7 dimensões fechados (07/08/2026); 8ª dimensão (`dim_turma_enap`) acrescentada na Sprint 4.8 (31/12/2026) — Fase 4 em andamento (8 dimensões e 8 fatos construídos)

---

## 1. Propósito deste documento

Este documento registra as decisões de modelagem dimensional (Kimball) para a Camada Ouro, tomadas durante a Sprint 3.5. Cada Fato e Dimensão é documentado com:

- **Grão**: a granularidade exata de uma linha do fato — o que ela representa de forma única
- **Dimensões**: as chaves de contexto (quem, onde, quando) que descrevem o evento
- **Medidas**: os valores numéricos que se somam/agregam
- **Decisões e exclusões**: escolhas de modelagem e o motivo, incluindo colunas deliberadamente excluídas

Este documento é o insumo direto para:
- A construção dos `models/marts/*.sql` na Fase 4
- A reescrita do Termo de Homologação da Camada Prata (concluída, ver `docs/TERMO_HOMOLOGACAO_PRATA.md`)
- A sessão de Documentação Reversa do Produto 1 (Edital 01)

> **Nota:** as tabelas de staging (Prata) que alimentam os fatos abaixo foram testadas na Sprint 3.4, com achados relevantes registrados em `docs/adrs/0017-nao-aplicacao-teste-unicidade-stg_siape__ativos.md` e no `ROADMAP_ARQUITETURAL.md` (seção Sprint 3.5). Este documento pressupõe esses achados como contexto.

---

## 2. Fatos

### 2.1 Fato Remuneração

**Fonte (Prata):** `stg_siape__remuneracao`

**Grão:** um registro por `id_servidor_portal` + `year` + `month` — um evento de pagamento por servidor por mês de competência.

> Confirmado empiricamente na Sprint 3.5 (06/08/2026): diferente de `stg_siape__ativos` (ver ADR-017), a combinação `id_servidor_portal + year + month` já é única em Remuneração — não há duplicidade por vínculos concomitantes nesta fonte. Verificado via `GROUP BY ... HAVING COUNT(*) > 1` sobre a população completa, sem resultados.

**Dimensões:**
- `id_servidor_portal` → `dim_servidor`
- `year` / `month` → `dim_tempo`
- `cod_org_lotacao` → `dim_orgao_siape` (obtido por enriquecimento — ver achado abaixo)
- `cod_tipo_vinculo` → `dim_tipo_vinculo` (obtido por enriquecimento — ver achado abaixo)

**Enriquecimento via Fato Vínculo/Ativos (Sprint 4.2, 17/08/2026):**
`stg_siape__remuneracao` não carrega `cod_org_lotacao` nem `cod_tipo_vinculo` — a fonte de Remuneração publica apenas valores monetários, sem contexto organizacional. Verificado empiricamente, população completa: 100% das 68.693.256 combinações `(id_servidor_portal, year, month)` de Remuneração têm correspondência em `stg_siape__ativos` (0 casos órfãos). Por essa cobertura total, `fct_remuneracao` busca `cod_org_lotacao`/`cod_tipo_vinculo` via `LEFT JOIN` contra `stg_siape__ativos`, pela mesma tríade de chave.

**Achado — concomitância de vínculo propagada ao Fato Remuneração (Sprint 4.2, 17/08/2026):**
O enriquecimento acima herda o fenômeno de vínculos concomitantes já documentado no ADR-017 e na seção 2.2. Verificado empiricamente, população completa: **273.249 servidores distintos** possuem mais de um vínculo ativo no mesmo `(year, month)`, totalizando **26.781.976 linhas envolvidas** em `stg_siape__ativos` (excluído o sentinela `-11`, tratado à parte).

Como a fonte de Remuneração não distingue qual vínculo concomitante gerou o pagamento, atribuir um órgão/tipo de vínculo único de forma arbitrária corromperia justamente o fenômeno que o Estudo 3 da Trilha B (Fluxos e Fronteiras — Mobilidade Funcional e Institucional, Edital 02) e o Estudo 3 da Trilha C (Diversidade e Desigualdades, Edital 04) se propõem a investigar.

**Decisão:** quando um servidor possui mais de um vínculo no mesmo mês, `cod_org_lotacao` e `cod_tipo_vinculo` são gravados como `NULL` em `fct_remuneracao` para aquele registro, as medidas de remuneração permanecem intactas e íntegras, apenas o contexto organizacional fica marcado como não atribuível. Mesmo princípio de tratamento já aplicado ao sentinela `-11`: a ambiguidade é um dado real da fonte, não um erro a mascarar.

**Medidas:** todas as colunas com sufixo `_reais` da fonte, entre elas:
- `remuneracao_basica_bruta_reais`
- `gratificacao_natalina_reais`
- `ferias_reais`
- `outras_remuneracoes_eventuais_reais`
- `irrf_reais`
- `pssrpgs_reais`
- `demais_deducoes_reais`
- `pensao_militar_reais`
- `fundo_saude_reais`
- `taxa_ocupacao_imovel_funcional_reais`
- `remuneracao_deducoes_obrigatorias_reais`
- `verbas_indenizatorias_pessoal_civil_reais`
- `verbas_indenizatorias_pessoal_militar_reais`
- `verbas_indenizatorias_desligamento_voluntario_reais`
- `total_verbas_indenizatorias_reais`

**Decisões e exclusões:**
- Todas as colunas com sufixo `_dolar` são **excluídas** do modelo Gold. Os 8 estudos dos editais tratam de política pública brasileira, financiada e reportada em Reais — a versão em dólar não tem uso analítico no escopo do projeto. As colunas permanecem na Prata (fiel à fonte bruta), mas não são carregadas no Fato.
- A relação matemática exata entre `remuneracao_basica_bruta_reais` e as demais colunas (deduções, verbas) não foi reconstruída por fórmula — cada componente é tratado como medida independente do mesmo evento, sem necessidade de recalcular soma/total na Prata ou no Fato.

---

### 2.2 Fato Vínculo/Ativos

**Fonte (Prata):** `stg_siape__ativos`

**Grão:** um registro por **vínculo** de servidor por mês — não por servidor. Um mesmo `id_servidor_portal` pode legitimamente gerar múltiplas linhas no mesmo `year`/`month` quando o servidor possui mais de um vínculo simultâneo (ver ADR-017: cargo + função, múltiplas matrículas, múltiplos órgãos).

**Resolução do ADR-017 — atualizada (Sprint 4.3, 17/08/2026):** a composição original de 6 colunas (Sprint 3.5) foi revalidada com o schema real de `stg_siape__ativos`, que na Fase 4 se mostrou mais rico do que o disponível na Sprint 3.5 (43 colunas, incluindo blocos de cargo, função comissionada e exercício antes não mapeados em detalhe). Teste empírico em população completa mostrou que as 6 colunas originais não fechavam o grão: restavam 242.588 grupos duplicados. Investigação incremental, sempre validada em população completa (nunca por amostra), identificou duas colunas adicionais necessárias — `matricula` e `situacao_vinculo` — reduzindo o resíduo em etapas (242.588 → 324 → 9 grupos).

`sk_vinculo` passa a ser gerada por **8 colunas**, superando o ADR-017 original:

```sql
{{ dbt_utils.generate_surrogate_key(['id_servidor_portal', 'year', 'month', 'cod_org_lotacao', 'cod_tipo_vinculo', 'matricula', 'situacao_vinculo', 'cod_uorg_exercicio']) }} as sk_vinculo
```

Verificado empiricamente (17/08/2026), população completa: **0 grupos duplicados** nesse grão de 8 colunas.

**Resíduo residual aceito:** dos 324 grupos que restavam após 7 colunas, `situacao_vinculo` isolada resolvia 315 (97,2%). Os 9 grupos remanescentes (≈20-27 linhas, envolvendo servidores com múltiplos registros de `cod_uorg_exercicio` no mesmo mês — ex.: cessão/exercício em mais de um órgão simultaneamente) foram investigados individualmente (não por amostra genérica) e resolvidos com a 8ª coluna, `cod_uorg_exercicio`. Proporção do resíduo antes da 8ª coluna: 9 grupos em ~13,3M combinações possíveis (<0,0001%) — mesmo padrão de tratamento de ruído desprezível de fonte já aplicado ao sentinela `-11`.

**Implicação analítica — `sk_vinculo` não é identificador estável de pessoa ao longo do tempo:** como `situacao_vinculo` e `cod_uorg_exercicio` compõem a chave, uma mudança em qualquer um desses atributos (ex.: servidor que passa de "ATIVO PERMANENTE" para "CEDIDO", ou muda de UORG de exercício) gera uma **nova** `sk_vinculo` para a mesma pessoa/cargo. Isso é o comportamento correto para os Estudos de mobilidade (Estudo 3, Trilha B/C a mudança em si é o evento de interesse), mas significa que análises de trajetória/coorte (Estudo 1, Trilha B) não podem usar `sk_vinculo` como chave de rastreamento de indivíduo ao longo do tempo apenas `id_servidor_portal` cumpre esse papel (exceto no subconjunto sob sentinela `-11`, onde nem `id_servidor_portal` identifica indivíduo).

**Construção física (Sprint 4.3, 21/08/2026):** `fct_vinculo_ativos` materializado com 96.563.830 linhas, validado como equivalente a 100% de `SELECT COUNT(*) FROM stg_siape__ativos WHERE id_servidor_portal != '-11'`, confirmando que a geração de `sk_vinculo` não duplicou nem perdeu linhas da origem. Coluna derivada `ano_mes` (`CONCAT(year, '-', LPAD(month, 2, '0'))`) adicionada ao fato especificamente para permitir teste `relationships` composto contra `dim_tempo.ano_mes` — testes `relationships` isolados sobre `year` e `month` separadamente foram descartados por não validarem a combinação real (mesmo problema estrutural que motivou a chave composta do próprio `sk_vinculo`). 11/11 testes dbt aprovados.

`sk_vinculo` passa a ser a chave primária técnica do fato. O teste de unicidade (`unique`/`not_null`) deve ser aplicado sobre `sk_vinculo`, não sobre `id_servidor_portal` isoladamente. Qualquer resíduo de duplicidade restante após a chave surrogate deve ser investigado como caso novo, não presumido resolvido.

**Dimensões:**
- `id_servidor_portal` → `dim_servidor`
- `year` / `month` → `dim_tempo`
- `cod_org_lotacao` → `dim_orgao_siape`
- `cod_tipo_vinculo` / `tipo_vinculo` → `dim_tipo_vinculo`

**Achado — valor sentinela em `id_servidor_portal` (Sprint 3.5, 06/08/2026):**
`id_servidor_portal = '-11'` ocorre em **4.096.137 linhas** de `stg_siape__ativos` (~5% da tabela). Não é erro de ingestão: todas essas linhas têm `descricao_cargo = "Sigiloso"` e `situacao_vinculo = "Sigiloso"` — servidores sob sigilo legal (cargos de segurança institucional), cuja identificação real o Portal da Transparência não publica. `-11` é um placeholder da fonte, não um identificador de pessoa.

> **Atualização (07/08/2026):** confirmado que este é um fenômeno **transversal a toda a base SIAPE**, não específico de Ativos — ver achado idêntico em `stg_siape__aposentados` (seção 2.3). O mesmo tratamento de `dim_servidor` (ver seção 3.1) se aplica a qualquer fato construído sobre `id_servidor_portal`.

Consequência: milhões de servidores diferentes compartilham a mesma chave falsa. Isso não quebra `sk_vinculo` (que usa outras colunas além de `id_servidor_portal`), mas invalida `id_servidor_portal` como identificador único de pessoa para todo esse subconjunto. Qualquer análise que dependa de contar/rastrear indivíduos (ex: Estudo 1 — trajetórias, Estudo 8 — liderança) precisa tratar `id_servidor_portal = '-11'` como "não identificável", nunca como uma única pessoa reaparecendo.

**Verificações de sigilo (encerradas em 31/12/2026):**
- O sentinela `-11` ocorre em `stg_siape__ativos` e `stg_siape__aposentados` (seção 2.3). Em `stg_siape__remuneracao` há 0 ocorrências em 68.693.256 linhas (verificado em 31/12/2026) e em `stg_siape__afastamentos` há 0 ocorrências (seção 2.4).
- A regra explícita para registros sigilosos foi implementada em `dim_servidor` (flag `is_sigiloso`, ver seção 3.1).

---

### 2.3 Fato Situação de Vínculo

**Fonte (Prata):** `stg_siape__aposentados`

**Natureza do fato:** apesar do nome herdado da fonte, esta tabela não representa um evento exclusivo de aposentadoria, é um **retrato mensal da situação de vínculo** de cada registro, do qual `APOSENTADO` (29.941.096 linhas) é apenas uma das 45 categorias possíveis de `situacao_vinculo` (outras incluem `ATIVO PERMANENTE`, `CEDIDO/REQUISITADO`, `CONTRATO TEMPORARIO`, `CELETISTA/EMPREGADO`, `Sigiloso`, entre outras). Por isso, adota-se **um único Fato genérico**, reutilizável pelos Estudos 3 (Fluxos e Fronteiras) e 4 (Contratações Temporárias) via filtro em `situacao_vinculo`, em vez de fatos separados por categoria — decisão alinhada ao princípio de que fatos separados exigiriam uma classificação de negócio não pedida pelos editais.

**Tipo de fato: Factless (sem medida numérica aditiva).** Verificado no schema: as colunas exclusivas desta fonte em relação a Ativos (`cod_tipo_aposentadoria`, `tipo_aposentadoria`, `data_aposentadoria`) são categóricas/data, não numéricas. Não há valor de proventos, tempo de contribuição ou qualquer grandeza somável na fonte. O grão é a **ocorrência** do vínculo naquela situação, não uma quantidade.

**Grão — revalidado (Sprint 4.4, 21/08/2026):** a composição provisória da Sprint 3.5 (6 colunas, resíduo de 13.088 grupos nunca investigado caso a caso) foi descartada e revalidada do zero contra o schema real de `stg_siape__aposentados` na Fase 4. Achado estrutural relevante: esta fonte **não possui** a coluna `cod_uorg_exercicio` que fechou o grão de Ativos (seção 2.2), o schema de Aposentados só tem a família "lotação" (`cod_uorg_lotacao`, `cod_org_lotacao`, `cod_orgsup_lotacao`), sem conceito de "exercício". Isso é coerente com a natureza do dado: exercício representa onde o servidor trabalha ativamente no dia a dia, conceito que não se aplica a quem já está aposentado. Consequência prática: a chave de 8 colunas do ADR-017 não pôde ser reaproveitada — a construção da chave desta sprint partiu do zero, reaproveitando apenas o *processo* empírico incremental (nunca a composição de colunas).

Verificado empiricamente (21/08/2026), população completa (`GROUP BY` + `HAVING COUNT(*) > 1`), excluindo o sentinela `-11`:
- Grão simples (`id_servidor_portal + year + month`): **6.971.333 grupos duplicados**.
- Teste incremental de colunas candidatas, isoladas contra o baseline: `cod_tipo_vinculo` (-87,4%, dominante — diferente de Ativos, onde `situacao_vinculo` foi a coluna dominante), `situacao_vinculo` (-14,7%), `matricula` (-11,6%), `cod_uorg_lotacao` (-10,7%), `data_aposentadoria` (-8,0%), `cod_org_lotacao` (-6,2%), `cod_tipo_aposentadoria` (-0,9%).
- Chave final combinada: **0 grupos duplicados** em população completa com 7 colunas.

`sk_situacao_vinculo` é gerada por **7 colunas** (nome escolhido deliberadamente diferente de `sk_vinculo`, para não colidir semanticamente com a chave de Ativos, que tem composição diferente):

```sql
{{ dbt_utils.generate_surrogate_key(['id_servidor_portal', 'year', 'month', 'cod_tipo_vinculo', 'situacao_vinculo', 'matricula', 'cod_org_lotacao']) }} as sk_situacao_vinculo
```

**Teste de necessidade da chave:** cada uma das 4 últimas colunas testadas (`cod_tipo_vinculo`, `situacao_vinculo`, `matricula`, `cod_org_lotacao`) foi confirmada como necessária — a remoção de `cod_org_lotacao` sozinha reabre resíduo de 327.092 grupos, confirmando que nenhuma das 7 colunas é redundante.

**Construção física (Sprint 4.4, 21/08/2026):** `fct_situacao_vinculo` materializado com 76.314.587 linhas, validado como equivalente a 100% de `SELECT COUNT(*) FROM stg_siape__aposentados WHERE id_servidor_portal != '-11'`. Coluna derivada `ano_mes` adicionada ao fato, mesmo padrão da seção 2.2, para viabilizar teste `relationships` composto contra `dim_tempo.ano_mes`. 13/13 testes dbt aprovados.

**Dimensões:**
- `id_servidor_portal` → `dim_servidor`
- `year` / `month` → `dim_tempo` (via `ano_mes`)
- `cod_org_lotacao` → `dim_orgao_siape`
- `cod_tipo_vinculo` → `dim_tipo_vinculo`

**Atributos degenerados** (viajam com o fato, sem dimensão própria, categóricos exclusivos desta fonte, sem tabela de apoio nem reutilização fora deste fato):
- `situacao_vinculo` (as 45 categorias, chave de filtro para os Estudos 3 e 4; também é coluna de grão, não apenas atributo)
- `matricula` (coluna de grão)
- `cod_tipo_aposentadoria` / `tipo_aposentadoria`
- `data_aposentadoria`
- `descricao_cargo`, `tipo_vinculo`, `regime_juridico`

**Achado — valor sentinela confirmado (Sprint 3.5, 07/08/2026, mantido):**
`id_servidor_portal = '-11'` ocorre em **1.746.006 linhas**, e o total coincide exatamente com a contagem de `situacao_vinculo = 'Sigiloso'` (1.746.006). Confirma que `-11` é o mesmo placeholder de sigilo legal já identificado em Ativos (seção 2.2), agora comprovado como fenômeno transversal da base SIAPE, não específico de uma fonte.

**Decisões e exclusões:**
- `nome` (presente no bruto) é excluído, seguindo a mesma decisão de governança/LGPD já aplicada em Ativos.

---

### 2.4 Fato Afastamentos

**Fonte (Prata):** `stg_siape__afastamentos`

**Tipo de fato: Factless.** Schema enxuto (11 colunas): `id_servidor_portal`, `year`, `month`, `hash_cpf`, `data_inicio_afastamento`, `data_fim_afastamento` + metadados. Sem `cod_org_lotacao`, `cod_tipo_vinculo` nem `matricula`, não carrega órgão nem tipo de vínculo, portanto `dim_orgao_siape` e `dim_tipo_vinculo` não se aplicam a este fato.

**Grão:** `id_servidor_portal + year + month + data_inicio_afastamento + data_fim_afastamento`.

> **Bug de duplicação exata descoberto e corrigido (Sprint 3.5, 07/08/2026):** grão simples (`id_servidor_portal + year + month`) tinha 362.695 grupos duplicados. Grão estendido com as datas reduziu para 228.704, praticamente inalterado, indicando que a causa não era concomitância legítima. Investigação de exemplo real (5 linhas de um mesmo grupo) confirmou linhas **bit-a-bit idênticas**, inclusive `ingestion_timestamp`, duplicação exata de linha na Bronze/Silver, não fenômeno de negócio. Escala confirmada: 228.704 grupos duplicados exatos, 457.863 linhas envolvidas, 229.159 linhas excedentes (~2,46% da tabela).
>
> **Correção aplicada:** `select * from final` alterado para `select distinct * from final` em `stg_siape__afastamentos.sql` (commit `fix:` dedicado). Revalidado após `dbt run`: **0 grupos duplicados** no grão estendido.

**Revalidação na Fase 4 (Sprint 4.5, 24/08/2026):** o grão registrado na Sprint 3.5 foi reconfirmado empiricamente contra o schema atual, não presumido. Grão simples (`id_servidor_portal + year + month`): **158.678 grupos duplicados** (número menor que os 362.695 originais, coerente com o efeito do `DISTINCT` aplicado na Silver desde a correção). Grão estendido com as duas datas: **0 grupos duplicados** em população completa, confirma que a correção de 07/08/2026 continua efetiva e nenhuma coluna adicional é necessária.

Sentinela `id_servidor_portal = '-11'` revalidado: **0 ocorrências**, achado da Sprint 3.5 confirmado sem alteração. As 173 linhas com `data_inicio_afastamento` e `data_fim_afastamento` ambas nulas também revalidadas: contagem idêntica (173), decisão de exclusão mantida sem mudança.

**Decisão de chave — sem surrogate key:** diferente de Vínculo/Ativos e Situação de Vínculo (7-8 colunas, `sk_*`), `fct_afastamentos` usa exclusivamente a combinação de colunas naturais como grão, sem chave surrogate técnica. Critério aplicado: grão com 5 colunas naturais e legíveis não justifica o custo de uma `sk_*`, mesmo padrão já usado em `fct_remuneracao` (grão de 3 colunas). Surrogate key só se justifica quando o grão natural é extenso o suficiente para prejudicar legibilidade/uso em joins e testes (caso de Vínculo/Ativos e Situação de Vínculo).

**Construção física (Sprint 4.5, 24/08/2026):** `fct_afastamentos` materializado com 9.069.323 linhas, validado como equivalente a 100% de `SELECT COUNT(*) FROM stg_siape__afastamentos WHERE data_inicio_afastamento IS NOT NULL OR data_fim_afastamento IS NOT NULL`. Coluna derivada `ano_mes` adicionada, mesmo padrão dos fatos anteriores, para viabilizar teste `relationships` composto contra `dim_tempo.ano_mes`. `hash_cpf` excluído do fato, sem uso analítico direto nos estudos, já disponível via join com `dim_servidor` por `id_servidor_portal`. 5/5 testes dbt aprovados.

**Dimensões:**
- `id_servidor_portal` → `dim_servidor`
- `year` / `month` → `dim_tempo` (via `ano_mes`)

**Decisões e exclusões:**
- As 173 linhas com `data_inicio_afastamento` e `data_fim_afastamento` ambas nulas são excluídas na construção da Mart: `WHERE data_inicio_afastamento IS NOT NULL OR data_fim_afastamento IS NOT NULL`.
- Sentinela `id_servidor_portal = '-11'` **confirmado ausente** nesta fonte (0 ocorrências), coerente com a tabela não carregar `descricao_cargo`/`situacao_vinculo`.
- `hash_cpf` excluído do fato físico (redundante com `dim_servidor`, sem uso nos estudos).

---

### 2.5 Fato Cargos DEPRO

**Fonte (Prata):** `stg_depro__cargos`

**Tipo de fato: com medida.** Diferente das fontes SIAPE, DEPRO traz contagens agregadas por órgão — não há `id_servidor_portal` em nenhuma das 3 fontes DEPRO (achado confirmado na Sprint 4.6, ver nota sobre o ADR-009 ao final da Seção 2.7).

**Grão:** `orgao_codigo_siorg + year + month + carreira + grupo_cargo + cargo`.

> **Construção física e revalidação (Sprint 4.6, 06/09/2026):** grão confirmado empiricamente em população completa, 0 grupos duplicados nas 6 colunas. Processo de descoberta incremental: grão simples (`orgao_codigo_siorg + year + month`) tinha 2.329 grupos duplicados; adicionar `cargo` isoladamente **aumentou** a contagem para 4.119 grupos (efeito de fragmentação de grupos grandes em vários subgrupos menores, não sinal de coluna errada — mesmo padrão observado depois em Aposentadorias); `+ carreira` reduziu para 354; `+ grupo_cargo` (as 6 colunas completas) fechou em 0. `fct_depro_cargos` materializado com 142.404 linhas, equivalente a 100% de `stg_depro__cargos` (grão já sem duplicidade, nenhuma linha perdida ou fundida). 8/8 testes dbt aprovados.

**Achado — exceção de classificação (FUNAI/PECFUNAI, Sprint 4.6, 06/09/2026):** 8 linhas (0,006% da população) com `grupo_cargo` nulo, concentradas exclusivamente em `orgao_codigo_siorg = 173` (FUNAI), `carreira = "PLANO ESPECIAL DE CARGOS DA FUNAI - PECFUNAI"`, `cargo = "AUXILIAR EM INDIGENISMO - NA"`, distribuídas em 8 meses (jul/2025 a fev/2026). A `quantidade` associada é real e válida (68-71 servidores por mês). Causa raiz: a taxonomia de `grupo_cargo` da fonte (SEGES/Raio-X) aparentemente não cobre esse plano de carreira específico de órgão único — limitação de classificação da origem, não erro de ingestão. **Decisão:** a linha é preservada no fato (o dado de headcount tem valor analítico); o teste `not_null` de `grupo_cargo` exclui esse caso especificamente via `where`, em vez de descartar a linha.

**Medida:** `quantidade` (agregada via `SUM`, por consistência estrutural com os demais fatos DEPRO — o grão já não apresenta duplicidade, então `SUM` e valor bruto coincidem, mas a agregação protege contra reintrodução futura de duplicidade pela fonte)

**Dimensões:**
- `orgao_codigo_siorg` → `dim_orgao_depro`
- `year` / `month` → `dim_tempo` (via `ano_mes`)

**Atributos degenerados:** `carreira`, `grupo_cargo`, `cargo` — **decisão fundamentada empiricamente (Sprint 4.6, 06/09/2026):** comparação direta de vocabulário entre `stg_depro__cargos` e `stg_depro__aposentadorias` (ambas possuem `grupo_cargo`/`cargo`) mostrou **100% de divergência**: as 1.914 combinações distintas de `grupo_cargo + cargo` em Cargos não têm nenhuma sobreposição com Aposentadorias. São vocabulários genuinamente incompatíveis (provavelmente nomenclatura de cargo efetivo vs. classificação de aposentadoria), mesmo padrão já registrado para órgão (Seção 3.5). Não existe `dim_cargo_depro` compartilhada — forçar uma dimensão conformada aqui repetiria o erro que a incompatibilidade SIAPE↔DEPRO já ensinou a evitar.

**Nota de nomenclatura de medidas:** este fato mantém o nome completo `quantidade` (sem abreviação), consistente com os demais.

---

### 2.6 Fato Aposentadorias Previstas DEPRO

**Fonte (Prata):** `stg_depro__aposentadorias`

**Tipo de fato: com medida.**

**Grão:** `orgao_codigo_siorg + year + month + ano_aposentadoria + faixa_etaria + natureza_juridica + escolaridade_cargo + plano_carreira + grupo_cargo + cargo + sexo`.

> **Decisão arquitetural (Sprint 3.5, 07/08/2026, mantida):** a tabela tem duas dimensões temporais distintas — `year`/`month` (quando a projeção foi apurada) e `ano_aposentadoria` (horizonte da projeção). Mantidas as duas no grão: descartar `year`/`month` perderia a capacidade de analisar revisão da estimativa ao longo do tempo (relevante para o Estudo 2 — simulação de cenários); descartar `ano_aposentadoria` destruiria o propósito da tabela.
>
> **Construção física e revalidação (Sprint 4.6, 06/09/2026):** grão de 11 colunas confirmado empiricamente em população completa, 0 grupos duplicados. `fct_depro_aposentadorias` materializado com 257.547 linhas, equivalente a 100% de `stg_depro__aposentadorias`. 13/13 testes dbt aprovados (com exceções documentadas abaixo).

**Achado — núcleo de classificação incompleta, período jul/2025–fev/2026 (Sprint 4.6, 06/09/2026):** 5.813 linhas (2,26% da população total) com `cargo`, `grupo_cargo` e `plano_carreira` simultaneamente nulos, 100% concentradas nesse intervalo de 8 meses — mas representando apenas ~3,5% das 165.251 linhas do próprio período (não a totalidade dele). Investigação empírica descartou explicação por: `natureza_juridica`, `escolaridade_cargo`, `sexo` (nenhuma converge), `orgao_codigo_siorg` (disperso em 95 órgãos distintos, sem concentração relevante), `ano_aposentadoria` (taxa de nulos estável entre 3,2% e 3,8% em todos os anos projetados, sem tendência), `ingestion_timestamp` (idêntico entre linhas nulas e normais do mesmo período — descarta lote de carga diferente). **Causa raiz não determinável com as colunas disponíveis na Prata** — provável característica de processamento da origem (SEGES), fora do alcance de investigação com o dado disponível.

**Achado — núcleo secundário, período fev–mai/2024 (Sprint 4.6, 06/09/2026):** 72 linhas adicionais (18 por mês, distribuição uniforme) com `grupo_cargo` e `plano_carreira` nulos, mas `cargo` preenchido — subconjunto distinto do núcleo principal, concentrado num segundo intervalo. Coincide com fevereiro/2024, mesmo mês em que `cargos-efetivos.csv` passou a existir no formato ZIP da fonte (Termo de Homologação Bronze, item 8.6) — possível relação com transição de formato da SEGES, não investigada a fundo por não ser bloqueante.

**Decisão:** em ambos os casos, as linhas são preservadas no fato (`quantidade_prevista` é projeção real e válida). Os testes `not_null` de `cargo`, `grupo_cargo` e `plano_carreira` excluem os períodos identificados via `where`, documentando a limitação sem descartar dado.

**Medida:** `quantidade_prevista`

**Dimensões:**
- `orgao_codigo_siorg` → `dim_orgao_depro`
- `year` / `month` → `dim_tempo` (apuração, via `ano_mes`)

**Atributos degenerados:** `faixa_etaria`, `natureza_juridica`, `escolaridade_cargo`, `plano_carreira`, `grupo_cargo`, `cargo`, `sexo`, `ano_aposentadoria` (horizonte de projeção)

---

### 2.7 Fato Alocação DEPRO

**Fonte (Prata):** `stg_depro__alocacao`

**Tipo de fato: com medida, com pré-agregação obrigatória.**

**Grão:** `orgao_codigo_siorg + year + month`.

> **Anomalia descoberta e corrigida (Sprint 3.5, 07/08/2026):** 385 grupos com linhas paralelas para o mesmo órgão/mês, com medidas diferentes entre si. Dicionário oficial da fonte (SEGES/Raio-X) confirma que a tabela não tem dimensão adicional além de órgão e `ano_mes_referencia` — as linhas paralelas violam o grão que a própria fonte declara ter. Causa raiz não determinável (mesmo `ingestion_timestamp` nas linhas paralelas, descarta reprocessamento em datas diferentes).
>
> **Magnitude exata (Sprint 4.6, 06/09/2026):** dos 385 grupos duplicados, **914 linhas estão envolvidas — 7,97% da população total** (914 de 11.466 linhas), proporção bem acima de outros resíduos já tratados no projeto (ex.: 173 linhas/0,002% em Afastamentos). Achado estrutural relevante, não anomalia marginal. Investigação de um grupo representativo (órgão 244/MEC, 2020-06, 3 linhas) confirmou: campos descritivos idênticos, `ingestion_timestamp` idêntico ao microssegundo entre as 3 linhas (descarta reprocessamento), medidas diferentes e plausíveis — consistente com três sub-populações legítimas do mesmo órgão publicadas como linhas paralelas pela fonte, sem coluna discriminante disponível.
>
> **Construção física (Sprint 4.6, 06/09/2026):** agregação via `SUM` das 5 medidas aplicada no grão confirmado. Gabarito pré-cálculo: `11.466 − 914 + 385 = 10.937`. `fct_depro_alocacao` materializado com **10.937 linhas**, conferido exato contra o gabarito. 5/5 testes dbt aprovados.

**Medidas:** `qtd_servidores_cedidos_apf`, `qtd_servidores_cedidos_outros`, `qtd_servidores_cedidos`, `qtd_servidores_quadro_pessoal`, `qtd_estagiarios`

> **Nota de nomenclatura (Sprint 4.6, 06/09/2026):** este fato usa nomes de medida abreviados (`qtd_*`), decisão deliberada, divergente da convenção de nome completo (`quantidade_*`) usada nos 6 fatos anteriores do projeto, incluindo os outros 2 fatos DEPRO desta mesma sprint (2.5, 2.6). Divergência registrada aqui para rastreabilidade — sem padronização retroativa aplicada nesta sprint.

**Dimensões:**
- `orgao_codigo_siorg` → `dim_orgao_depro`
- `year` / `month` → `dim_tempo` (via `ano_mes`)

---

**Nota transversal aos 3 fatos DEPRO — ausência de `id_servidor_portal` (Sprint 4.6, 06/09/2026):** confirmado via schema real do BigQuery que nenhuma das 3 fontes DEPRO (`stg_depro__alocacao`, `stg_depro__cargos`, `stg_depro__aposentadorias`) carrega `id_servidor_portal`. Isso **contradiz** a afirmação do ADR-009 ("chave universal... presente nas bases do Portal da Transparência (SIAPE) e DEPRO"). A correção formal foi registrada na revisão de 06/09/2026 do ADR-009 (`docs/adrs/0009-estrategia-chave-universal-record-linkage.md`).

---

### 2.8 Fato Capacitação ENAP

**Fonte (Prata):** `stg_enap__capacitacao`

**Tipo de fato: com medida (transacional).** Diferente das demais fontes SIAPE, tem medida numérica real: `carga_horaria` (horas de treinamento).

**Grão — revalidado na Fase 4 (Sprint 4.7, 03/10/2026):** a composição registrada na Sprint 3.5 (`cod_matricula + codigo_pessoa + cod_turma + dt_matricula`) foi descartada e o grão reconstruído do zero contra o schema real de `stg_enap__capacitacao` na Fase 4.

**Achado — `cod_matricula` não é chave confiável (Sprint 4.7, 03/10/2026):** `cod_matricula` é um identificador tipo hash (10 caracteres hex, mesmo padrão de `cod_curso`/`codigo_pessoa`/`cod_turma`), sem nulos (0 em 19.346.163 linhas), mas **não único**: 172 grupos colididos. Investigação de exemplo real confirmou que as colisões envolvem eventos de matrícula genuinamente não relacionados pessoas, cursos e datas diferentes compartilhando o mesmo `cod_matricula`. Diagnóstico: colisão de hash truncado em base de 19M+ linhas, não duplicidade de registro. `cod_matricula` não serve como base do grão, nem sozinho nem combinado com outras colunas, e não foi carregado no fato: a `sk_matricula` o substituiu, e ele não tem papel na chave nem uso analítico.

**Grão real validado empiricamente (Sprint 4.7, 03/10/2026):** `codigo_pessoa + cod_curso + cod_turma + dt_matricula`. Processo de descoberta, população completa: candidato inicial `codigo_pessoa + cod_curso + dt_matricula` (sem `cod_turma`) tinha 142 grupos duplicados; investigação de exemplo real mostrou mesma pessoa, mesmo curso, mesma `dt_matricula`, mas `cod_turma` e `sit_matricula` divergentes, padrão de desistência seguida de nova matrícula em outra turma do mesmo curso. Adicionar `cod_turma` fechou o grão: **0 grupos duplicados** em população completa.

```sql
{{ dbt_utils.generate_surrogate_key(['codigo_pessoa', 'cod_curso', 'cod_turma', 'dt_matricula']) }} as sk_matricula
```

**Cobertura de FKs confirmada (Sprint 4.7, 03/10/2026):** `codigo_pessoa` vs. `dim_pessoa_enap` e `cod_curso` vs. `dim_curso_enap`, população completa, **0 órfãos** em ambos os casos `LEFT JOIN` seguro, sem risco de FK nula.

**Ancoragem temporal confirmada (Sprint 4.7, 03/10/2026):** `year`/`month` já existentes na Prata validados contra `EXTRACT(year/month FROM dt_inicio)`, população completa, **0 linhas divergentes**, confirma que a decisão de ancorar o fato em `dt_inicio` (29/06/2026) já está refletida corretamente na ingestão, sem necessidade de recálculo no Gold.

**Medida:** `carga_horaria` (já `INTEGER` na Prata, sem cast necessário).

**Dimensões:**
- `codigo_pessoa` → `dim_pessoa_enap`
- `cod_curso` → `dim_curso_enap`
- `cod_turma` → `dim_turma_enap`
- `year` / `month` → `dim_tempo` (via `ano_mes`, ancorado em `dt_inicio`)

**Atributos degenerados:** `dt_matricula`, `dt_inicio` e `dt_fim`. `cod_turma` deixou de ser degenerado na Sprint 4.8 e passou a FK para `dim_turma_enap`; `nome_turma`, redundante com a dimensão, foi retirado do fato na Sprint 4.9. `dt_inicio`/`dt_fim` são atributos da matrícula (janela individual do aluno, confirmado na Sprint 4.8: variam dentro de 98% das turmas) e não servem de base para tabela ponte mensal (decisão de 27/12/2026, ver "Decisão — Ponte Capacitação × Mês").

**Decisão — `modalidade_turma` excluída do fato (Sprint 4.7, 03/10/2026):** `modalidade_turma` já é atributo estável de `dim_curso_enap` (Sprint 4.1). Foi incluída por engano na primeira versão do modelo e removida ao cruzar com a Seção 3.7 desta própria documentação, mesmo princípio já aplicado às demais colunas de pessoa (`sexo`, `raca`, `instituicao` etc.), que vivem em `dim_pessoa_enap` e não entram no fato.

**Decisão — `situacao_matricula` recodificada, separando `Reprovado` de `Evadido` (Sprint 4.7, 03/10/2026):** a regra herdada de uma versão anterior do projeto (`analytics_gov`, protótipo descontinuado) agrupava `Reprovado` dentro de `Evadido`. Revisado nesta sprint: `Reprovado` é conclusão de percurso com resultado negativo (a pessoa chegou ao fim do curso e não atingiu o critério de aprovação), fenômeno de negócio distinto de abandono antes do fim (`Desistente`/`Trancada`). Categorias finais, validadas contra a distribuição real de `sit_matricula` (população completa, 5 valores, sem resíduo fora do mapeamento):
- `Concluida` → `Concluído`
- `Reprovado` → `Não Aprovado`
- `Desistente`, `Trancada` → `Evadido`
- `Não Concluído` → `Em Andamento`
- qualquer outro valor → `Não Informado` (categoria de defesa, vazia na população atual)

**Correção — `Não Concluído` reclassificado como `Em Andamento` (27/12/2026, durante a preparação da Sprint 4.8):** o dicionário oficial da Escola Virtual de Governo (https://emnumeros.escolavirtual.gov.br/dados-abertos/dicionario/) define `Não Concluído` como matrícula em que o aluno ainda está realizando o curso, e não como abandono. O mapeamento para `Evadido` feito na Sprint 4.7 estava incorreto. Impacto: 47.418 matrículas passam de `Evadido` para `Em Andamento`, incluindo as 23.607 do PDI NS (Turma JUN/2025), cujo prazo de 10 anos explica o `dt_fim` em 2035. Com a correção, `situacao_matricula` passa a ter 5 categorias: `Concluído`, `Não Aprovado`, `Evadido`, `Em Andamento` e `Não Informado`. Total de linhas inalterado (19.346.163); 14/14 testes dbt aprovados.

**Decisão arquitetural — fato independente (mantida, Sprint 3.5):** `codigo_pessoa` é um ID proprietário da plataforma EV.G, sem relação documentada com CPF ou `id_servidor_portal`. A abordagem prevista na ADR-009 (rehash SHA-256 para compatibilizar com SIAPE) se mostrou tecnicamente inviável. ENAP é tratado como **fato independente**, sem record linkage nível-servidor com SIAPE/DEPRO, qualquer estudo de Track B/C que precise cruzar capacitação com remuneração/carreira no nível individual não pode ser resolvido via JOIN no Gold.

**Bug de tipo `idade`/`carga_horaria` (histórico, Sprint 3.5, 07/08/2026, confirmado já resolvido nesta sprint):** causa raiz era inferência de tipo inconsistente entre as 132 partições Bronze (`pl.scan_csv()` sem `schema_overrides`). Corrigido via reescrita das partições + External Table sem `autodetect`. Confirmado nesta sprint: `carga_horaria` chega à Prata já como `INTEGER`, sem necessidade de cast no Gold.

**Construção física (Sprint 4.7, 03/10/2026):** `fct_enap_capacitacao` materializado com **19.346.163 linhas**, equivalente a 100% de `stg_enap__capacitacao` (contagem exata, sem perda nem duplicação). 14/14 testes dbt aprovados.

**Decisão — Ponte Capacitação × Mês (27/12/2026, Sprint 4.8): não construída.** A pendência aberta em 07/08/2026 previa expandir `dt_inicio`→`dt_fim` em uma linha por mês, para medir exposição/estoque mensal. A investigação em população completa (19.346.163 linhas) levou a não construí-la, por quatro razões:

1. **`dt_fim` não é data de conclusão.** O dicionário da EV.G (https://emnumeros.escolavirtual.gov.br/dados-abertos/dicionario/) o define como término das aulas para o aluno e não traz data de conclusão, certificação, prazo, progresso ou nota. A distribuição observada indica que `dt_fim` é o fim da janela individual do aluno, não o fim da participação (*inferência*, não consta do dicionário): cerca de 94% das linhas têm duração em dias múltipla de 10; 108.627 linhas têm `dt_fim = dt_inicio + 1 ano`; as 23.607 linhas do PDI NS (Turma JUN/2025) têm `dt_fim` em 2035 e estão `Em Andamento`. Uma ponte nessa base mediria prazo concedido, não tempo em capacitação.
2. **O estoque mensal de turmas não precisa de tabela física.** São 40.635 turmas; "quantas turmas com inscrição aberta em cada mês" sai de um cruzamento entre a tabela de turmas e o calendário, calculado na consulta.
3. **Nenhum edital pede estoque mensal em ENAP.** Os Editais 01 a 04 pedem indicadores de capacitação por órgão, temática e perfil, equidade de acesso e lacunas de competências, nenhum deles em estoque mensal. O linkage individual com SIAPE não existe (ADR-009), então a correlação capacitação × permanência não é possível.
4. **A ponte teria de excluir registros anômalos.** Há 3 linhas com `dt_fim < dt_inicio` (pessoa 72439416ca, turmas de FEV/2024, causa não identificada) e as 23.607 linhas do PDI.

**Limitação da fonte (relevante para o Produto 1):** os dados abertos da ENAP não contêm data real de conclusão, portanto tempo até a conclusão não pode ser estudado. Registrar também, sem investigação até aqui: bloco de 110.741 linhas com duração de 13 meses e durações em dias fora do múltiplo de 10 (21, 27, 28, 29, 34).

**Janela de inscrição (achado desta sprint):** `dt_inicio_inscricao` e `dt_fim_inscricao` existiam só na Prata e passam ao Ouro pela `dim_turma_enap` (Seção 3.8). Perfil em população completa: 0 nulos, 0 inversões, e **constantes por turma** (0 variações em 40.635 turmas), ou seja, são atributo da turma e não da matrícula. Posição da matrícula em relação à janela da própria turma: 94,2% dentro (18.231.484), 5,6% antes da abertura (1.089.870), 0,13% depois do fechamento (24.809). Das matrículas antes da abertura, 68,6% ocorreram de 1 a 6 dias antes, com queda brusca a partir de 7 dias; a causa não foi apurada (hipótese: pré-matrícula ou matrícula antecipada, não confirmada). Consequência: a janela não deve ser tratada como limite rígido da matrícula. Destino: Seção 3.8.

---

## 3. Dimensões

### 3.1 `dim_servidor`
- Chave: `id_servidor_portal`
- Atributos: `hash_cpf`, `nome` (valor mais recente em `stg_siape__ativos`, por `year` e `month`) e `is_sigiloso`.
- Construção: união (`union distinct`) dos `id_servidor_portal` de `stg_siape__ativos` e `stg_siape__aposentados`, excluído o sentinela `-11`, mais uma linha única para o grupo sigiloso.
- Tratamento do sentinela `-11`: fenômeno transversal da base SIAPE (Ativos: 4.096.137 linhas; Aposentados: 1.746.006 linhas), sempre coincidindo com `situacao_vinculo`/`descricao_cargo = "Sigiloso"`. O grupo vira **uma única linha** com `is_sigiloso = true`, para não inflar a contagem de indivíduos; `hash_cpf` e `nome` são nulos nessa linha.
- Nulos esperados: `nome` é nulo para servidores presentes apenas em `stg_siape__aposentados`, fonte sem coluna `nome`.
- Testes dbt: `id_servidor_portal` com `not_null` e `unique`; `is_sigiloso` com `not_null`.

### 3.2 `dim_tempo`
- Chave: `year` + `month`
- Possui coluna `ano_mes` (concatenação `year-month`, com padding de 2 dígitos no mês), usada como chave de teste `relationships` composta por fatos que precisam validar a combinação ano+mês de uma vez (ver Fato Vínculo/Ativos, seção 2.2)

### 3.3 `dim_orgao_siape`
- Chave: `cod_org_lotacao`
- **Renomeada de `dim_orgao` (07/08/2026)** para deixar explícito que não é a mesma taxonomia de órgão usada por DEPRO — ver achado abaixo
- Reutilizada por Fato Remuneração (via enriquecimento), Fato Vínculo/Ativos e Fato Situação de Vínculo
- Atributos: `org_lotacao`, `cod_orgsup_lotacao` e `orgsup_lotacao`. O par código/nome do órgão vem da união (`union distinct`) de `stg_siape__ativos` e `stg_siape__aposentados`; o órgão superior vem do valor mais recente em `stg_siape__ativos`.
- Testes dbt: `cod_org_lotacao` com `not_null` e `unique`; `org_lotacao` com `not_null`.

### 3.4 `dim_tipo_vinculo`
- Chave: `cod_tipo_vinculo`
- Reutilizada por Fato Remuneração (via enriquecimento), Fato Vínculo/Ativos e Fato Situação de Vínculo
- Atributo: `tipo_vinculo`, vindo da união (`union distinct`) de `stg_siape__ativos` e `stg_siape__aposentados`.
- Testes dbt: `cod_tipo_vinculo` com `not_null` e `unique`; `tipo_vinculo` com `not_null`.

### 3.5 `dim_orgao_depro`
- Chave: `orgao_codigo_siorg`
- Reutilizada pelos 3 fatos DEPRO (Cargos, Aposentadorias Previstas, Alocação) — mesmas 8 colunas `orgao_*` confirmadas idênticas nas três fontes
- Colunas: `orgao_superior_codigo_siorg`, `orgao_superior_nome`, `orgao_superior_sigla`, `orgao_codigo_siorg`, `orgao_nome`, `orgao_sigla`, `orgao_como_no_raiox_nome`, `orgao_como_no_raiox_sigla`

**Achado — incompatibilidade com `dim_orgao_siape` (Sprint 3.5, 07/08/2026):** verificado apenas **1 código em comum** entre 381 valores distintos de `cod_org_lotacao` (SIAPE) e 198 de `orgao_codigo_siorg` (DEPRO). Comparação visual dos valores brutos descartou diferença de formatação (zeros à esquerda, tipo de dado): são **taxonomias de órgão genuinamente diferentes** — `cod_org_lotacao` é um código legado/interno do SIAPE (5 dígitos, inclui sentinelas negativos como `-1`/`-20`), enquanto `orgao_codigo_siorg` é o código SIORG oficial (6 dígitos, faixa `100xxx`+). Não existe tabela de-para nas fontes atuais.

**Decisão:** `dim_orgao_siape` e `dim_orgao_depro` permanecem **dimensões separadas**, sem tentativa de unificação nesta sprint. Revisão dos 4 editais (Estudos 1, 2, 3) não encontrou requisito explícito de cruzamento linha-a-linha SIAPE↔DEPRO por órgão — Estudos 1 e 3 (mobilidade/trajetória) usam a mobilidade já registrada dentro do próprio SIAPE; Estudo 2 (gastos preditivos) é o único que poderia se beneficiar de cruzar projeção DEPRO com custo real SIAPE por órgão, mas isso seria refinamento futuro do modelo preditivo, não requisito mínimo do edital. **Limitação registrada, não bloqueante** — se o Estudo 2 evoluir para cruzamento órgão a órgão, a lacuna de tabela de-para SIAPE↔SIORG reaparece e precisa ser resolvida naquele momento.

### 3.6 `dim_pessoa_enap`
- Chave: `codigo_pessoa`
- **Independente de `dim_servidor`** — `codigo_pessoa` é ID proprietário da plataforma EV.G, sem relação documentada com `id_servidor_portal`/CPF (ADR-009, rehash SHA-256 avaliado e descartado por inviabilidade técnica). ENAP tratado como fato independente, mesmo padrão do PEP.
- Atributos: `sexo`, `deficiencia`, `raca` (~26% nula — parece campo opcional no formulário, existe resposta ativa "Não quero informar" distinta de nulo, considerar na metodologia do Estudo 7), `nacionalidade`, `uf_pessoa`, `municipio_pessoa`, `instituicao`, `poder`, `esfera`

### 3.7 `dim_curso_enap`
- Chave: `cod_curso`
- Atributos: `nome_curso`, `modalidade_turma`, `conteudista`, `tematica`

### 3.8 `dim_turma_enap`
- Chave: `cod_turma` (40.635 turmas)
- Atributos: `cod_curso` (FK para `dim_curso_enap`), `nome_turma`, `dt_inicio_inscricao`, `dt_fim_inscricao`
- **Grão validado em população completa (Sprint 4.8, 31/12/2026):** 0 nulos em `cod_turma`; em nenhuma turma há mais de um `cod_curso`, `nome_turma` ou `modalidade_turma`, e as três colunas não têm nulos. A janela de inscrição (`dt_inicio_inscricao`/`dt_fim_inscricao`) é constante em todas as turmas, sem nulos e sem inversões. Por isso a dimensão é construída com `select distinct` sobre `stg_enap__capacitacao`, sem escolha de valor mais recente.
- **Fora da dimensão:** `modalidade_turma` (já em `dim_curso_enap`, Seção 3.7), `dt_inicio` e `dt_fim` (variam dentro de 40.010 e 39.927 das 40.635 turmas, respectivamente: são da matrícula).
- **Janela de inscrição:** 94,2% das matrículas caem dentro dela, 5,6% antes da abertura (68,6% delas de 1 a 6 dias antes, causa não apurada) e 0,13% depois do fechamento. A janela não deve ser tratada como limite rígido da matrícula.
- **Materialização:** `table`, como as demais dimensões (`dbt_project.yml`), desde a Sprint 4.9 (ADR-018).
- **Testes:** 8/8 na dimensão (`not_null`/`unique` em `cod_turma`, `not_null` e `relationships` em `cod_curso`, `not_null` nas três colunas restantes, `expression_is_true` de `dt_fim_inscricao >= dt_inicio_inscricao`); 15/15 no `fct_enap_capacitacao`, incluindo `relationships` de `cod_turma` para esta dimensão.

---

## 4. Histórico de decisões

| Data | Decisão | Contexto |
|:-----|:--------|:---------|
| 06/08/2026 | Fato Remuneração definido com grão `servidor + mês`, sem exclusão de duplicidade necessária | Sprint 3.5 — confirmado que Remuneração não tem o mesmo problema de grão que Ativos (ADR-017) |
| 06/08/2026 | Colunas `_dolar` excluídas do Fato Remuneração | Fora do escopo analítico dos editais (moeda de referência é Reais) |
| 06/08/2026 | Fato Vínculo/Ativos resolve ADR-017 via chave surrogate (`sk_vinculo`) sobre 6 colunas, em vez de buscar uma única coluna diferenciadora | Sprint 3.5 — nenhuma coluna de negócio isolada cobria todos os casos de vínculo concomitante investigados |
| 06/08/2026 | Registrado achado de `id_servidor_portal = '-11'` (4.096.137 linhas, servidores sob sigilo legal) como limitação de identificação individual, não como erro de dado | Sprint 3.5 — descoberto ao investigar o Fato Vínculo/Ativos |
| 07/08/2026 | `stg_siape__aposentados` modelado como Fato único "Situação de Vínculo" (não fatos separados por categoria), do tipo Factless | Sprint 3.5 — tabela representa retrato mensal de situação de vínculo (45 categorias), não evento exclusivo de aposentadoria; sem coluna numérica aditiva no schema |
| 07/08/2026 | Grão do Fato Situação de Vínculo resolvido pela mesma `sk_vinculo` (6 colunas) de Ativos, resíduo de 13.088 grupos (0,19%) aceito | Sprint 3.5 — verificado empiricamente: 6.971.465 grupos duplicados no grão simples, reduzidos a 13.088 com as 6 colunas |
| 07/08/2026 | Confirmado que o sentinela `id_servidor_portal = '-11'` é fenômeno transversal da base SIAPE (não exclusivo de Ativos) | Sprint 3.5 — Aposentados tem 1.746.006 linhas com `-11`, exatamente igual à contagem de `situacao_vinculo = 'Sigiloso'` |
| 07/08/2026 | Fato Afastamentos: bug de duplicação exata corrigido via `DISTINCT` no model Silver (`fix:` dedicado) | Sprint 3.5 — 228.704 grupos duplicados eram linhas bit-a-bit idênticas (mesmo `ingestion_timestamp`), não concomitância legítima |
| 07/08/2026 | 3 fatos DEPRO modelados separadamente (Cargos, Aposentadorias Previstas, Alocação), não como fato único genérico | Sprint 3.5 — medem grandezas estruturalmente diferentes, cada um com suas próprias medidas aditivas; forçar fato único exigiria UNION artificial sem base nos editais |
| 07/08/2026 | `dim_orgao` renomeada para `dim_orgao_siape`; nova `dim_orgao_depro` criada como dimensão separada, sem tabela de-para | Sprint 3.5 — apenas 1 código em comum entre 381 (SIAPE) e 198 (DEPRO); taxonomias de órgão confirmadas incompatíveis (código legado vs. SIORG oficial) |
| 07/08/2026 | Fato Alocação DEPRO: agregação `SUM` aplicada no grão `orgao + mês`, absorvendo 385 grupos de linhas paralelas com medidas divergentes | Sprint 3.5 — dicionário oficial da fonte (SEGES/Raio-X) confirma que a tabela não tem dimensão adicional; linhas paralelas violam o grão declarado pela própria fonte, causa raiz não determinável |
| 07/08/2026 | Fato Capacitação ENAP: grão resolvido via `sk_matricula` (chave composta), não `cod_matricula` isolado | Sprint 3.5 — 172 colisões de `cod_matricula` em 19,3M linhas, confirmadas como matrículas genuinamente diferentes (hash truncado sem unicidade global garantida) |
| 07/08/2026 | Bug de tipo `idade`/`carga_horaria` (INT64 vs STRING entre partições) corrigido: reescrita das 132 partições Bronze + External Table recriada sem `autodetect` | Sprint 3.5 — causa raiz: `pl.scan_csv()` sem `schema_overrides`, inferência de tipo inconsistente entre as 132 partições mensais |
| 07/08/2026 | Ponte Capacitação × Mês (factless) formalizada como pendência arquitetural, construção física deferida para a Fase 4 | Sprint 3.5 — decisão de partição por `dt_inicio` já tomada em 29/06; exposição/estoque mensal de cursos multi-mês não resolvida no fato transacional |
| 17/08/2026 | Fato Remuneração fisicamente construído na Fase 4 (Sprint 4.2); FKs de órgão/tipo de vínculo obtidas por enriquecimento via `stg_siape__ativos`, com `NULL` proposital nos ~273k servidores com concomitância de vínculo no mês | Sprint 4.2 — fonte de Remuneração não carrega contexto organizacional; atribuição arbitrária corromperia o fenômeno de mobilidade institucional investigado pelo Estudo 3 (Editais 02 e 04) |
| 17/08/2026 | ADR-017 atualizado: `sk_vinculo` passa de 6 para 8 colunas (`+matricula`, `+situacao_vinculo`, `+cod_uorg_exercicio`); Fato Vínculo/Ativos fisicamente construído na Fase 4 (Sprint 4.3), 96.563.830 linhas, 11/11 testes dbt aprovados | Sprint 4.3 — schema real de `stg_siape__ativos` na Fase 4 mais rico que o disponível na Sprint 3.5; validação incremental em população completa (nunca amostra) reduziu resíduo de 242.588 → 0 grupos duplicados |
| 21/08/2026 | Grão do Fato Situação de Vínculo revalidado na Fase 4 (Sprint 4.4): composição provisória da Sprint 3.5 (6 colunas) descartada; nova chave de 7 colunas (`sk_situacao_vinculo`) fecha 100% do grão em população completa | Sprint 4.4 `stg_siape__aposentados` não possui `cod_uorg_exercicio` (existe apenas em Ativos), tornando a chave de 8 colunas do ADR-017 inaplicável; `cod_tipo_vinculo` (não `situacao_vinculo`) foi a coluna dominante nesta fonte, padrão inverso ao de Ativos; `fct_situacao_vinculo` materializado, 76.314.587 linhas, 13/13 testes dbt aprovados |
| 24/08/2026 | Grão do Fato Afastamentos revalidado na Fase 4 (Sprint 4.5): 5 colunas naturais confirmam 0 grupos duplicados em população completa; decisão de não usar chave surrogate, critério de "grão enxuto" formalizado | Sprint 4.5, `fct_afastamentos` materializado, 9.069.323 linhas, 5/5 testes dbt aprovados; achados da Sprint 3.5 (bug de duplicação exata corrigido, sentinela `-11` ausente, 173 linhas nulas excluídas) todos revalidados sem alteração |
| 06/09/2026 | Fato Cargos DEPRO fisicamente construído (Sprint 4.6): 142.404 linhas, grão de 6 colunas confirmado sem duplicidade; exceção FUNAI/PECFUNAI (8 linhas, grupo_cargo nulo) tratada via `where` no teste, linha preservada | Sprint 4.6 — dim_cargo_depro descartada por incompatibilidade total de vocabulário (0% de sobreposição) entre stg_depro__cargos e stg_depro__aposentadorias |
| 06/09/2026 | Fato Aposentadorias Previstas DEPRO fisicamente construído (Sprint 4.6): 257.547 linhas, grão de 11 colunas confirmado; dois núcleos de classificação incompleta identificados (5.813 linhas em jul/2025-fev/2026, 72 linhas em fev-mai/2024), causa raiz não determinável, linhas preservadas via `where` nos testes | Sprint 4.6 — investigação empírica descartou natureza_juridica, escolaridade_cargo, sexo, orgao_codigo_siorg, ano_aposentadoria e ingestion_timestamp como causa |
| 06/09/2026 | Fato Alocação DEPRO fisicamente construído (Sprint 4.6): 10.937 linhas, gabarito pré-cálculo (11.466 − 914 + 385) conferido exato; magnitude real do achado de 07/08/2026 quantificada em 7,97% da população (914 linhas) | Sprint 4.6 |
| 06/09/2026 | Ausência de `id_servidor_portal` confirmada nas 3 fontes DEPRO via schema real — contradiz afirmação do ADR-009. Correção formal do ADR-009 registrada como pendência de fechamento da sprint | Sprint 4.6 |
| 03/10/2026 | Fato Capacitação ENAP revalidado e fisicamente construído na Fase 4 (Sprint 4.7): grão de `cod_matricula` (Sprint 3.5) descartado, provado hash colidente, 172 grupos em 19,3M linhas; novo grão de 4 colunas (`codigo_pessoa + cod_curso + cod_turma + dt_matricula`) fecha 100% em população completa; `situacao_matricula` recodificada em 4 categorias (não 3), separando `Reprovado` de `Evadido`; `modalidade_turma` removida do fato por já existir em `dim_curso_enap` | Sprint 4.7 — `fct_enap_capacitacao` materializado, 19.346.163 linhas, 14/14 testes dbt aprovados |
| 27/12/2026 | Correção da recodificação de `situacao_matricula` em `fct_enap_capacitacao`: `Não Concluído` passa de `Evadido` para a nova categoria `Em Andamento`, conforme o dicionário oficial da Escola Virtual de Governo; `situacao_matricula` passa a ter 5 categorias | Correção pós-Sprint 4.7 — 19.346.163 linhas (inalterado), 14/14 testes dbt aprovados; 47.418 matrículas reclassificadas |
| 27/12/2026 | Ponte Capacitação × Mês **não construída**; pendência de 07/08/2026 encerrada com decisão documentada | Sprint 4.8 — `dt_fim` é janela individual e não data de conclusão; escala (40.635 turmas) não exige materialização; nenhum edital pede estoque mensal em ENAP; janela de inscrição identificada como atributo da turma |
| 31/12/2026 | `dim_turma_enap` construída (40.635 turmas; `select distinct` sobre `stg_enap__capacitacao`); `cod_turma` do `fct_enap_capacitacao` passa de atributo degenerado a FK | Sprint 4.8 (nova) — `cod_turma` único e com `cod_curso`/`nome_turma`/`modalidade_turma` constantes e completos em população completa; janela de inscrição constante por turma e até então ausente da Ouro; `dt_inicio`/`dt_fim` são da matrícula |
| 31/12/2026 | Pendências documentais encerradas: sentinela `-11` ausente em `stg_siape__remuneracao` (0 em 68.693.256 linhas) e em `stg_siape__afastamentos`; regra de tratamento de sigilo (`is_sigiloso`) já implementada em `dim_servidor`; correção do ADR-009 já registrada na revisão de 06/09/2026; seções 3.3 e 3.4 detalhadas | Revisão documental de fechamento da Sprint 4.8 |
| 31/12/2026 | Dimensões da Ouro passam de `view` para `table`; `nome_turma` retirado do `fct_enap_capacitacao`; marts sem particionamento nem clustering por enquanto | Sprint 4.9 (ADR-018): as 8 dimensões somam 0,51 GiB; `nome_turma` segue acessível pela `dim_turma_enap`; fato mantém 19.346.163 linhas, 15/15 testes dbt aprovados |