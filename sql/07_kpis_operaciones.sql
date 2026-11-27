/* ============================================================================
   Script 07 - KPIs de operaciones: entregas, retrasos, valoraciones, vendedores
   Requisito: vistas del script 04.
   Solo pedidos entregados (96.470). ENTREGA TARDIA = dia de entrega posterior
   al dia estimado. Los datos NO identifican al transportista.
   ============================================================================ */
USE OlistEcommerce;
GO

-- 1) Indicadores generales (resultado: 96.470 entregados, 6.534 tardios = 6,8 %)
SELECT COUNT(*)                                       AS pedidos_entregados,
       SUM(tarde)                                     AS pedidos_tarde,
       CAST(100.0 * SUM(tarde) / COUNT(*) AS DECIMAL(5,1)) AS pct_tarde
FROM dbo.vw_entregas;

-- 1.1 Medias etiquetadas (una cifra por fila, para evitar confusiones de orden)
--     Resultado: entrega 12,5 dias | plazo estimado 24,4 | retraso medio de tardios 10,6
SELECT 'media_dias_entrega' AS metrica,
       CAST(AVG(dias_entrega * 1.0) AS DECIMAL(6,1)) AS valor
FROM dbo.vw_entregas
UNION ALL
SELECT 'media_dias_plazo_estimado', CAST(AVG(dias_estimados * 1.0) AS DECIMAL(6,1))
FROM dbo.vw_entregas
UNION ALL
SELECT 'media_dias_retraso_solo_tardias', CAST(AVG(dias_retraso * 1.0) AS DECIMAL(6,1))
FROM dbo.vw_entregas WHERE tarde = 1;

-- 1.2 Medianas (entrega: mediana 10 y p90 23; retraso de tardios: mediana 7)
SELECT DISTINCT
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY dias_entrega) OVER () AS mediana_dias_entrega,
       PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY dias_entrega) OVER () AS p90_dias_entrega
FROM dbo.vw_entregas;

SELECT DISTINCT
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY dias_retraso) OVER () AS mediana_retraso_tardias
FROM dbo.vw_entregas WHERE tarde = 1;

-- 1.3 Control de calidad: entregas anteriores a la compra (resultado: 0)
SELECT SUM(CASE WHEN dias_entrega < 0 THEN 1 ELSE 0 END) AS entrega_antes_de_compra
FROM dbo.vw_entregas;

-- 2) Retrasos por mes de compra (picos: nov-2017 12,4 %, feb-2018 14,1 %, mar-2018 19,0 %)
SELECT DATEFROMPARTS(YEAR(order_purchase_timestamp), MONTH(order_purchase_timestamp), 1) AS mes,
       COUNT(*) AS entregados,
       CAST(100.0 * SUM(tarde) / COUNT(*) AS DECIMAL(5,1)) AS pct_tarde
FROM dbo.vw_entregas
WHERE order_purchase_timestamp >= '2017-01-01'
  AND order_purchase_timestamp <  '2018-09-01'
GROUP BY DATEFROMPARTS(YEAR(order_purchase_timestamp), MONTH(order_purchase_timestamp), 1)
ORDER BY mes;

-- 3) Retrasos por estado de cliente: total frente a feb-mar 2018
--    Desconfiar de los porcentajes de estados con pocos pedidos.
SELECT customer_state AS estado,
       COUNT(*) AS entregados,
       CAST(100.0 * SUM(tarde) / COUNT(*) AS DECIMAL(5,1)) AS pct_tarde,
       SUM(CASE WHEN order_purchase_timestamp >= '2018-02-01'
                 AND order_purchase_timestamp <  '2018-04-01' THEN 1 ELSE 0 END) AS entregados_feb_mar_18,
       CAST(100.0 * SUM(CASE WHEN order_purchase_timestamp >= '2018-02-01'
                              AND order_purchase_timestamp <  '2018-04-01' THEN tarde ELSE 0 END)
            / NULLIF(SUM(CASE WHEN order_purchase_timestamp >= '2018-02-01'
                               AND order_purchase_timestamp <  '2018-04-01' THEN 1 ELSE 0 END), 0)
            AS DECIMAL(5,1)) AS pct_tarde_feb_mar_18
