/* ============================================================================
   Script 02 - Cargar las tablas finales desde staging y validar
   Requisito: haber ejecutado el script 01 y notebooks/02_carga_staging.py
   AVISO: no ejecutar dos veces seguidas (los INSERT darian error de clave
          duplicada). Si hay que repetir, vaciar antes las tablas en orden
          inverso o recrear la base con el script 01.
   ============================================================================ */
USE OlistEcommerce;
GO

/* ---------- 1) Carga (orden: primero las tablas "padre") ---------- */

INSERT INTO dbo.customers
SELECT customer_id, customer_unique_id, customer_zip_code_prefix,
       customer_city, customer_state
FROM stg.customers;

INSERT INTO dbo.sellers
SELECT seller_id, seller_zip_code_prefix, seller_city, seller_state
FROM stg.sellers;

INSERT INTO dbo.category_translation
SELECT product_category_name, product_category_name_english
FROM stg.category_translation;

/* TRY_CAST devuelve NULL si el valor no se puede convertir. Se pasa por FLOAT
   por si el CSV guarda los enteros como "40.0". */
INSERT INTO dbo.products
SELECT product_id, product_category_name,
       TRY_CAST(TRY_CAST(product_name_lenght        AS FLOAT) AS INT),
       TRY_CAST(TRY_CAST(product_description_lenght AS FLOAT) AS INT),
       TRY_CAST(TRY_CAST(product_photos_qty         AS FLOAT) AS INT),
       TRY_CAST(TRY_CAST(product_weight_g           AS FLOAT) AS INT),
       TRY_CAST(TRY_CAST(product_length_cm          AS FLOAT) AS INT),
       TRY_CAST(TRY_CAST(product_height_cm          AS FLOAT) AS INT),
       TRY_CAST(TRY_CAST(product_width_cm           AS FLOAT) AS INT)
FROM stg.products;

INSERT INTO dbo.orders
SELECT order_id, customer_id, order_status,
       TRY_CONVERT(DATETIME2(0), order_purchase_timestamp, 120),
       TRY_CONVERT(DATETIME2(0), order_approved_at, 120),
       TRY_CONVERT(DATETIME2(0), order_delivered_carrier_date, 120),
       TRY_CONVERT(DATETIME2(0), order_delivered_customer_date, 120),
       TRY_CONVERT(DATETIME2(0), order_estimated_delivery_date, 120)
FROM stg.orders;

INSERT INTO dbo.order_items
SELECT order_id,
       TRY_CAST(order_item_id AS INT),
       product_id, seller_id,
       TRY_CONVERT(DATETIME2(0), shipping_limit_date, 120),
       TRY_CAST(price         AS DECIMAL(10,2)),
       TRY_CAST(freight_value AS DECIMAL(10,2))
FROM stg.order_items;

INSERT INTO dbo.order_payments
SELECT order_id,
       TRY_CAST(payment_sequential AS INT),
       payment_type,
       TRY_CAST(payment_installments AS INT),
       TRY_CAST(payment_value AS DECIMAL(10,2))
FROM stg.order_payments;

INSERT INTO dbo.order_reviews
    (review_id, order_id, review_score, review_comment_title,
     review_comment_message, review_creation_date, review_answer_timestamp)
SELECT review_id, order_id,
       TRY_CAST(review_score AS TINYINT),
       review_comment_title, review_comment_message,
       TRY_CONVERT(DATETIME2(0), review_creation_date, 120),
       TRY_CONVERT(DATETIME2(0), review_answer_timestamp, 120)
FROM stg.order_reviews;
GO

/* ---------- 2) Validacion de la carga ---------- */

