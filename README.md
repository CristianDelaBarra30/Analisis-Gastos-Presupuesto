# Análisis de Gastos y Control Presupuestario

**SQL + Power BI** | Simulación de entorno real en banca

---

## Contexto del Negocio

En entornos bancarios y corporativos, el control de gastos operacionales es un proceso crítico que involucra múltiples fuentes de datos, versiones de presupuesto (Budget, Forecast Q1, Forecast Q2) y responsables distribuidos por centros de costo.

Este proyecto simula ese entorno: un dataset con los problemas de calidad de datos típicos de un sistema real, un proceso de limpieza documentado en SQL, y un dashboard de control presupuestario en Power BI orientado a la toma de decisiones.

La lógica de negocio está inspirada en procesos reales de control de gestión en banca: análisis de gastos operacionales por GMD (Personal, Administración, Activo Fijo), control por centros de costo y detección de desviaciones presupuestarias relevantes.

---

## Problema de Negocio

> **¿Qué categorías y centros de costo están desviándose del presupuesto, y cuál es el comportamiento del gasto mes a mes?**

Objetivos específicos:
1. Limpiar y estandarizar datos con errores de ingreso (inconsistencias de nomenclatura, formatos mixtos, registros mal codificados)
2. Comparar gasto real vs. presupuesto por categoría, centro de costo y mes
3. Identificar variaciones mensuales y centros de costo con mayor concentración de gasto
4. Presentar los resultados en un dashboard ejecutivo para control presupuestario

---

## Dataset

Dos tablas con **5.000 registros cada una**, generadas con errores deliberados para simular datos de producción:

### `Gastos.csv`
| Campo | Tipo | Descripción |
|---|---|---|
| id_gasto | INT | Identificador único |
| fecha | DATE | Fecha del gasto |
| centro_costo | VARCHAR | Centro de costo (con errores de formato) |
| categoria | VARCHAR | Categoría del gasto (con inconsistencias) |
| subcategoria | VARCHAR | Subcategoría (Sueldos, Bonos, Arriendos, Servicios, Equipos, Infraestructura) |
| monto | VARCHAR | Monto (con formatos mixtos: puntos de miles, espacios, sin formato) |

### `Presupuesto.csv`
| Campo | Tipo | Descripción |
|---|---|---|
| categoria | VARCHAR | Categoría presupuestada (con variantes) |
| centro_costo | VARCHAR | Centro de costo (con guiones y espacios extra) |
| fecha | DATE | Mes del presupuesto |
| monto_presupuestado | VARCHAR | Monto (con formatos mixtos) |
| version_presupuesto | VARCHAR | Budget / Forecast Q1 / Forecast Q2 |

### Errores deliberados en el dataset

Estos errores fueron introducidos intencionalmente para replicar los problemas de calidad de datos típicos de sistemas productivos:

| Tipo de error | Ejemplos encontrados |
|---|---|
| Categorías inconsistentes | `"Personal"`, `"PERSONAL"`, `"personal"`, `" Personal"` (con espacio) |
| Abreviaturas no estándar | `"AF"`, `"ACTIVO FIJO"`, `"Activo Fijo"` para la misma categoría |
| Variantes tipográficas | `"ADMIN"`, `"ADMINISTRACION"`, `"Administración"`, `"ADMINSITRACION"` |
| Centros de costo mal formateados | `"TEC-001"`, `"TEC0-01"`, `"TEC-002"`, `"MKT-001"` |
| Centros fantasma en presupuesto | `"TI999"`, `"MK0123"`, `"TEC1213"` — códigos inexistentes en gastos reales |
| Montos con formato inconsistente | `" 1.070.651 "`, `"2366064"`, `"294539"` |
| Espacios extra en campos | `" Activo Fijo "`, `"TEC002 "`, `" MKT002"` |

> **El proceso de limpieza es parte central del análisis.** Sin normalizar estas inconsistencias, los JOINs entre tablas fallan silenciosamente y los totales son incorrectos.

