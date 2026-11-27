/* ============================================================================
   Proyecto : E-commerce Business Performance & Profitability (dataset Olist)
   Script   : 01 - Crear la base de datos, el esquema de carga (stg) y las
              tablas finales (dbo)
   Servidor : localhost\SQLEXPRESS (SQL Server 2025 Express), ejecutar en SSMS
   Orden    : 1) este script
              2) notebooks/02_carga_staging.py  (carga los CSV en stg.*)
              3) sql/02_carga_final_y_validacion.sql
   Nota     : las tablas stg.* las crea el script de Python; este script solo
              crea el esquema "stg".
   ============================================================================ */

IF DB_ID('OlistEcommerce') IS NULL
    CREATE DATABASE OlistEcommerce;
GO

USE OlistEcommerce;
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'stg')
    EXEC('CREATE SCHEMA stg');
GO

/* ---------- Tablas "padre" (sin dependencias) ---------- */

CREATE TABLE dbo.customers (
    customer_id              VARCHAR(32)   NOT NULL PRIMARY KEY,
    customer_unique_id       VARCHAR(32)   NOT NULL,   -- identifica a la persona real
    customer_zip_code_prefix VARCHAR(5)    NULL,
    customer_city            NVARCHAR(100) NULL,
    customer_state           CHAR(2)       NULL
);

CREATE TABLE dbo.sellers (
    seller_id              VARCHAR(32)   NOT NULL PRIMARY KEY,
    seller_zip_code_prefix VARCHAR(5)    NULL,
    seller_city            NVARCHAR(100) NULL,
    seller_state           CHAR(2)       NULL
);

CREATE TABLE dbo.category_translation (
    product_category_name         VARCHAR(100) NOT NULL PRIMARY KEY,
    product_category_name_english VARCHAR(100) NOT NULL
);

CREATE TABLE dbo.products (
    product_id                 VARCHAR(32)  NOT NULL PRIMARY KEY,
    product_category_name      VARCHAR(100) NULL,
    product_name_length        INT          NULL,   -- en el CSV original: "lenght" (errata corregida)
    product_description_length INT          NULL,
    product_photos_qty         INT          NULL,
    product_weight_g           INT          NULL,
    product_length_cm          INT          NULL,
    product_height_cm          INT          NULL,
    product_width_cm           INT          NULL
);

/* ---------- Tablas que dependen de las anteriores ---------- */

CREATE TABLE dbo.orders (
    order_id                      VARCHAR(32)  NOT NULL PRIMARY KEY,
    customer_id                   VARCHAR(32)  NOT NULL,
    order_status                  VARCHAR(20)  NOT NULL,
    order_purchase_timestamp      DATETIME2(0) NULL,
    order_approved_at             DATETIME2(0) NULL,
    order_delivered_carrier_date  DATETIME2(0) NULL,
    order_delivered_customer_date DATETIME2(0) NULL,
    order_estimated_delivery_date DATETIME2(0) NULL,
    CONSTRAINT FK_orders_customers
        FOREIGN KEY (customer_id) REFERENCES dbo.customers(customer_id)
);

CREATE TABLE dbo.order_items (
    order_id            VARCHAR(32)   NOT NULL,
    order_item_id       INT           NOT NULL,
    product_id          VARCHAR(32)   NOT NULL,
    seller_id           VARCHAR(32)   NOT NULL,
    shipping_limit_date DATETIME2(0)  NULL,
    price               DECIMAL(10,2) NOT NULL,     -- importes siempre DECIMAL, nunca FLOAT
    freight_value       DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_order_items PRIMARY KEY (order_id, order_item_id),
    CONSTRAINT FK_items_orders   FOREIGN KEY (order_id)   REFERENCES dbo.orders(order_id),
    CONSTRAINT FK_items_products FOREIGN KEY (product_id) REFERENCES dbo.products(product_id),
    CONSTRAINT FK_items_sellers  FOREIGN KEY (seller_id)  REFERENCES dbo.sellers(seller_id)
);

CREATE TABLE dbo.order_payments (
    order_id             VARCHAR(32)   NOT NULL,
    payment_sequential   INT           NOT NULL,
    payment_type         VARCHAR(20)   NOT NULL,
    payment_installments INT           NULL,
    payment_value        DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_order_payments PRIMARY KEY (order_id, payment_sequential),
    CONSTRAINT FK_payments_orders FOREIGN KEY (order_id) REFERENCES dbo.orders(order_id)
);

/* review_id NO es clave primaria: se repite en 789 casos entre pedidos distintos.
   Se usa una clave propia autonumerica (review_sk). */
CREATE TABLE dbo.order_reviews (
    review_sk               INT IDENTITY(1,1) PRIMARY KEY,
    review_id               VARCHAR(32)   NOT NULL,
    order_id                VARCHAR(32)   NOT NULL,
    review_score            TINYINT       NOT NULL,
    review_comment_title    NVARCHAR(MAX) NULL,
    review_comment_message  NVARCHAR(MAX) NULL,
    review_creation_date    DATETIME2(0)  NULL,
    review_answer_timestamp DATETIME2(0)  NULL,
    CONSTRAINT FK_reviews_orders FOREIGN KEY (order_id) REFERENCES dbo.orders(order_id)
);
GO

/* La tabla dbo.geolocation_zip se crea en el script 03.
   La clave foranea products -> category_translation se crea en el script 02,
   despues de completar las traducciones que faltan. */
