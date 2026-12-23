-- Carga de los CSV (DuckDB). Ejecutar desde la raíz del repositorio.
-- Los CSV traen los montos como texto (" 1.070.651 ") y las fechas como dd-mm-aaaa.
-- Aquí solo se corrigen los tipos de dato; la limpieza de nombres se hace en 01_cleaning.sql.

CREATE OR REPLACE TABLE gastos AS
SELECT
    CAST(id_gasto AS INTEGER) AS id_gasto,
    CAST(STRPTIME(fecha, '%d-%m-%Y') AS DATE) AS fecha,
    centro_costo,
    categoria,
    subcategoria,
    CAST(REPLACE(TRIM(monto), '.', '') AS DECIMAL(18,2)) AS monto
FROM read_csv('data/Gastos.csv', delim = ';', header = true, all_varchar = true, normalize_names = true);

CREATE OR REPLACE TABLE presupuesto AS
SELECT
    categoria,
    centro_costo,
    CAST(STRPTIME(fecha, '%d-%m-%Y') AS DATE) AS fecha,
    CAST(REPLACE(TRIM(monto_presupuestado), '.', '') AS DECIMAL(18,2)) AS monto_presupuestado,
    TRIM(version_presupuesto) AS version_presupuesto
FROM read_csv('data/Presupuesto.csv', delim = ';', header = true, all_varchar = true, normalize_names = true);
