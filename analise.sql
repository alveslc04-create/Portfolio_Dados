-- ============================================================
--  ANÁLISE DE RH — SQL
--  Projeto de portfólio | Lucas Ramos Alves
--  Dataset: dados_rh.csv (100 funcionários fictícios)
--  Compatível com: PostgreSQL, MySQL 8+, SQLite
-- ============================================================

-- ── CRIAÇÃO E CARGA DA TABELA ────────────────────────────────
CREATE TABLE IF NOT EXISTS funcionarios (
    id_funcionario        INTEGER       PRIMARY KEY,
    nome                  VARCHAR(100)  NOT NULL,
    genero                CHAR(1),
    departamento          VARCHAR(50),
    cargo                 VARCHAR(80),
    salario               DECIMAL(10,2),
    data_admissao         DATE,
    data_demissao         DATE,
    status                VARCHAR(20),
    avaliacao_desempenho  DECIMAL(3,1),
    estado                CHAR(2)
);

-- Para carregar o CSV no SQLite:
-- .mode csv
-- .import dados_rh.csv funcionarios

-- Para PostgreSQL:
-- COPY funcionarios FROM '/caminho/dados_rh.csv' DELIMITER ',' CSV HEADER;


-- ============================================================
--  QUERY 1 — Visão geral dos dados
--  Objetivo: entender o tamanho e distribuição básica do dataset
-- ============================================================
SELECT
    COUNT(*)                                        AS total_funcionarios,
    COUNT(CASE WHEN status = 'Ativo'     THEN 1 END) AS ativos,
    COUNT(CASE WHEN status = 'Desligado' THEN 1 END) AS desligados,
    ROUND(AVG(salario), 2)                          AS salario_medio,
    MIN(salario)                                    AS salario_minimo,
    MAX(salario)                                    AS salario_maximo
FROM funcionarios;


-- ============================================================
--  QUERY 2 — Headcount e salário médio por departamento
--  Objetivo: identificar os maiores departamentos e sua remuneração
-- ============================================================
SELECT
    departamento,
    COUNT(*)               AS total_funcionarios,
    COUNT(CASE WHEN status = 'Ativo' THEN 1 END) AS ativos,
    ROUND(AVG(salario), 2) AS salario_medio,
    MIN(salario)           AS salario_minimo,
    MAX(salario)           AS salario_maximo
FROM funcionarios
GROUP BY departamento
ORDER BY total_funcionarios DESC;


-- ============================================================
--  QUERY 3 — Análise de equidade salarial por gênero
--  Objetivo: comparar salário médio entre homens e mulheres
--  por departamento (importante para relatórios de diversidade)
-- ============================================================
SELECT
    departamento,
    genero,
    COUNT(*)               AS funcionarios,
    ROUND(AVG(salario), 2) AS salario_medio
FROM funcionarios
WHERE status = 'Ativo'
GROUP BY departamento, genero
ORDER BY departamento, genero;


-- ============================================================
--  QUERY 4 — Taxa de turnover por departamento
--  Fórmula: (desligados / total) * 100
--  Objetivo: identificar departamentos com maior rotatividade
-- ============================================================
SELECT
    departamento,
    COUNT(*)                                             AS total,
    COUNT(CASE WHEN status = 'Desligado' THEN 1 END)    AS desligados,
    ROUND(
        COUNT(CASE WHEN status = 'Desligado' THEN 1 END) * 100.0
        / COUNT(*), 1
    )                                                    AS turnover_pct
FROM funcionarios
GROUP BY departamento
ORDER BY turnover_pct DESC;


-- ============================================================
--  QUERY 5 — Tempo médio de empresa (em meses)
--  Objetivo: medir senioridade e risco de perda de conhecimento
-- ============================================================
SELECT
    departamento,
    ROUND(
        AVG(
            -- Calcula diferença em meses entre admissão e hoje (ou demissão)
            (JULIANDAY(COALESCE(data_demissao, '2024-12-31'))
             - JULIANDAY(data_admissao)) / 30.44
        ), 1
    ) AS tempo_medio_meses,
    ROUND(
        AVG(
            (JULIANDAY(COALESCE(data_demissao, '2024-12-31'))
             - JULIANDAY(data_admissao)) / 365.25
        ), 1
    ) AS tempo_medio_anos
FROM funcionarios
GROUP BY departamento
ORDER BY tempo_medio_anos DESC;

