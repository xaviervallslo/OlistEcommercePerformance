# Fase 6 · Dashboards en Power BI

**Proyecto:** E-commerce Business Performance & Profitability (dataset Olist)  
**Herramienta:** Power BI Desktop (modo Importar) conectado a SQL Server (`localhost\SQLEXPRESS`, base `OlistEcommerce`)  
**Moneda:** reales brasileños. Valor en ingresos, no en beneficio.

> Convención: **dato** (validado contra SQL o Python), **cálculo** (derivado) y **supuesto** (decisión de método).

---

## 1. Arquitectura

```
SQL Server  →  vistas / tablas resumen  →  Power BI (modelo + medidas)  →  2 dashboards
   ▲                  ▲
   │                  └── Python (RFM, cohortes, CLV) exporta a SQL (notebooks/03, bloque 9)
   └── reglas de negocio (ingreso, entrega tardía, una review por pedido)
```

**Decisión de diseño:** las reglas de negocio **no se recalculan en Power BI**. Viven en las vistas de SQL y Power BI solo las lee, de modo que ingreso, pedidos y retrasos son los mismos en SQL, Python y Power BI.

## 2. Modelo de datos

| Tabla | Origen | Contenido |
|---|---|---|
| Pedidos | `dbo.vw_bi_pedidos` | Una fila por pedido válido (98.199): fecha, estado del cliente, ingreso, envío, entrega, valoración |
| Items | `dbo.vw_bi_items` | Una fila por item vendido (112.101): categoría, estado del vendedor, precio, envío |
| Calendario | Tabla DAX | 2016-09-01 a 2018-09-30, con la columna «Periodo de análisis» (ene-2017 a ago-2018) |
| Clientes_RFM | `dbo.bi_clientes_rfm` | Un registro por cliente (94.983) con su segmento |
| Cohortes | `dbo.bi_cohortes` | % de cada cohorte que vuelve en cada mes (182 filas) |
| Cohortes_acum | `dbo.bi_cohortes_acumulado` | Recompra acumulada por cohorte y plazo |
| CLV_cohorte | `dbo.bi_clv_cohorte` | CLV a 12 meses por cohorte (8 filas) |
| CLV_categoria | `dbo.bi_clv_categoria` | CLV a 12 meses por categoría de la primera compra (21 filas) |
| Recompra_cat | `dbo.bi_recompra_categoria` | Recompra a 6 meses por categoría (22 filas) |

**Relaciones (todas de uno a varios, con el filtro en un solo sentido):**

| Desde (uno) | Hacia (varios) |
|---|---|
| Calendario[Date] | Pedidos[fecha_pedido] |
| Pedidos[order_id] | Items[order_id] |
| Clientes_RFM[customer_unique_id] | Pedidos[customer_unique_id] |

- Se usan dos tablas de hechos (pedidos e items) para **no repetir el ingreso del pedido en cada item**.
- El Calendario **no** se relaciona directamente con Items: llegaría por Pedidos. Dos caminos entre las mismas tablas darían resultados ambiguos.
- Las tablas resumen de Python (Cohortes, Cohortes_acum, CLV_cohorte, CLV_categoria, Recompra_cat) **no tienen relaciones**: son cifras ya calculadas. La detección automática de relaciones de Power BI creó tres entre ellas por coincidencia de nombres de columna y se eliminaron.

## 3. Medidas (DAX)

*(En Power BI en español, el separador de argumentos puede ser el punto y coma.)*

**Ventas** (tabla Pedidos)

| Medida | Fórmula | Valor validado |
|---|---|---:|
| Ingreso total | `SUM(Items[price])` | 13.494.400,74 |
| Pedidos | `DISTINCTCOUNT(Items[order_id])` | 98.199 |
| Ticket medio | `DIVIDE([Ingreso total], [Pedidos])` | 137,42 |
| Envío | `SUM(Items[freight_value])` | 2.241.126,29 |
| Envío sobre ventas | `DIVIDE([Envío], [Ingreso total])` | 16,6 % |

**Entregas y satisfacción** (tabla Pedidos)

| Medida | Fórmula | Valor validado |
|---|---|---:|
| Entregas analizadas | `CALCULATE(COUNTROWS(Pedidos), Pedidos[tarde] IN {0, 1})` | 96.470 |
| Entregas tardías | `CALCULATE(COUNTROWS(Pedidos), Pedidos[tarde] = 1)` | 6.534 |
| % entregas tardías | `DIVIDE([Entregas tardías], [Entregas analizadas])` | 6,8 % |
| Días de entrega medios | `CALCULATE(AVERAGE(Pedidos[dias_entrega]), Pedidos[tarde] IN {0, 1})` | 12,5 |
| Plazo estimado medio | `CALCULATE(AVERAGE(Pedidos[dias_estimados]), Pedidos[tarde] IN {0, 1})` | 24,4 |
| Puntuación media | `CALCULATE(AVERAGE(Pedidos[review_score]), Pedidos[tarde] IN {0, 1})` | 4,16 |

**Clientes** (tabla Clientes_RFM y tablas resumen)

