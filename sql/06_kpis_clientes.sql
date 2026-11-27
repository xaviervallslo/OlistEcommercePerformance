/* ============================================================================
   Script 06 - KPIs de clientes: recurrencia y tiempo entre compras
   DEFINICIONES (supuestos nuestros):
   - Cliente = customer_unique_id con al menos un pedido valido.
     (customer_id NO sirve: Olist genera uno nuevo en cada pedido.)
   - "2 o mas pedidos" = cliente con dos o mas pedidos distintos.
   - TASA DE RECOMPRA (KPI principal) = cliente con compras en DOS O MAS DIAS
     DISTINTOS (los pedidos del mismo dia cuentan como una sola compra).
     Resultado: 2.064 de 94.983 = 2,17 %. Los segundos pedidos del mismo dia
     (869) son casi todos dentro de la primera hora (836): probables compras
     divididas.
   CAUTELA: el dataset termina en ago-2018; los clientes captados al final
   tuvieron poco tiempo para volver (la distribucion de tiempos se sesga a la baja).
   La segmentacion RFM, las cohortes y el CLV estan en notebooks/03_analisis_clientes.py (Fase 5).
   ============================================================================ */
USE OlistEcommerce;
GO

-- 1) Distribucion de clientes segun su numero de pedidos
--    Resultado: 94.983 clientes; 92.096 (96,96 %) con un pedido; 2.887 con 2 o mas
WITH c AS (
    SELECT customer_unique_id,
           COUNT(DISTINCT order_id) AS pedidos,
           SUM(price)               AS gasto
    FROM dbo.vw_items_validos
    GROUP BY customer_unique_id
)
SELECT pedidos,
       COUNT(*)                                                         AS clientes,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2))   AS pct_clientes,
       SUM(gasto)                                                       AS ingreso,
       CAST(100.0 * SUM(gasto) / SUM(SUM(gasto)) OVER () AS DECIMAL(5,2)) AS pct_ingreso
FROM c
GROUP BY pedidos
ORDER BY pedidos;
GO

-- 2) Tiempo entre la primera y la segunda compra
WITH p AS (
    SELECT customer_unique_id, order_id,
           MIN(order_purchase_timestamp) AS fecha
    FROM dbo.vw_items_validos
    GROUP BY customer_unique_id, order_id
),
r AS (
    SELECT customer_unique_id, fecha,
           ROW_NUMBER() OVER (PARTITION BY customer_unique_id ORDER BY fecha) AS rn
    FROM p
),
d AS (
    SELECT a.customer_unique_id,
           DATEDIFF(DAY,    a.fecha, b.fecha) AS dias,
           DATEDIFF(MINUTE, a.fecha, b.fecha) AS minutos
    FROM r a
    JOIN r b ON b.customer_unique_id = a.customer_unique_id
            AND a.rn = 1 AND b.rn = 2
)
SELECT * INTO #d FROM d;

-- 2.1 Por tramos (resultado: 869 / 600 / 503 / 423 / 492 = 2.887)
SELECT CASE WHEN dias = 0   THEN '0. mismo dia'
            WHEN dias <= 30  THEN '1. 1 a 30 dias'
            WHEN dias <= 90  THEN '2. 31 a 90 dias'
            WHEN dias <= 180 THEN '3. 91 a 180 dias'
            ELSE                  '4. mas de 180 dias' END AS tramo,
       COUNT(*) AS clientes,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS pct
FROM #d
GROUP BY CASE WHEN dias = 0   THEN '0. mismo dia'
              WHEN dias <= 30  THEN '1. 1 a 30 dias'
              WHEN dias <= 90  THEN '2. 31 a 90 dias'
              WHEN dias <= 180 THEN '3. 91 a 180 dias'
              ELSE                  '4. mas de 180 dias' END
ORDER BY tramo;

-- 2.2 Media y mediana sin las compras del mismo dia (resultado: 2.018 clientes, media 115,6, mediana 75)
SELECT DISTINCT
       COUNT(*) OVER ()                                          AS clientes,
       CAST(AVG(dias * 1.0) OVER () AS DECIMAL(7,1))             AS media_dias,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY dias) OVER () AS mediana_dias
FROM #d
WHERE dias > 0;

-- 2.3 Segundos pedidos en la primera hora (resultado: 836 de 2.887)
SELECT SUM(CASE WHEN minutos <= 60 THEN 1 ELSE 0 END) AS segundo_pedido_en_1_hora,
       COUNT(*)                                        AS recurrentes_totales
FROM #d;

-- 2.4 TASA DE RECOMPRA (compras en 2 o mas dias distintos).
--     Resultado calculado en Python: 2.064 clientes = 2,17 %; verificarlo al ejecutar.
--     (Una version anterior daba 2,12 %: solo contaba a quien hacia su SEGUNDO
--     pedido en un dia posterior, por construccion era un minimo.)
WITH dias AS (
    SELECT customer_unique_id,
           COUNT(DISTINCT CAST(order_purchase_timestamp AS DATE)) AS dias_compra
    FROM dbo.vw_items_validos
    GROUP BY customer_unique_id
)
SELECT SUM(CASE WHEN dias_compra >= 2 THEN 1 ELSE 0 END)           AS clientes_recompra,
       COUNT(*)                                                    AS clientes_totales,
       CAST(100.0 * SUM(CASE WHEN dias_compra >= 2 THEN 1 ELSE 0 END)
            / COUNT(*) AS DECIMAL(5,2))                            AS tasa_recompra_pct
FROM dias;

DROP TABLE #d;
GO
