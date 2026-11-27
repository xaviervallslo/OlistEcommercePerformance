/* ============================================================================
   Script 04 - Vistas analiticas (la regla de negocio se escribe UNA sola vez)
   Cada CREATE VIEW debe ir en su propio bloque (GO).
   ============================================================================ */
USE OlistEcommerce;
GO

/* ---- Vista 1: items vendidos de pedidos validos --------------------------------
   REGLA DE INGRESOS (decision cerrada):
   ingreso comercial = suma de price (SIN envio), excluyendo pedidos cancelados
   y no disponibles (los pedidos sin items no generan ingreso de todos modos).
   Los productos sin categoria aparecen como 'sin_categoria'.
   NOTA: incluye pedidos aun no entregados (enviados, facturados, en proceso,
   aprobados: 272.902,63 de ingreso). "Ingreso entregado" = 13.221.498,11.
------------------------------------------------------------------------------- */
CREATE OR ALTER VIEW dbo.vw_items_validos AS
SELECT
    i.order_id,
    i.order_item_id,
    i.product_id,
    i.seller_id,
    i.price,
    i.freight_value,
    o.order_status,
    o.order_purchase_timestamp,
    c.customer_unique_id,
    c.customer_state,
    COALESCE(t.product_category_name_english, 'sin_categoria') AS categoria
FROM dbo.order_items i
JOIN dbo.orders    o ON o.order_id    = i.order_id
JOIN dbo.customers c ON c.customer_id = o.customer_id
JOIN dbo.products  p ON p.product_id  = i.product_id
LEFT JOIN dbo.category_translation t
       ON t.product_category_name = p.product_category_name
WHERE o.order_status NOT IN ('canceled', 'unavailable');
GO

/* ---- Vista 2: pedidos entregados con sus plazos --------------------------------
   Solo pedidos 'delivered' con fecha de entrega (se excluyen los 8 sin fecha).
   ENTREGA TARDIA (decision nuestra): el cliente la recibe en un DIA posterior al
   dia estimado (se compara por dia, no por hora).
------------------------------------------------------------------------------- */
CREATE OR ALTER VIEW dbo.vw_entregas AS
SELECT o.order_id,
       c.customer_state,
       o.order_purchase_timestamp,
       o.order_delivered_customer_date,
       o.order_estimated_delivery_date,
       DATEDIFF(DAY, o.order_purchase_timestamp, o.order_delivered_customer_date) AS dias_entrega,
       DATEDIFF(DAY, o.order_purchase_timestamp, o.order_estimated_delivery_date) AS dias_estimados,
       CASE WHEN CAST(o.order_delivered_customer_date AS DATE)
                 > CAST(o.order_estimated_delivery_date AS DATE) THEN 1 ELSE 0 END AS tarde,
       DATEDIFF(DAY, o.order_estimated_delivery_date, o.order_delivered_customer_date) AS dias_retraso
FROM dbo.orders o
JOIN dbo.customers c ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;
GO

/* ---- Vista 3: una valoracion por pedido (la mas reciente) -----------------------
   Un pedido puede tener varias reviews (551 pedidos); se conserva la ultima.
------------------------------------------------------------------------------- */
CREATE OR ALTER VIEW dbo.vw_review_pedido AS
SELECT order_id, review_score
FROM (
    SELECT order_id, review_score,
           ROW_NUMBER() OVER (PARTITION BY order_id
                              ORDER BY review_creation_date DESC,
                                       review_answer_timestamp DESC,
                                       review_sk DESC) AS rn
    FROM dbo.order_reviews
) x
WHERE rn = 1;
GO

/* Comprobacion de la vista de items:
   ingreso por estado (suma de todos = 13.591.643,70) y total valido */
SELECT o.order_status,
       COUNT(DISTINCT o.order_id) AS pedidos,
       COUNT(*)                   AS items,
       SUM(i.price)               AS ingreso
FROM dbo.order_items i
JOIN dbo.orders o ON o.order_id = i.order_id
GROUP BY o.order_status
ORDER BY ingreso DESC;

SELECT COUNT(DISTINCT order_id)                  AS pedidos,                 -- 98.199
       COUNT(*)                                  AS items,                   -- 112.101
       SUM(price)                                AS ingreso_comercial,       -- 13.494.400,74
       SUM(freight_value)                        AS envio_total,             -- 2.241.126,29
       SUM(price) / COUNT(DISTINCT order_id)     AS ticket_medio_pedido      -- 137,42
FROM dbo.vw_items_validos;
GO