FROM dbo.vw_entregas
GROUP BY customer_state
ORDER BY pct_tarde DESC;

-- 4) Retraso y valoracion (a tiempo: 4,29 y 9,3 % malas | tarde: 2,27 y 62,4 %)
--    MALA VALORACION = puntuacion 1 o 2 (definicion nuestra).
SELECT e.tarde,
       COUNT(*)                                            AS pedidos_con_review,
       CAST(AVG(r.review_score * 1.0) AS DECIMAL(4,2))     AS puntuacion_media,
       CAST(100.0 * SUM(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END)
            / COUNT(*) AS DECIMAL(5,1))                    AS pct_malas
FROM dbo.vw_entregas e
JOIN dbo.vw_review_pedido r ON r.order_id = e.order_id
GROUP BY e.tarde;

SELECT CASE WHEN e.tarde = 0          THEN '0. a tiempo'
            WHEN e.dias_retraso <= 3  THEN '1. 1 a 3 dias tarde'
            WHEN e.dias_retraso <= 7  THEN '2. 4 a 7 dias tarde'
            WHEN e.dias_retraso <= 14 THEN '3. 8 a 14 dias tarde'
            ELSE                           '4. mas de 14 dias tarde' END AS tramo,
       COUNT(*)                                            AS pedidos_con_review,
       CAST(AVG(r.review_score * 1.0) AS DECIMAL(4,2))     AS puntuacion_media,
       CAST(100.0 * SUM(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END)
            / COUNT(*) AS DECIMAL(5,1))                    AS pct_malas
FROM dbo.vw_entregas e
JOIN dbo.vw_review_pedido r ON r.order_id = e.order_id
GROUP BY CASE WHEN e.tarde = 0          THEN '0. a tiempo'
              WHEN e.dias_retraso <= 3  THEN '1. 1 a 3 dias tarde'
              WHEN e.dias_retraso <= 7  THEN '2. 4 a 7 dias tarde'
              WHEN e.dias_retraso <= 14 THEN '3. 8 a 14 dias tarde'
              ELSE                           '4. mas de 14 dias tarde' END
ORDER BY tramo;

SELECT COUNT(*) AS entregados_sin_review                                      -- 646
FROM dbo.vw_entregas e
WHERE NOT EXISTS (SELECT 1 FROM dbo.vw_review_pedido r WHERE r.order_id = e.order_id);

-- 5) Vendedores (un pedido se atribuye a cada vendedor que participa;
--    solo 1.278 de 98.666 pedidos tienen varios vendedores)
SELECT SUM(CASE WHEN n > 1 THEN 1 ELSE 0 END) AS pedidos_con_varios_vendedores,
       COUNT(*)                               AS pedidos_totales
FROM (SELECT order_id, COUNT(DISTINCT seller_id) AS n
      FROM dbo.order_items GROUP BY order_id) x;

SELECT so.seller_id,
       s.seller_state,
       COUNT(*)                                             AS pedidos,
       SUM(e.tarde)                                         AS tardios,
       CAST(100.0 * SUM(e.tarde) / COUNT(*) AS DECIMAL(5,1)) AS pct_tarde,
       CAST(AVG(r.review_score * 1.0) AS DECIMAL(4,2))      AS puntuacion_media
INTO #v
FROM (SELECT DISTINCT order_id, seller_id FROM dbo.order_items) so
JOIN dbo.vw_entregas e ON e.order_id  = so.order_id
JOIN dbo.sellers s     ON s.seller_id = so.seller_id
LEFT JOIN dbo.vw_review_pedido r ON r.order_id = so.order_id
GROUP BY so.seller_id, s.seller_state;

-- Top 10 por numero de pedidos tardios (todos de SP, grandes)
SELECT TOP 10 seller_id, seller_state, pedidos, tardios, pct_tarde, puntuacion_media
FROM #v ORDER BY tardios DESC;

-- Top 10 por porcentaje, con al menos 50 pedidos (entre 17 % y 30 %)
SELECT TOP 10 seller_id, seller_state, pedidos, tardios, pct_tarde, puntuacion_media
FROM #v WHERE pedidos >= 50 ORDER BY pct_tarde DESC;

