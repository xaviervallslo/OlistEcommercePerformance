# Fase 2 · Auditoría de los datos

**Proyecto:** E-commerce Business Performance & Profitability  
**Dataset:** Olist, *Brazilian E-Commerce Public Dataset* (Kaggle). Datos reales anonimizados, Brasil, 2016-2018.  
**Objetivo de la fase:** saber qué datos hay, cuáles son fiables y qué límites tienen, antes de calcular ninguna cifra.

> Convención del proyecto: se distingue siempre entre **dato** (lo que dicen los ficheros), **cálculo** (cifra derivada de los datos) y **supuesto** (decisión de método nuestra).

---

## 1. Ficheros y recuentos (dato)

| Fichero | Filas | Columnas | Nulos relevantes |
|---|---:|---:|---|
| customers | 99.441 | 5 | Ninguno |
| geolocation | 1.000.163 | 5 | Ninguno |
| order_items | 112.650 | 7 | Ninguno |
| order_payments | 103.886 | 5 | Ninguno |
| orders | 99.441 | 8 | `order_approved_at` 160 · `order_delivered_carrier_date` 1.783 · `order_delivered_customer_date` 2.965 |
| products | 32.951 | 9 | 610 sin categoría, nombre, descripción ni fotos · 2 sin peso ni medidas |
| order_reviews | 99.224 | 7 | Título del comentario 87.656 · mensaje 58.247 (los comentarios son opcionales) |
| sellers | 3.095 | 4 | Ninguno |
| category_translation | 71 | 2 | Ninguno |

Los recuentos de filas coinciden con los publicados para el dataset original. La errata `product_name_lenght` / `product_description_lenght` viene del dataset original y se corrige a `length` en el modelo.

## 2. Hallazgos

### Pedidos y estados (dato)

| Estado | Pedidos |
|---|---:|
| delivered | 96.478 |
| shipped | 1.107 |
| canceled | 625 |
| unavailable | 609 |
| invoiced | 314 |
| processing | 301 |
| created | 5 |
| approved | 2 |

- Los nulos de fechas de entrega **no son errores**: corresponden a pedidos cancelados, no disponibles o aún en curso.
- **Anomalía real:** 8 pedidos figuran como `delivered` sin fecha de entrega (2.965 nulos de entrega, de los cuales 2.957 no son `delivered`). Se excluyen de los KPIs de entrega; la vista de entregas confirma 96.470 = 96.478 − 8.

### Claves e integridad (dato)

- `order_id` sin duplicados en `orders`; `customer_id` sin duplicados en `customers`.
- **`customer_id` cambia en cada pedido**; la recurrencia se mide con `customer_unique_id`: 96.096 clientes únicos para 99.441 pedidos.
- Ningún `product_id` ni `seller_id` de los items falta en sus tablas de origen (integridad referencial correcta).
- **551 pedidos con más de una review** (543 con dos y 4 con tres). Además, 99.224 reviews frente a 98.410 `review_id` distintos: `review_id` se repite en 789 casos entre pedidos distintos, sin filas duplicadas en el mismo pedido.
- **2.961 pedidos con más de un pago.**
- **775 pedidos sin ningún item:** 603 `unavailable`, 164 `canceled`, 5 `created`, 2 `invoiced`, 1 `shipped`.
- **Importe de items frente a pagos:** en 249 de 98.665 pedidos la diferencia supera 1 (0,25 %). En el resto, el pago equivale a precio más envío. Causa aún sin investigar.

### Periodo cubierto (dato)

- Primer pedido: 2016-09-04. Último pedido: 2018-10-17.
- Pedidos por año: 2016 → 329 · 2017 → 45.101 · 2018 → 54.011.
- Meses con actividad normal: **de enero de 2017 a agosto de 2018** (20 meses seguidos). 2016 solo tiene 4, 324 y 1 pedidos en septiembre, octubre y diciembre. Septiembre y octubre de 2018 tienen 16 y 4 pedidos.

| Mes | Pedidos | Mes | Pedidos |
|---|---:|---|---:|
| 2017-01 | 800 | 2018-01 | 7.269 |
| 2017-02 | 1.780 | 2018-02 | 6.728 |
| 2017-03 | 2.682 | 2018-03 | 7.211 |
| 2017-04 | 2.404 | 2018-04 | 6.939 |
| 2017-05 | 3.700 | 2018-05 | 6.873 |
| 2017-06 | 3.245 | 2018-06 | 6.167 |
| 2017-07 | 4.026 | 2018-07 | 6.292 |
| 2017-08 | 4.331 | 2018-08 | 6.512 |
| 2017-09 | 4.285 | 2018-09 | 16 |
| 2017-10 | 4.631 | 2018-10 | 4 |
| 2017-11 | 7.544 | | |
| 2017-12 | 5.673 | | |

## 3. Registro de calidad y tratamiento

| # | Problema | Riesgo si no se trata | Tratamiento |
|---|---|---|---|
| 1 | 610 productos sin categoría | Ventas por categoría incompletas | Se agrupan como `sin_categoria` |
| 2 | 2 productos sin peso ni medidas | Impacto menor en análisis de envío | Se documentan; quedan en el grupo «sin peso» |
| 3 | 8 pedidos `delivered` sin fecha de entrega | KPIs de entrega distorsionados | Se excluyen de los KPIs de entrega |
| 4 | 775 pedidos sin items | Pedidos sin ingreso | Se excluyen del ingreso |
| 5 | 8 pedidos en estados intermedios sin items (`created`, `invoiced`, `shipped`) | Incoherencia de estado | Se documentan; no entran en ingresos |
| 6 | 551 pedidos con varias reviews | Pedidos duplicados al cruzar con reviews | Una review por pedido: la más reciente |
| 7 | 2.961 pedidos con varios pagos | Filas multiplicadas al cruzar con pagos | Agregar pagos por pedido antes de cruzar |
| 8 | 249 pedidos donde items y pagos no cuadran | Diferencias de ingreso | Pendiente de investigar; el ingreso usa `price`, no el pago |
| 9 | Meses incompletos (2016 y sep-oct 2018) | Caídas falsas en gráficas de evolución | Evolución y crecimiento solo de ene-2017 a ago-2018 |
| 10 | `review_id` repetido entre pedidos | Imposible usarlo como clave primaria | Clave propia `review_sk` |

## 4. Decisiones de método cerradas (supuestos)

1. **Periodo de análisis temporal:** enero de 2017 a agosto de 2018, solo para evolución de ventas, crecimiento y cohortes. Los totales, categorías, estados y productos usan todo el periodo.
2. **Ingreso comercial** = suma del precio (`price`) de los items, **sin envío**, excluyendo pedidos cancelados y no disponibles.
3. **Entregas y retrasos** solo sobre pedidos entregados.
4. **Recurrencia** medida con `customer_unique_id`.
5. **Comparación interanual** con los mismos meses (enero-agosto de 2018 frente a enero-agosto de 2017).

## 5. Limitación metodológica general

Olist ofrece precios y costes de envío, pero **no el coste de adquisición de los productos, gastos generales ni inversión publicitaria**. Por tanto:

- Se analizan **ingresos comerciales** y **envío cobrado al cliente**.
- No se calcula beneficio ni rentabilidad real.
- Cualquier margen requeriría supuestos explícitos y quedaría marcado como estimación.