---

## Metodología

```
Datos brutos (CSV) → Limpieza SQL → Análisis SQL → Dashboard Power BI
```

---

## SQL — Paso a Paso

Las consultas se ejecutan en orden, desde la raíz del repositorio, en [DuckDB](https://duckdb.org). La primera, [`00_carga.sql`](sql/00_carga.sql), lee los CSV y convierte los montos (`" 1.070.651 "`) y las fechas (`dd-mm-aaaa`) de texto a número y fecha.

### 1. Limpieza y Normalización

`TRIM()` y `LOWER()` solos no son suficientes. El dataset tiene abreviaturas (`AF`, `ADMIN`) que requieren mapeo explícito. Sin esto, el JOIN entre gastos y presupuesto pierde registros sin advertencia, generando falsos positivos de desviación.

```sql
SELECT
    CASE 
        WHEN TRIM(LOWER(categoria)) IN ('admin', 'administracion', 'administración') 
             THEN 'administración'
        WHEN TRIM(LOWER(categoria)) IN ('af', 'activo fijo', 'activo_fijo', 'activo fijo') 
             THEN 'activo fijo'
        WHEN TRIM(LOWER(categoria)) IN ('personal', ' personal') 
             THEN 'personal'
        ELSE TRIM(LOWER(categoria))
    END AS categoria,
    REPLACE(TRIM(LOWER(centro_costo)), '-', '') AS centro_costo,
    CAST(monto AS DECIMAL(18,2)) AS monto,
    fecha
FROM gastos;
```

---

### 2. Gasto Total por Categoría

```sql
WITH clean AS (
    SELECT
        CASE 
            WHEN TRIM(LOWER(categoria)) IN ('admin','administracion','administración') 
                 THEN 'administración'
            WHEN TRIM(LOWER(categoria)) IN ('af','activo fijo','activo_fijo') 
                 THEN 'activo fijo'
            WHEN TRIM(LOWER(categoria)) IN ('personal',' personal') 
                 THEN 'personal'
            ELSE TRIM(LOWER(categoria))
        END AS categoria,
        CAST(monto AS DECIMAL(18,2)) AS monto
    FROM gastos
)
SELECT 
    categoria,
    SUM(monto) AS gasto_total
FROM clean
GROUP BY categoria
ORDER BY gasto_total DESC;
```

---

### 3. Variaciones Mes a Mes

CTEs encadenadas con `LAG()` para comparar cada mes con el anterior por categoría. `PARTITION BY categoria` asegura que la ventana se reinicie para cada categoría independientemente.

```sql
WITH clean AS (
    SELECT
        CASE 
            WHEN TRIM(LOWER(categoria)) IN ('admin','administracion','administración') 
                 THEN 'administración'
            WHEN TRIM(LOWER(categoria)) IN ('af','activo fijo','activo_fijo') 
                 THEN 'activo fijo'
            ELSE TRIM(LOWER(categoria))
        END AS categoria,
        fecha,
        CAST(monto AS DECIMAL(18,2)) AS monto
    FROM gastos
),
gasto_mensual AS (
    SELECT 
        categoria,
        DATE_TRUNC('month', fecha) AS mes,
        SUM(monto) AS gasto_mensual
    FROM clean
    GROUP BY categoria, DATE_TRUNC('month', fecha)
),
base AS (
    SELECT 
        categoria,
        mes,
        gasto_mensual,
        LAG(gasto_mensual) OVER (
            PARTITION BY categoria 
            ORDER BY mes
        ) AS gasto_mes_anterior
    FROM gasto_mensual
)
SELECT *,
    gasto_mensual - gasto_mes_anterior AS variacion_absoluta,
    CASE 
        WHEN gasto_mes_anterior IS NULL OR gasto_mes_anterior = 0 THEN NULL
        ELSE ROUND((gasto_mensual - gasto_mes_anterior) / gasto_mes_anterior * 100, 2)
    END AS variacion_porcentual
FROM base
ORDER BY categoria, mes;
```

---

### 4. Ranking de Centros de Costo

`RANK()` sobre `SUM()` agrupa primero y luego rankea. Se elige `RANK()` sobre `DENSE_RANK()` porque ante empates, la posición real importa más que la secuencia continua.

```sql
WITH clean AS (
    SELECT
        REPLACE(TRIM(LOWER(centro_costo)), '-', '') AS centro_costo,
        CAST(monto AS DECIMAL(18,2)) AS monto
    FROM gastos
),
ranking AS (
    SELECT 
        centro_costo,
        SUM(monto) AS gasto_total,
        RANK() OVER (ORDER BY SUM(monto) DESC) AS ranking
    FROM clean
    GROUP BY centro_costo
)
SELECT *
FROM ranking
WHERE ranking <= 10;
```

---

### 5. Gasto Real vs. Presupuesto

Tres decisiones evitan resultados erróneos:

- **Una sola versión del presupuesto (`Budget`).** Forecast Q1 y Q2 son actualizaciones del mismo presupuesto; sumarlas lo triplica.
- **Agrupar antes del JOIN.** Ambas tablas tienen varias líneas por categoría, centro y mes. Al cruzar detalle con detalle, cada gasto se repite por cada línea de presupuesto. Al agrupar primero, se cruza una fila con una fila.
- **Sin presupuesto no es presupuesto cero.** El `LEFT JOIN` conserva todo el gasto, y los centros sin presupuesto quedan en `NULL` para no mostrarlos como sobregasto.

Después de limpiar ambas tablas (igual que en los pasos anteriores):

```sql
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
```

Control de calidad: la suma de `gasto_total` en el resultado debe ser igual al gasto de la tabla original (12.768.859.692).

Consulta completa en [`05_gastos_vs_presupuesto.sql`](sql/05_gastos_vs_presupuesto.sql). El resumen por categoría está en [`06_resumen_desviacion.sql`](sql/06_resumen_desviacion.sql).

---

## Resultados

Solo 6 de los 20 centros de costo tienen presupuesto. La desviación se calcula sobre esos 6, para comparar los mismos centros en ambos lados.

| Cobertura | Centros | Gasto (millones) |
|---|---:|---:|
| Con presupuesto | 6 | $3.832 |
| Sin presupuesto | 14 | $8.937 |
| **Total** | **20** | **$12.769** |

Desviación en los 6 centros con presupuesto (versión Budget, en millones):

| Categoría | Gasto | Presupuesto | Diferencia | Desviación |
|---|---:|---:|---:|---:|
| Activo Fijo | $1.252 | $851 | $402 | 47,2% |
| Administración | $1.257 | $1.159 | $98 | 8,5% |
| Personal | $1.323 | $2.367 | -$1.045 | -44,1% |
| **Total** | **$3.832** | **$4.377** | **-$545** | **-12,4%** |

---

## Dashboard Power BI

> **Nota:** el `.pbix` y las imágenes son de una versión anterior, que sumaba las tres versiones del presupuesto. Sus cifras de presupuesto y desviación están en corrección; las vigentes son las de la sección Resultados. Las consultas y medidas corregidas están en [`powerbi/`](powerbi/).

![Dashboard](visuals/dashboard.gif)

Vista ejecutiva de una página:

- **KPIs superiores:** gasto, presupuesto, diferencia y % de desviación
- **Gasto vs. presupuesto por categoría**
- **Tendencia mensual** de gasto y presupuesto
- **Top centros de costo** por gasto
- **Filtros interactivos** por centro de costo y categoría

---

## Hallazgos y Decisiones de Negocio

| Hallazgo | Implicancia para el negocio |
|---|---|
| 14 de 20 centros, con el 70% del gasto, no tienen presupuesto | Es el primer punto a resolver: sin presupuesto cargado no hay control posible sobre ese gasto |
| En los 6 centros con presupuesto, el gasto está 12,4% por debajo | El total esconde diferencias grandes y opuestas entre categorías |
| Personal: 44,1% bajo presupuesto ($1.045 millones) | Revisar con el área si hay vacantes sin cubrir, cargos diferidos o un presupuesto sobrestimado |
| Activo Fijo: 47,2% sobre presupuesto ($402 millones) | Mayor sobregasto: revisar compras no planificadas o reasignaciones |
| Los 3 centros con más gasto (mkt004, tec001, ope002) suman el 16% del total | El gasto está repartido de forma pareja entre los 20 centros; no hay concentración |
| Mayor gasto mensual en octubre ($1.146 millones) y agosto ($1.141 millones) | Con un solo año de datos no se puede afirmar que sea estacional |
| 3 centros fantasma en presupuesto | TI999, MK0123 y TEC1213 no existen en gastos reales: corregir en el sistema fuente |

---

## Limitaciones del Análisis

Estas limitaciones son importantes para interpretar correctamente los resultados:

- **Dataset simulado:** los datos fueron generados con errores deliberados para practicar limpieza, no provienen de un sistema productivo real. Los montos y proporciones no reflejan ninguna empresa real.
- **Sin ajuste por inflación:** los montos se comparan en términos nominales. En un análisis real, las variaciones deberían ajustarse por IPC para períodos superiores a un año.
- **Sin dimensión de tipo de cambio:** el dataset no incluye gastos en moneda extranjera (USD/EUR), que en entornos bancarios reales son parte relevante del control.
- **Versión del presupuesto:** se compara contra Budget, el presupuesto original. En una empresa se usaría la versión vigente según la política de cada período.
- **Presupuesto parcial:** 14 de los 20 centros de costo no tienen presupuesto, por lo que la desviación no representa el gasto total.
- **Varias líneas de presupuesto por centro, categoría y mes:** se interpretan como partidas distintas y se suman.
- **Sin contexto organizacional:** los centros de costo son códigos genéricos. En un análisis real, estarían mapeados a áreas, responsables y jerarquías organizacionales.

---

## Próximos Pasos

Mejoras planificadas para versiones futuras del proyecto:

- **Migración a Python (pandas):** replicar el proceso de limpieza y análisis en un notebook Jupyter para portabilidad y reproducibilidad
- **Modelo dimensional:** rediseñar el dataset con tabla de hechos y dimensiones (dim_centro_costo, dim_categoria, dim_fecha) para mejorar el modelado en Power BI
- **Forecast simple:** agregar proyección de cierre anual basada en tendencia del gasto acumulado vs. presupuesto restante
- **Automatización:** simular el pipeline completo con un job programado (similar a los jobs programados que desarrollé en Databricks)

---

## Estructura del Repositorio

```
├── data/
│   ├── Gastos.csv
│   ├── Presupuesto.csv
│   └── Visualizador_gastos vs presupuestos.pbix
├── powerbi/
│   ├── Gastos.m
│   ├── Presupuesto.m
│   └── medidas.dax
├── sql/
│   ├── 00_carga.sql
│   ├── 01_cleaning.sql
│   ├── 02_gasto_total.sql
│   ├── 03_variaciones.sql
│   ├── 04_ranking_centros.sql
│   ├── 05_gastos_vs_presupuesto.sql
│   └── 06_resumen_desviacion.sql
├── visuals/
│   ├── dashboard.gif
│   ├── dashboard_power_bi.png
│   └── Gasto_por_categorias.png
└── README.md
```

---

## Stack Técnico

- **SQL** — probado en DuckDB; en otros motores hay que adaptar la carga y las funciones de fecha
- **Power BI** — modelado de datos, DAX básico, dashboard ejecutivo con filtros interactivos
- **Excel** — generación del dataset y validación de resultados

---

*Proyecto de portafolio | Cristian De La Barra Díaz — Finance Data Analyst*
*linkedin.com/in/cristian-de-la-barra · github.com/CristianDelaBarra30*
