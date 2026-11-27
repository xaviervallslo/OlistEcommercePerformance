/* ============================================================================
   Script 05 - KPIs comerciales y de producto
   Requisito: scripts 01 a 04 ejecutados.
   Periodo para analisis temporales (decision cerrada): ene-2017 a ago-2018.
   Se excluye 2016 (arranque, 329 pedidos) y sep-oct 2018 (16 y 4 pedidos: el
   dataset se corta). Totales, categorias, estados y productos usan todo el periodo.
   Importes en reales brasileños (moneda del dataset).
   ============================================================================ */
USE OlistEcommerce;
GO

-- 1) Evolucion mensual (ingreso, pedidos, ticket medio, crecimiento mensual)
WITH mensual AS (
    SELECT DATEFROMPARTS(YEAR(order_purchase_timestamp),
                         MONTH(order_purchase_timestamp), 1) AS mes,
           COUNT(DISTINCT order_id) AS pedidos,
           SUM(price)               AS ingreso
    FROM dbo.vw_items_validos
    WHERE order_purchase_timestamp >= '2017-01-01'
      AND order_purchase_timestamp <  '2018-09-01'
    GROUP BY DATEFROMPARTS(YEAR(order_purchase_timestamp),
                           MONTH(order_purchase_timestamp), 1)
)
SELECT mes, pedidos, ingreso,
       CAST(ingreso / pedidos AS DECIMAL(10,2)) AS ticket_medio,
       CAST(100.0 * (ingreso - LAG(ingreso) OVER (ORDER BY mes))
            / NULLIF(LAG(ingreso) OVER (ORDER BY mes), 0) AS DECIMAL(6,1)) AS crecimiento_mensual_pct
FROM mensual
ORDER BY mes;

-- 2) Comparacion justa: enero-agosto de 2018 frente a enero-agosto de 2017
--    Resultado: 2017 = 22.562 pedidos y 3.080.850,81 | 2018 = 53.530 y 7.341.037,41 (+138 %)
SELECT YEAR(order_purchase_timestamp) AS anio,
       COUNT(DISTINCT order_id)       AS pedidos,
       SUM(price)                     AS ingreso
FROM dbo.vw_items_validos
WHERE YEAR(order_purchase_timestamp) IN (2017, 2018)
  AND MONTH(order_purchase_timestamp) BETWEEN 1 AND 8
GROUP BY YEAR(order_purchase_timestamp)
ORDER BY anio;

-- 3) Categorias: ingreso, Pareto, precio medio y peso del envio
WITH cat AS (
    SELECT categoria,
           COUNT(DISTINCT order_id) AS pedidos,
           COUNT(*)                 AS items,
           SUM(price)               AS ingreso,
           SUM(freight_value)       AS envio
    FROM dbo.vw_items_validos
    GROUP BY categoria
)
SELECT TOP 15
       categoria, pedidos, items, ingreso,
       CAST(100.0 * ingreso / SUM(ingreso) OVER () AS DECIMAL(5,1)) AS pct_ingreso,
       CAST(100.0 * SUM(ingreso) OVER (ORDER BY ingreso DESC ROWS UNBOUNDED PRECEDING)
            / SUM(ingreso) OVER () AS DECIMAL(5,1))                 AS pct_acumulado,
       CAST(ingreso / items AS DECIMAL(8,2))                        AS precio_medio_item,
       CAST(100.0 * envio / ingreso AS DECIMAL(5,1))                AS envio_sobre_ventas_pct
FROM cat
ORDER BY ingreso DESC;

SELECT COUNT(DISTINCT categoria) AS categorias_totales                       -- 74
FROM dbo.vw_items_validos;

-- 4) Pico de noviembre de 2017, dia a dia (el 24-nov: 1.166 pedidos)
SELECT CAST(order_purchase_timestamp AS DATE) AS dia,
       COUNT(DISTINCT order_id)               AS pedidos,
       SUM(price)                             AS ingreso
FROM dbo.vw_items_validos
WHERE order_purchase_timestamp >= '2017-11-15'
  AND order_purchase_timestamp <  '2017-12-01'
GROUP BY CAST(order_purchase_timestamp AS DATE)
ORDER BY dia;