| Medida | Fórmula | Valor validado |
|---|---|---:|
| Clientes | `DISTINCTCOUNT(Clientes_RFM[customer_unique_id])` | 94.983 |
| Ingreso clientes | `SUM(Clientes_RFM[monetario])` | 13.494.400,74 |
| Clientes recurrentes | `CALCULATE([Clientes], Clientes_RFM[frecuencia_dias] >= 2)` | 2.064 |
| Tasa de recompra | `DIVIDE([Clientes recurrentes], [Clientes])` | 2,17 % |
| % clientes segmento | `DIVIDE([Clientes], CALCULATE([Clientes], ALL(Clientes_RFM[segmento])))` | por segmento |
| % ingreso segmento | `DIVIDE([Ingreso clientes], CALCULATE([Ingreso clientes], ALL(Clientes_RFM[segmento])))` | por segmento |
| Recompra 12 meses | Media ponderada por tamaño de cohorte de `Cohortes_acum[pct_acumulado]` para `plazo_meses = 12`, entre 100 | 3,40 % |
| CLV 12 meses | `DIVIDE(SUMX(CLV_cohorte, clv12_medio * clientes), SUM(CLV_cohorte[clientes]))` | 143,52 |

Hay además medidas de texto con formato (`FORMAT`) para mostrar cifras completas en tarjetas, que abrevian los números grandes. Una medida no puede llamarse igual que una columna de su tabla, por lo que el ingreso se llama «Ingreso total».

## 4. Página «Resumen ejecutivo»

- **Cifras clave (6 tarjetas):** Ingreso total (13,49 mill.), Nº de pedidos (98.199), Ticket medio (137,42), Envío sobre ventas (16,6 %), % entregas tardías (6,8 %), Puntuación media (4,16).
- **Filtros:** Año y Estado del cliente. No se incluye filtro de categoría: solo cambiaría las medidas de ventas y no las de entregas (que son del pedido), lo que confundiría.
- **Gráficos:**
  1. Ingreso mensual, ene 2017 a ago 2018 (20 columnas; filtro «Periodo de análisis»; pico 2017-11 = 1.003.862,14).
  2. Top 10 categorías por ingreso (health_beauty 1.255.695,13 la primera).
  3. Top 10 estados por ingreso (SP 5.163.867,22 el primero).
  4. % de entregas tardías por mes de compra, con línea de referencia en el 6,8 % (picos: 2017-11 12,4 %, 2018-02 14,1 %, 2018-03 19,0 %).
- Los visuales se filtran entre sí al hacer clic. Las medidas de entregas y valoración no responden a una selección de categoría porque dependen del pedido, no del item.

## 5. Página «Clientes»

- **Cifras clave (4 tarjetas):** Clientes (94.983), Tasa de recompra (2,17 %), Recompra a 12 meses (3,40 %), CLV a 12 meses (143,52).
- **Gráficos:**
  1. Cada segmento: % de clientes frente a % del ingreso (segmento 7 «Inactivos alto valor»: 14,4 % de clientes y 35,5 % del ingreso; segmento 8: 45,0 % y 22,2 %).
  2. Mapa de calor de cohortes: % de cada cohorte que vuelve en cada mes (la columna 0 es el mismo mes de la primera compra, en otro día).
  3. Recompra acumulada por cohorte, ene-ago 2017 (a 12 meses entre 2,72 % y 3,78 %).
  4. CLV a 12 meses por categoría de la primera compra (de 264,75 en `watches_gifts` a 61,00 en `telephony`), con línea de referencia en la media de 143,52.
- **No lleva filtros de año ni estado:** los segmentos, las cohortes y el CLV se calcularon en Python sobre todo el periodo, y filtrarlos daría cifras incoherentes. Lo indica una nota al pie.

## 6. Página «Validación»

Tabla con las 11 medidas de ventas y entregas que coincide con SQL. Se conserva como evidencia de que Power BI, SQL y Python usan las mismas cifras (se puede ocultar en la versión final).

## 7. Limitaciones

- Valor en **ingresos**, no en beneficio: no hay márgenes ni costes de captación.
- Las tablas de Python son una **foto**: si cambian los datos o los umbrales de los segmentos, hay que **volver a ejecutar el bloque 9 del notebook 03** y actualizar Power BI.
- Los visuales de clientes **no responden** a los filtros de año y estado (diseño deliberado, ver arriba).
- El dataset termina en septiembre de 2018 (2016 y los últimos días de 2018 están incompletos), por eso la evolución se limita a enero de 2017 a agosto de 2018.
- Los pedidos de los últimos meses aún en camino no entran en los KPIs de entrega (solo entregados), lo que puede sesgar a la baja los tiempos de los meses finales.

## 8. Cómo reproducir

1. Ejecutar los scripts de `sql/` hasta `09_vistas_bi.sql` y el notebook `03_analisis_clientes.py` completo (incluido el bloque 9).
2. En Power BI Desktop: **Obtener datos > Base de datos de SQL Server**, servidor `localhost\SQLEXPRESS`, base `OlistEcommerce`, modo **Importar**. Cargar las vistas `vw_bi_pedidos` y `vw_bi_items` y las cinco tablas `bi_*`.
3. Renombrar las tablas (Pedidos, Items, Clientes_RFM, Cohortes, Cohortes_acum, CLV_cohorte, CLV_categoria, Recompra_cat), crear el Calendario, las tres relaciones y las medidas de la sección 3.
4. Si Power BI muestra un error de certificado al conectar, desmarcar **Cifrar conexiones** en la ventana de credenciales.