-- Nota: para PostgreSQL substitua JULIANDAY por:
-- EXTRACT(EPOCH FROM (COALESCE(data_demissao,'2024-12-31'::date) - data_admissao))/2592000


-- ============================================================
--  QUERY 6 — Top 10 maiores salários (com ranking)
--  Objetivo: identificar os profissionais mais bem remunerados
--  Uso de window function: RANK()
-- ============================================================
SELECT
    RANK() OVER (ORDER BY salario DESC) AS ranking,
    nome,
    departamento,
    cargo,
    salario,
    status
FROM funcionarios
ORDER BY salario DESC
LIMIT 10;


-- ============================================================
--  QUERY 7 — Distribuição de avaliação de desempenho
--  Objetivo: segmentar funcionários por faixa de performance
-- ============================================================
SELECT
    CASE
        WHEN avaliacao_desempenho >= 4.5 THEN '⭐ Excelente (4.5–5.0)'
        WHEN avaliacao_desempenho >= 3.5 THEN '✅ Bom (3.5–4.4)'
        WHEN avaliacao_desempenho >= 2.5 THEN '⚠️ Regular (2.5–3.4)'
        ELSE                                  '❌ Abaixo (< 2.5)'
    END                    AS faixa_desempenho,
    COUNT(*)               AS funcionarios,
    ROUND(AVG(salario), 2) AS salario_medio
FROM funcionarios
WHERE status = 'Ativo'
GROUP BY faixa_desempenho
ORDER BY salario_medio DESC;


-- ============================================================
--  QUERY 8 — Funcionários com alto desempenho e salário abaixo
--            da média do departamento (candidatos a promoção)
--  Objetivo: cruzar performance com remuneração para apoiar RH
--  Uso de subquery correlacionada
-- ============================================================
SELECT
    f.nome,
    f.departamento,
    f.cargo,
    f.salario,
    f.avaliacao_desempenho,
    ROUND(media_dep.salario_medio, 2) AS media_departamento,
    ROUND(f.salario - media_dep.salario_medio, 2) AS diferenca
FROM funcionarios f
JOIN (
    SELECT departamento, AVG(salario) AS salario_medio
    FROM funcionarios
    WHERE status = 'Ativo'
    GROUP BY departamento
) AS media_dep ON f.departamento = media_dep.departamento
WHERE f.status = 'Ativo'
  AND f.avaliacao_desempenho >= 4.0
  AND f.salario < media_dep.salario_medio
ORDER BY f.avaliacao_desempenho DESC, diferenca ASC;


-- ============================================================
--  QUERY 9 — Admissões por trimestre (série temporal)
--  Objetivo: identificar sazonalidade nas contratações
-- ============================================================
SELECT
    STRFTIME('%Y', data_admissao)  AS ano,
    CASE
        WHEN CAST(STRFTIME('%m', data_admissao) AS INTEGER) BETWEEN 1  AND 3  THEN 'Q1'
        WHEN CAST(STRFTIME('%m', data_admissao) AS INTEGER) BETWEEN 4  AND 6  THEN 'Q2'
        WHEN CAST(STRFTIME('%m', data_admissao) AS INTEGER) BETWEEN 7  AND 9  THEN 'Q3'
        ELSE 'Q4'
    END                            AS trimestre,
    COUNT(*)                       AS admissoes
FROM funcionarios
GROUP BY ano, trimestre
ORDER BY ano, trimestre;

-- Nota: para PostgreSQL use EXTRACT(YEAR FROM data_admissao)
-- e EXTRACT(QUARTER FROM data_admissao)


-- ============================================================
--  QUERY 10 — Custo total da folha por departamento
--             com participação percentual no total
--  Objetivo: apoiar decisões de orçamento de RH
--  Uso de window function: SUM() OVER()
-- ============================================================
SELECT
    departamento,
    COUNT(*)                      AS funcionarios_ativos,
    SUM(salario)                  AS folha_mensal,
    ROUND(
        SUM(salario) * 100.0
        / SUM(SUM(salario)) OVER (), 1
    )                             AS participacao_pct,
    ROUND(SUM(salario) * 12, 2)  AS custo_anual_estimado
FROM funcionarios
WHERE status = 'Ativo'
GROUP BY departamento
ORDER BY folha_mensal DESC;


-- ============================================================
--  FIM DO ARQUIVO
--  Autor: Lucas Ramos Alves | Alveslc04@gmail.com
--  GitHub: github.com/seu-usuario/portfolio-dados
-- ============================================================
