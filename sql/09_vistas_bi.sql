/* ============================================================================
   Script 09 - Vistas para Power BI (tablas de hechos del modelo)
   Requisito: vistas del script 04 (vw_items_validos, vw_entregas, vw_review_pedido).
   Las reglas de negocio NO se recalculan en Power BI: viven en SQL.
   - vw_bi_pedidos : una fila por pedido valido (98.199). order_id es unico, por lo
                     que la relacion Pedidos -> Items es de uno a varios.
   - vw_bi_items   : una fila por item vendido (112.101), con categoria y estado
                     del vendedor.
   Se usan dos tablas separadas para no repetir el ingreso del pedido en cada item.
   ============================================================================ */
USE OlistEcommerce;
GO

CREATE OR ALTER VIEW dbo.vw_bi_pedidos AS
SELECT v.order_id,
       v.customer_unique_id,
       v.customer_state,
       CAST(MIN(v.order_purchase_timestamp) AS DATE) AS fecha_pedido,
       SUM(v.price)                                  AS ingreso,
       SUM(v.freight_value)                          AS envio,
       COUNT(*)                                      AS items,
       e.tarde,
       e.dias_entrega,
       e.dias_estimados,
       e.dias_retraso,
       r.review_score
FROM dbo.vw_items_validos v
LEFT JOIN dbo.vw_entregas      e ON e.order_id = v.order_id
LEFT JOIN dbo.vw_review_pedido r ON r.order_id = v.order_id
GROUP BY v.order_id, v.customer_unique_id, v.customer_state,
         e.tarde, e.dias_entrega, e.dias_estimados, e.dias_retraso,
         r.review_score;
GO

CREATE OR ALTER VIEW dbo.vw_bi_items AS
SELECT v.order_id,
       v.order_item_id,
       v.product_id,
       v.seller_id,
       s.seller_state,
       v.categoria,
       v.price,
       v.freight_value,
       CAST(v.order_purchase_timestamp AS DATE) AS fecha_pedido
FROM dbo.vw_items_validos v
JOIN dbo.sellers s ON s.seller_id = v.seller_id;
GO

-- Controles (validados)
SELECT COUNT(*)                          AS pedidos,                  -- 98.199
       COUNT(DISTINCT order_id)          AS pedidos_distintos,        -- 98.199 (sin repetidos)
       SUM(ingreso)                      AS ingreso,                  -- 13.494.400,74
       SUM(envio)                        AS envio,                    -- 2.241.126,29
       SUM(CASE WHEN tarde IS NOT NULL THEN 1 ELSE 0 END) AS con_entrega,   -- 96.470
       SUM(CASE WHEN tarde = 1 THEN 1 ELSE 0 END)         AS tardios        -- 6.534
FROM dbo.vw_bi_pedidos;

SELECT COUNT(*)      AS items,                                        -- 112.101
       SUM(price)    AS ingreso                                       -- 13.494.400,74
FROM dbo.vw_bi_items;
GO