-- Concentracion: 2.970 vendedores con entregas; los 20 con mas retrasos = 24,6 %
WITH r AS (
    SELECT tardios, ROW_NUMBER() OVER (ORDER BY tardios DESC) AS rn FROM #v
)
SELECT COUNT(*)                                                   AS vendedores_con_entregas,
       SUM(tardios)                                               AS retrasos_totales_atribuidos,
       CAST(100.0 * SUM(CASE WHEN rn <= 20 THEN tardios END)
            / SUM(tardios) AS DECIMAL(5,1))                       AS pct_retrasos_top20_vendedores
FROM r;

DROP TABLE #v;
GO

-- 6) ¿Retraso del vendedor o del transporte?
--    RECOGIDA FUERA DE PLAZO (supuesto): el transportista recoge el paquete en
--    un dia posterior a la fecha limite de envio del vendedor (se usa el limite
--    mas tardio del pedido). Resultado: 22,3 % de los pedidos tardios frente a 4,6 %
--    de los puntuales; tiempo extra de los tardios: 87 % en el transporte.
WITH lim AS (
    SELECT order_id, MAX(shipping_limit_date) AS limite
    FROM dbo.order_items
    GROUP BY order_id
)
SELECT e.tarde,
       COUNT(*) AS pedidos,
       SUM(CASE WHEN CAST(o.order_delivered_carrier_date AS DATE)
                     > CAST(l.limite AS DATE) THEN 1 ELSE 0 END) AS recogida_fuera_de_plazo,
       CAST(100.0 * SUM(CASE WHEN CAST(o.order_delivered_carrier_date AS DATE)
                                  > CAST(l.limite AS DATE) THEN 1 ELSE 0 END)
            / COUNT(*) AS DECIMAL(5,1)) AS pct_recogida_fuera_de_plazo
FROM dbo.vw_entregas e
JOIN dbo.orders o ON o.order_id = e.order_id
JOIN lim l        ON l.order_id = e.order_id
WHERE o.order_delivered_carrier_date IS NOT NULL
GROUP BY e.tarde;

SELECT e.tarde,
       CAST(AVG(DATEDIFF(DAY, o.order_purchase_timestamp, o.order_delivered_carrier_date) * 1.0)
            AS DECIMAL(5,1)) AS dias_hasta_recogida,
       CAST(AVG(DATEDIFF(DAY, o.order_delivered_carrier_date, o.order_delivered_customer_date) * 1.0)
            AS DECIMAL(5,1)) AS dias_transporte
FROM dbo.vw_entregas e
JOIN dbo.orders o ON o.order_id = e.order_id
WHERE o.order_delivered_carrier_date IS NOT NULL
GROUP BY e.tarde;

-- 7) Desglose mensual: recogida, transporte, plazo prometido y % tardios
--    CAUTELA: los pedidos de los ultimos meses aun en camino no estan incluidos
--    (solo entregados), lo que puede sesgar a la baja jun-ago 2018.
SELECT DATEFROMPARTS(YEAR(o.order_purchase_timestamp),
                     MONTH(o.order_purchase_timestamp), 1) AS mes,
       COUNT(*) AS pedidos,
       CAST(AVG(DATEDIFF(DAY, o.order_purchase_timestamp, o.order_delivered_carrier_date) * 1.0)
            AS DECIMAL(5,1)) AS dias_hasta_recogida,
       CAST(AVG(DATEDIFF(DAY, o.order_delivered_carrier_date, o.order_delivered_customer_date) * 1.0)
            AS DECIMAL(5,1)) AS dias_transporte,
       CAST(AVG(DATEDIFF(DAY, o.order_purchase_timestamp, o.order_estimated_delivery_date) * 1.0)
            AS DECIMAL(5,1)) AS dias_plazo_estimado,
       CAST(100.0 * SUM(e.tarde) / COUNT(*) AS DECIMAL(5,1)) AS pct_tarde
FROM dbo.vw_entregas e
JOIN dbo.orders o ON o.order_id = e.order_id
WHERE o.order_delivered_carrier_date IS NOT NULL
  AND o.order_purchase_timestamp >= '2017-01-01'
  AND o.order_purchase_timestamp <  '2018-09-01'
GROUP BY DATEFROMPARTS(YEAR(o.order_purchase_timestamp),
                       MONTH(o.order_purchase_timestamp), 1)
ORDER BY mes;
GO