-- 2.1 Recuentos staging frente a final (deben coincidir)
SELECT 'customers' AS tabla, (SELECT COUNT(*) FROM stg.customers) AS staging, (SELECT COUNT(*) FROM dbo.customers) AS final
UNION ALL SELECT 'sellers',              (SELECT COUNT(*) FROM stg.sellers),              (SELECT COUNT(*) FROM dbo.sellers)
UNION ALL SELECT 'category_translation', (SELECT COUNT(*) FROM stg.category_translation), (SELECT COUNT(*) FROM dbo.category_translation)
UNION ALL SELECT 'products',             (SELECT COUNT(*) FROM stg.products),             (SELECT COUNT(*) FROM dbo.products)
UNION ALL SELECT 'orders',               (SELECT COUNT(*) FROM stg.orders),               (SELECT COUNT(*) FROM dbo.orders)
UNION ALL SELECT 'order_items',          (SELECT COUNT(*) FROM stg.order_items),          (SELECT COUNT(*) FROM dbo.order_items)
UNION ALL SELECT 'order_payments',       (SELECT COUNT(*) FROM stg.order_payments),       (SELECT COUNT(*) FROM dbo.order_payments)
UNION ALL SELECT 'order_reviews',        (SELECT COUNT(*) FROM stg.order_reviews),        (SELECT COUNT(*) FROM dbo.order_reviews);

-- 2.2 Valores que existian como texto y se han convertido a NULL (todos deben dar 0)
SELECT 'orders: fecha compra' AS control, COUNT(*) AS valores_perdidos
FROM stg.orders s JOIN dbo.orders f ON f.order_id = s.order_id
WHERE s.order_purchase_timestamp IS NOT NULL AND f.order_purchase_timestamp IS NULL
UNION ALL
SELECT 'orders: fecha entrega cliente', COUNT(*)
FROM stg.orders s JOIN dbo.orders f ON f.order_id = s.order_id
WHERE s.order_delivered_customer_date IS NOT NULL AND f.order_delivered_customer_date IS NULL
UNION ALL
SELECT 'products: peso', COUNT(*)
FROM stg.products s JOIN dbo.products f ON f.product_id = s.product_id
WHERE s.product_weight_g IS NOT NULL AND f.product_weight_g IS NULL
UNION ALL
SELECT 'reviews: fecha creacion', COUNT(*)
FROM stg.order_reviews s
WHERE s.review_creation_date IS NOT NULL
  AND TRY_CONVERT(DATETIME2(0), s.review_creation_date, 120) IS NULL;
GO

/* ---------- 3) Traducciones que faltan (SUPUESTO nuestro, no dato de Olist) ---------- */
-- 2 categorias de productos no tienen traduccion en el CSV original (13 productos).
-- Son las unicas filas de category_translation que no vienen del dataset.
INSERT INTO dbo.category_translation (product_category_name, product_category_name_english)
VALUES ('pc_gamer', 'pc_gamer'),
       ('portateis_cozinha_e_preparadores_de_alimentos', 'portable_kitchen_and_food_preparers');
GO

-- Con todas las categorias cubiertas, se impone la relacion
ALTER TABLE dbo.products
ADD CONSTRAINT FK_products_category
    FOREIGN KEY (product_category_name)
    REFERENCES dbo.category_translation(product_category_name);
GO

-- Comprobacion: 73 traducciones y la clave foranea creada
SELECT COUNT(*) AS traducciones_total FROM dbo.category_translation;                 -- esperado: 73
SELECT name FROM sys.foreign_keys WHERE name = 'FK_products_category';                -- esperado: 1 fila
GO

/* ---------- 4) Comprobaciones sobre review_id (ya ejecutadas; resultados en docs) ---------- */
-- review_id repetidos: 99.224 reviews frente a 98.410 identificadores distintos
SELECT COUNT(*) AS reviews_totales, COUNT(DISTINCT review_id) AS review_id_distintos
FROM dbo.order_reviews;

-- Los repetidos van a pedidos distintos (789 identificadores, 0 filas duplicadas en el mismo pedido)
SELECT SUM(CASE WHEN pedidos_distintos > 1 THEN 1 ELSE 0 END) AS review_id_en_varios_pedidos,
       SUM(CASE WHEN pedidos_distintos = 1 THEN 1 ELSE 0 END) AS review_id_filas_duplicadas
FROM (
    SELECT review_id, COUNT(DISTINCT order_id) AS pedidos_distintos
    FROM dbo.order_reviews
    GROUP BY review_id
    HAVING COUNT(*) > 1
) x;
GO