-- 5) Ventas por estado del cliente
WITH est AS (
    SELECT customer_state                     AS estado,
           COUNT(DISTINCT order_id)           AS pedidos,
           COUNT(DISTINCT customer_unique_id) AS clientes,
           SUM(price)                         AS ingreso,
           SUM(freight_value)                 AS envio
    FROM dbo.vw_items_validos
    GROUP BY customer_state
)
SELECT estado, pedidos, clientes, ingreso,
       CAST(100.0 * ingreso / SUM(ingreso) OVER () AS DECIMAL(5,1)) AS pct_ingreso,
       CAST(100.0 * SUM(ingreso) OVER (ORDER BY ingreso DESC ROWS UNBOUNDED PRECEDING)
            / SUM(ingreso) OVER () AS DECIMAL(5,1))                 AS pct_acumulado,
       CAST(ingreso / pedidos AS DECIMAL(8,2))                      AS ticket_medio,
       CAST(100.0 * envio / ingreso AS DECIMAL(5,1))                AS envio_sobre_ventas_pct
FROM est
ORDER BY ingreso DESC;

-- 6) Crecimiento por estado (ene-ago 2018 frente a ene-ago 2017)
--    Cuidado con estados pequeños: porcentajes poco fiables (ej. RR, AC).
WITH a AS (
    SELECT customer_state AS estado,
           SUM(CASE WHEN YEAR(order_purchase_timestamp) = 2017 THEN price END) AS ing_2017,
           SUM(CASE WHEN YEAR(order_purchase_timestamp) = 2018 THEN price END) AS ing_2018
    FROM dbo.vw_items_validos
    WHERE YEAR(order_purchase_timestamp) IN (2017, 2018)
      AND MONTH(order_purchase_timestamp) BETWEEN 1 AND 8
    GROUP BY customer_state
)
SELECT estado, ing_2017, ing_2018,
       CAST(100.0 * (ing_2018 - ing_2017) / NULLIF(ing_2017, 0) AS DECIMAL(7,1)) AS crecimiento_pct,
       CAST(100.0 * ing_2017 / SUM(ing_2017) OVER () AS DECIMAL(5,1))            AS cuota_2017_pct,
       CAST(100.0 * ing_2018 / SUM(ing_2018) OVER () AS DECIMAL(5,1))            AS cuota_2018_pct
FROM a
ORDER BY ing_2018 DESC;

-- 7) Origen de las ventas: estado del vendedor (SP = 64,4 % del ingreso)
SELECT TOP 10
       s.seller_state                                   AS estado_vendedor,
       COUNT(DISTINCT v.seller_id)                      AS vendedores,
       SUM(v.price)                                     AS ingreso,
       CAST(100.0 * SUM(v.price) / SUM(SUM(v.price)) OVER () AS DECIMAL(5,1)) AS pct_ingreso
FROM dbo.vw_items_validos v
JOIN dbo.sellers s ON s.seller_id = v.seller_id
GROUP BY s.seller_state
ORDER BY ingreso DESC;

-- 8) Productos: top 10, concentracion y cola larga
SELECT TOP 10
       product_id, categoria,
       COUNT(DISTINCT order_id) AS pedidos,
       COUNT(*)                 AS unidades,
       SUM(price)               AS ingreso,
       CAST(100.0 * SUM(price) / SUM(SUM(price)) OVER () AS DECIMAL(5,2)) AS pct_ingreso
FROM dbo.vw_items_validos
GROUP BY product_id, categoria
ORDER BY ingreso DESC;

WITH p AS (
    SELECT product_id, SUM(price) AS ingreso
    FROM dbo.vw_items_validos
    GROUP BY product_id
),
r AS (
    SELECT ingreso,
           ROW_NUMBER() OVER (ORDER BY ingreso DESC) AS rn,
           COUNT(*) OVER ()                          AS total
    FROM p
)
SELECT MAX(total) AS productos_vendidos,                                      -- 32.729
       CAST(100.0 * SUM(CASE WHEN rn <= total * 0.01 THEN ingreso END) / SUM(ingreso) AS DECIMAL(5,1)) AS pct_ingreso_top_1pct,   -- 24,5
       CAST(100.0 * SUM(CASE WHEN rn <= total * 0.10 THEN ingreso END) / SUM(ingreso) AS DECIMAL(5,1)) AS pct_ingreso_top_10pct,  -- 60,8
       CAST(100.0 * SUM(CASE WHEN rn <= total * 0.20 THEN ingreso END) / SUM(ingreso) AS DECIMAL(5,1)) AS pct_ingreso_top_20pct   -- 74,8
FROM r;

SELECT COUNT(*) AS productos_con_una_venta                                    -- 17.983
FROM (SELECT product_id FROM dbo.vw_items_validos
      GROUP BY product_id HAVING COUNT(*) = 1) x;
GO
