/* ============================================================================
   Script 08 - Finanzas: carga del envio segun distancia y peso
   IMPORTANTE: freight_value es el envio COBRADO AL CLIENTE (los pagos cuadran
   con precio + envio en el 99,75 % de los pedidos). NO es el coste logistico
   real de la empresa, que el dataset no incluye. Tampoco hay costes de
   adquisicion: no se calcula beneficio ni margen.
   DISTANCIA (aproximada): entre los centros de los codigos postales de
   vendedor y cliente (tabla geolocation_zip), en linea recta. Quedan fuera los
   items con codigo postal sin coordenadas (549 de 112.101).
   ============================================================================ */
USE OlistEcommerce;
GO

SELECT v.price,
       v.freight_value,
       p.product_weight_g,
       geography::Point(gc.latitude, gc.longitude, 4326)
           .STDistance(geography::Point(gs.latitude, gs.longitude, 4326)) / 1000.0 AS km
INTO #x
FROM dbo.vw_items_validos v
JOIN dbo.orders    o  ON o.order_id    = v.order_id
JOIN dbo.customers c  ON c.customer_id = o.customer_id
JOIN dbo.sellers   s  ON s.seller_id   = v.seller_id
JOIN dbo.products  p  ON p.product_id  = v.product_id
JOIN dbo.geolocation_zip gc ON gc.zip_code_prefix = c.customer_zip_code_prefix
JOIN dbo.geolocation_zip gs ON gs.zip_code_prefix = s.seller_zip_code_prefix;

-- 1) Cobertura: 112.101 items totales, 111.552 con distancia
SELECT (SELECT COUNT(*) FROM dbo.vw_items_validos) AS items_totales,
       COUNT(*)                                    AS items_con_distancia
FROM #x;

-- 2) Envio por tramo de distancia (11,8 % a menos de 100 km hasta 22,8 % a mas de 2.000 km)
SELECT CASE WHEN km < 100  THEN '1. menos de 100 km'
            WHEN km < 500  THEN '2. 100 a 500 km'
            WHEN km < 1000 THEN '3. 500 a 1000 km'
            WHEN km < 2000 THEN '4. 1000 a 2000 km'
            ELSE                '5. mas de 2000 km' END AS distancia,
       COUNT(*)                                         AS items,
       CAST(AVG(price)         AS DECIMAL(8,2))         AS precio_medio,
       CAST(AVG(freight_value) AS DECIMAL(8,2))         AS envio_medio,
       CAST(100.0 * SUM(freight_value) / SUM(price) AS DECIMAL(5,1)) AS envio_sobre_ventas_pct
FROM #x
GROUP BY CASE WHEN km < 100  THEN '1. menos de 100 km'
              WHEN km < 500  THEN '2. 100 a 500 km'
              WHEN km < 1000 THEN '3. 500 a 1000 km'
              WHEN km < 2000 THEN '4. 1000 a 2000 km'
              ELSE                '5. mas de 2000 km' END
ORDER BY distancia;

-- 3) Envio por tramo de peso (el % mas alto, 20,2 %, es en productos de menos de 500 g)
SELECT CASE WHEN product_weight_g IS NULL   THEN '0. sin peso'
            WHEN product_weight_g < 500     THEN '1. menos de 500 g'
            WHEN product_weight_g < 2000    THEN '2. 500 g a 2 kg'
            WHEN product_weight_g < 5000    THEN '3. 2 a 5 kg'
            WHEN product_weight_g < 10000   THEN '4. 5 a 10 kg'
            ELSE                                 '5. mas de 10 kg' END AS peso,
       COUNT(*)                                         AS items,
       CAST(AVG(price)         AS DECIMAL(8,2))         AS precio_medio,
       CAST(AVG(freight_value) AS DECIMAL(8,2))         AS envio_medio,
       CAST(100.0 * SUM(freight_value) / SUM(price) AS DECIMAL(5,1)) AS envio_sobre_ventas_pct
FROM #x
GROUP BY CASE WHEN product_weight_g IS NULL   THEN '0. sin peso'
              WHEN product_weight_g < 500     THEN '1. menos de 500 g'
              WHEN product_weight_g < 2000    THEN '2. 500 g a 2 kg'
              WHEN product_weight_g < 5000    THEN '3. 2 a 5 kg'
              WHEN product_weight_g < 10000   THEN '4. 5 a 10 kg'
              ELSE                                 '5. mas de 10 kg' END
ORDER BY peso;

DROP TABLE #x;
GO
