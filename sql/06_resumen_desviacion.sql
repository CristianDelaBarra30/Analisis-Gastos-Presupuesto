-- Resumen de la desviación. Usa la vista creada en 05_gastos_vs_presupuesto.sql.

-- a) Cobertura: cuánto gasto tiene presupuesto con qué compararse
SELECT
    CASE WHEN presupuesto IS NULL THEN 'sin presupuesto' ELSE 'con presupuesto' END AS cobertura,
    COUNT(DISTINCT centro_costo) AS centros_costo,
    SUM(gasto_total) AS gasto_total
FROM gasto_vs_presupuesto
GROUP BY 1
ORDER BY 1;

-- b) Desviación por categoría y total, solo donde existe presupuesto
SELECT
    COALESCE(categoria, 'TOTAL') AS categoria,
    SUM(gasto_total) AS gasto,
    SUM(presupuesto) AS presupuesto,
    SUM(diferencia) AS diferencia,
    ROUND(SUM(diferencia) / SUM(presupuesto) * 100, 2) AS desviacion_pct
FROM gasto_vs_presupuesto
WHERE presupuesto IS NOT NULL
GROUP BY ROLLUP (categoria)
ORDER BY GROUPING(categoria), categoria;
