with fonte as(
    select distinct
        cod_turma,
        cod_curso,
        nome_turma,
        dt_inicio_inscricao,
        dt_fim_inscricao
    from {{ ref('stg_enap__capacitacao') }}
)

select
    cod_turma,
    cod_curso,
    nome_turma,
    dt_inicio_inscricao,
    dt_fim_inscricao
from fonte