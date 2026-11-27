# E-commerce Business Performance & Profitability · Olist

Análisis de punta a punta de un e-commerce real (Olist, Brasil, 2016–2018): de 9 ficheros CSV en bruto a un modelo en SQL Server, análisis de clientes en Python, dos dashboards en Power BI y un informe de recomendaciones para la dirección.

**Pregunta de negocio:** ¿cómo evolucionan las ventas, dónde falla la operación y qué clientes valen más?

![Dashboard · Resumen ejecutivo](powerbi/dashboard_resumen.png)

---

## Resultados clave

| | Hallazgo |
|---|---|
| Crecimiento | +138 % de ingreso de enero a agosto de 2018 frente a 2017, pero el ingreso mensual no crece durante 2018 (entre 0,84 y 0,99 mill. BRL) |
| Recompra | Solo el **2,17 %** de los 94.983 clientes vuelve a comprar; a 12 meses, en torno al 3,4 % |
| Valor del cliente | CLV a 12 meses de **143,52 BRL**, el 96,7 % procedente de la primera compra |
| Concentración | Los clientes de una sola compra y valor alto son el 23,7 % y generan el **59,0 %** del ingreso |
| Logística | El 6,8 % de las entregas llega tarde, con picos del 19,0 %; con retraso, la puntuación cae de 4,29 a 2,27 |
| Origen del retraso | El 87 % del tiempo extra de los pedidos tardíos está en el transporte, no en el vendedor |

**Recomendaciones prioritarias:** conseguir la segunda compra de los clientes recientes de valor alto en sus primeros 90 días, orientar la captación hacia las categorías cuya primera compra vale más, y ajustar el plazo prometido en los picos de demanda.

Informe completo: [docs/05_informe_recomendaciones.md](docs/05_informe_recomendaciones.md)

## Herramientas

| Herramienta | Uso | Por qué |
|---|---|---|
| SQL Server 2025 Express + SSMS | Modelo de datos, limpieza, reglas de negocio y KPIs | Estándar en empresa; las reglas se escriben una sola vez, en vistas |
| Python (pandas, SQLAlchemy, SciPy, statsmodels) | Carga de los CSV, RFM, cohortes, CLV y pruebas estadísticas | Más adecuado que SQL para segmentación y estadística |
| Power BI | Dos dashboards: resumen ejecutivo y clientes | Estándar de BI para la dirección |

## Arquitectura

```
data/raw (9 CSV)  →  Python  →  SQL Server: stg (texto)  →  dbo (tipos y claves)  →  vistas analíticas
                                                                                      │
                                       Python: RFM, cohortes, CLV  ←──────────────────┤
                                                 │                                    │
                                                 └──→ tablas bi_*  ──→  Power BI  ←───┘
```

Las reglas de negocio (qué es ingreso, qué es una entrega tardía, una valoración por pedido) viven en las vistas de SQL. Python y Power BI las leen sin recalcularlas, así que las cifras coinciden en las tres herramientas.

## Estructura del repositorio

```
ecommerce-olist/
├── data/raw/          ← los 9 CSV de Olist (no incluidos, ver «Cómo reproducir»)
├── sql/               ← 01 a 09: creación, carga, validación, vistas y KPIs
├── notebooks/         ← 01 auditoría · 02 carga a SQL Server · 03 análisis de clientes
├── powerbi/           ← dashboard (.pbix) y capturas
└── docs/              ← documentación de cada fase
```

## Fases y documentación

| Fase | Contenido | Documento |
|---|---|---|
| 2 · Auditoría de datos | Recuentos, nulos, duplicados, anomalías y decisiones de limpieza | [01_auditoria_datos.md](docs/01_auditoria_datos.md) |
| 3–4 · Modelo y KPIs en SQL | Modelo relacional, reglas de negocio y KPIs comerciales, de clientes, operaciones y envío | [02_modelo_kpis_y_decisiones.md](docs/02_modelo_kpis_y_decisiones.md) |
| 5 · Análisis avanzado en Python | RFM, cohortes, CLV a 12 meses y contrastes estadísticos | [03_analisis_avanzado_python.md](docs/03_analisis_avanzado_python.md) |
| 6 · Dashboards en Power BI | Modelo, medidas DAX y diseño de las dos páginas | [04_dashboards_power_bi.md](docs/04_dashboards_power_bi.md) |
| 7 · Conclusiones y recomendaciones | Informe para la dirección | [05_informe_recomendaciones.md](docs/05_informe_recomendaciones.md) |

En toda la documentación se distingue entre **dato** (lo que dicen los ficheros), **cálculo** (cifra derivada) y **supuesto** (decisión de método).

![Dashboard · Clientes](powerbi/dashboard_clientes.png)

## Decisiones de método destacadas

- **Cliente = `customer_unique_id`.** Olist genera un `customer_id` nuevo en cada pedido; usarlo daría una recompra del 0 %.
- **Recompra = compras en dos o más días distintos.** 836 segundos pedidos llegan en la primera hora: son compras divididas, no recompra.
- **Ingreso sin envío** y sin pedidos cancelados ni no disponibles: 13.494.400,74 BRL en 98.199 pedidos.
- **Periodo temporal de enero 2017 a agosto 2018.** Los meses de 2016 y septiembre–octubre de 2018 están incompletos y falsearían la evolución.
- **Geolocalización: una fila por código postal.** El fichero original tiene 1.000.163 filas para 19.015 códigos; cruzarlo tal cual multiplicaría los registros.

## Limitaciones

- El dataset no incluye costes: el análisis mide **ingresos, no beneficio**.
- El envío es lo cobrado al cliente, no el coste logístico de la empresa.
- Los datos terminan en agosto de 2018 y no identifican al transportista.
- Las asociaciones encontradas (retraso y valoración, por ejemplo) no demuestran causalidad.

## Cómo reproducir

1. Descargar el [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) y extraer los 9 CSV en `data/raw/`.
2. En SSMS, ejecutar `sql/01_crear_base_y_tablas.sql`.
3. Ejecutar `notebooks/02_carga_staging.py` (ajustar la ruta de los CSV).
4. Ejecutar `sql/02_carga_final_y_validacion.sql` (una sola vez), `sql/03_geolocalizacion.sql` y `sql/04_vistas_analiticas.sql`.
5. Ejecutar los scripts de KPIs `sql/05` a `sql/08` y las vistas para Power BI `sql/09_vistas_bi.sql`.
6. Ejecutar `notebooks/03_analisis_clientes.py` completo, incluido el bloque 9, que exporta las tablas `bi_*`.
7. Abrir `powerbi/olist_dashboard.pbix` y actualizar los datos (servidor `localhost\SQLEXPRESS`, base `OlistEcommerce`).

**Requisitos:** SQL Server 2025 Express, SSMS, ODBC Driver 18 for SQL Server, Power BI Desktop y Python con:

```
pip install pandas numpy matplotlib seaborn sqlalchemy pyodbc scipy statsmodels
```
