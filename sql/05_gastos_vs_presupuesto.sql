-- Gasto real vs. presupuesto por categoría, centro de costo y mes.
-- 1) Se usa UNA versión del presupuesto (Budget). Budget, Forecast Q1 y Forecast Q2 son
--    versiones del mismo presupuesto: sumarlas lo triplica.
-- 2) Cada tabla se agrupa ANTES del JOIN, para que cruce una fila con una fila.
--    Si se cruza detalle con detalle, cada gasto se repite por cada línea de presupuesto.
CREATE OR REPLACE VIEW gasto_vs_presupuesto AS
WITH gastos_clean AS (
    SELECT
        CASE 
            WHEN TRIM(LOWER(categoria)) IN ('admin','administracion','administración') 
                 THEN 'administración'
            WHEN TRIM(LOWER(categoria)) IN ('af','activo fijo','activo_fijo') 
                 THEN 'activo fijo'
            ELSE TRIM(LOWER(categoria))
        END AS categoria,
        REPLACE(TRIM(LOWER(centro_costo)), '-', '') AS centro_costo,
        DATE_TRUNC('month', fecha) AS mes,
        monto
    FROM gastos
),
presupuesto_clean AS (
    SELECT
        CASE 
            WHEN TRIM(LOWER(categoria)) IN ('admin','administracion','administración','adminsitracion') 
                 THEN 'administración'
            WHEN TRIM(LOWER(categoria)) IN ('af','activo fijo','activo_fijo') 
                 THEN 'activo fijo'
            ELSE TRIM(LOWER(categoria))
        END AS categoria,
        REPLACE(TRIM(LOWER(centro_costo)), '-', '') AS centro_costo,
        DATE_TRUNC('month', fecha) AS mes,
        monto_presupuestado
    FROM presupuesto
    WHERE version_presupuesto = 'Budget'
),
gasto_mensual AS (
    SELECT categoria, centro_costo, mes, SUM(monto) AS gasto_total
    FROM gastos_clean
    GROUP BY categoria, centro_costo, mes
),
presupuesto_mensual AS (
    SELECT categoria, centro_costo, mes, SUM(monto_presupuestado) AS presupuesto
    FROM presupuesto_clean
    WHERE centro_costo NOT IN ('ti999', 'mk0123', 'tec1213') -- centros fantasma excluidos
    GROUP BY categoria, centro_costo, mes
)
SELECT
    g.categoria,
    g.centro_costo,
    g.mes,
    g.gasto_total,
    p.presupuesto,                                   -- NULL = centro sin presupuesto
    g.gasto_total - p.presupuesto AS diferencia,
    ROUND((g.gasto_total - p.presupuesto) / NULLIF(p.presupuesto, 0) * 100, 2) AS desviacion_pct
FROM gasto_mensual g
LEFT JOIN presupuesto_mensual p
    ON g.categoria = p.categoria
    AND g.centro_costo = p.centro_costo
    AND g.mes = p.mes;

SELECT *
FROM gasto_vs_presupuesto
ORDER BY diferencia DESC NULLS LAST;
