/* ============================================================================
   Script 03 - Tabla final de geolocalizacion: UNA fila por codigo postal
   Problema: el CSV tiene 1.000.163 filas para 19.015 codigos postales. Si se
   cruzara tal cual con clientes o vendedores, cada registro se multiplicaria.
   Metodo (SUPUESTO nuestro): media de latitud y longitud por codigo postal,
   descartando antes las coordenadas imposibles. El resultado es una
   APROXIMACION al centro del codigo postal, no una direccion exacta.
   ============================================================================ */
USE OlistEcommerce;
GO

-- 1) Reconocimiento de los datos de partida
SELECT COUNT(*) AS filas,
       COUNT(DISTINCT geolocation_zip_code_prefix) AS zips_distintos     -- 1.000.163 y 19.015
FROM stg.geolocation;

SELECT COUNT(*) AS coordenadas_no_convertibles                              -- esperado: 0
FROM stg.geolocation
WHERE TRY_CAST(geolocation_lat AS FLOAT) IS NULL
   OR TRY_CAST(geolocation_lng AS FLOAT) IS NULL;

-- Filas descartadas por el filtro (31): puntos en Espana, Texas o Argentina
-- asignados a municipios brasileños. El rango de longitud llega hasta -28 para
-- conservar Fernando de Noronha (11 filas legitimas, codigo postal 53990).
SELECT geolocation_zip_code_prefix, geolocation_lat, geolocation_lng,
       geolocation_city, geolocation_state
FROM stg.geolocation
WHERE NOT (TRY_CAST(geolocation_lat AS FLOAT) BETWEEN -34 AND 6
       AND TRY_CAST(geolocation_lng AS FLOAT) BETWEEN -74 AND -28)
ORDER BY geolocation_state, geolocation_zip_code_prefix;
GO

-- 2) Crear y cargar (se puede repetir: la tabla se recrea)
DROP TABLE IF EXISTS dbo.geolocation_zip;
GO

CREATE TABLE dbo.geolocation_zip (
    zip_code_prefix VARCHAR(5)   NOT NULL PRIMARY KEY,
    latitude        DECIMAL(9,6) NOT NULL,
    longitude       DECIMAL(9,6) NOT NULL,
    puntos_origen   INT          NOT NULL
);
GO

INSERT INTO dbo.geolocation_zip
SELECT geolocation_zip_code_prefix,
       CAST(AVG(lat) AS DECIMAL(9,6)),
       CAST(AVG(lng) AS DECIMAL(9,6)),
       COUNT(*)
FROM (SELECT geolocation_zip_code_prefix,
             TRY_CAST(geolocation_lat AS FLOAT) AS lat,
             TRY_CAST(geolocation_lng AS FLOAT) AS lng
      FROM stg.geolocation) g
WHERE lat BETWEEN -34 AND 6
  AND lng BETWEEN -74 AND -28
GROUP BY geolocation_zip_code_prefix;
GO                                                    -- resultado: 19.011 filas

-- 3) Validacion
SELECT COUNT(*) AS zips_finales, SUM(puntos_origen) AS puntos_usados       -- 19.011 y 1.000.132
FROM dbo.geolocation_zip;

SELECT COUNT(*) AS clientes_sin_geo                                          -- 279
FROM dbo.customers c
WHERE NOT EXISTS (SELECT 1 FROM dbo.geolocation_zip g
                  WHERE g.zip_code_prefix = c.customer_zip_code_prefix);

SELECT COUNT(*) AS vendedores_sin_geo                                        -- 7
FROM dbo.sellers s
WHERE NOT EXISTS (SELECT 1 FROM dbo.geolocation_zip g
                  WHERE g.zip_code_prefix = s.seller_zip_code_prefix);

-- Los 4 codigos postales que quedaron fuera afectan a 1 cliente y 0 vendedores
SELECT DISTINCT g.geolocation_zip_code_prefix, g.geolocation_city, g.geolocation_state
FROM stg.geolocation g
WHERE NOT EXISTS (SELECT 1 FROM dbo.geolocation_zip z
                  WHERE z.zip_code_prefix = g.geolocation_zip_code_prefix);
GO

-- 4) Control final del modelo completo
SELECT COUNT(*) AS claves_foraneas FROM sys.foreign_keys;                    -- esperado: 7

SELECT COUNT(*) AS filas_tras_cruce                                          -- esperado: 99.441
FROM dbo.customers c
LEFT JOIN dbo.geolocation_zip g ON g.zip_code_prefix = c.customer_zip_code_prefix;

SELECT COUNT(*) AS items_tras_cruce                                          -- esperado: 112.650
FROM dbo.order_items i
JOIN dbo.orders   o ON o.order_id   = i.order_id
JOIN dbo.products p ON p.product_id = i.product_id;

SELECT (SELECT SUM(TRY_CAST(price AS DECIMAL(12,2))) FROM stg.order_items) AS precio_staging,
       (SELECT SUM(price) FROM dbo.order_items)                            AS precio_final;
                                                                             -- ambos: 13.591.643,70
GO
