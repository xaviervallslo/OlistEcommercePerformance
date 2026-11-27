# Fases 3 y 4 · Modelo de datos, KPIs y decisiones

**Proyecto:** E-commerce Business Performance & Profitability (dataset Olist)  
**Herramientas:** SQL Server 2025 Express + SSMS 22 · Python (Pandas, SQLAlchemy) para la carga  
**Moneda:** reales brasileños (la del dataset). Todas las cifras son de este dataset.

> **Cómo leer este documento.** Las cifras de las tablas son **datos** obtenidos con los scripts de la carpeta `sql/`. Las frases marcadas como *cálculo* son derivadas de esos datos. Las marcadas como *hipótesis* o *supuesto* **no están demostradas por el dataset**.

---

## 1. Modelo de datos

```
CSV originales (data/raw)  →  stg.*  (copia fiel, todo texto)  →  dbo.*  (tipos y claves)  →  vistas analíticas
```

| Capa | Objetos |
|---|---|
| Carga (`stg`) | 9 tablas, una por CSV, todo como texto. Recuentos validados contra los CSV. |
| Final (`dbo`) | `customers`, `sellers`, `category_translation`, `products`, `orders`, `order_items`, `order_payments`, `order_reviews`, `geolocation_zip` |
| Vistas | `vw_items_validos`, `vw_entregas`, `vw_review_pedido` |

**Claves foráneas:** 7 (orders→customers; order_items→orders, products y sellers; order_payments→orders; order_reviews→orders; products→category_translation). Todas aceptaron los datos: no hay pagos, items ni reviews que apunten a pedidos inexistentes.

**Decisiones de diseño**

- Importes en `DECIMAL(10,2)` (nunca `FLOAT`); fechas en `DATETIME2(0)`.
- `order_reviews` usa una clave propia (`review_sk`) porque `review_id` se repite en 789 casos entre pedidos distintos.
- `geolocation_zip`: **una fila por código postal** (media de coordenadas). El fichero original tiene 1.000.163 filas para 19.015 códigos y cruzarlo tal cual multiplicaría los registros. Resultado: 19.011 códigos (31 filas con coordenadas imposibles descartadas: puntos en España, Texas o Argentina asignados a municipios brasileños; se conserva Fernando de Noronha, código 53990).
- *Supuesto:* 2 categorías sin traducción en el CSV (`pc_gamer`, 3 productos; `portateis_cozinha_e_preparadores_de_alimentos`, 10 productos) se añadieron a mano. Son las únicas filas de `category_translation` que no vienen de Olist.

**Control final del modelo (dato):** recuentos idénticos a staging; 7 claves foráneas; cruzar clientes con geolocalización da 99.441 filas y cruzar items con pedidos y productos da 112.650 (no se multiplican filas); la suma de precios es **13.591.643,70** en staging y en la tabla final.

## 2. Definiciones y reglas de negocio

| Concepto | Definición | Tipo |
|---|---|---|
| Ingreso comercial | Suma de `price` de los items, **sin envío**, de pedidos no cancelados ni no disponibles | Supuesto cerrado |
| Pedido válido | Pedido que no está `canceled` ni `unavailable` | Supuesto |
| Cliente | `customer_unique_id` con al menos un pedido válido | Supuesto |
| Tasa de recompra (KPI principal) | Cliente con compras en **dos o más días distintos** (los pedidos del mismo día cuentan como una sola compra) | Supuesto |
| Entrega tardía | El cliente la recibe en un día posterior al día estimado (se compara por día, no por hora) | Supuesto |
| Mala valoración | Puntuación 1 o 2 sobre 5; una review por pedido (la más reciente) | Supuesto |
| Recogida fuera de plazo | El transportista recoge el paquete en un día posterior a la fecha límite de envío del vendedor | Supuesto |
| Periodo temporal | Enero 2017 a agosto 2018 (solo evolución, crecimiento y cohortes) | Supuesto cerrado |

**El ingreso comercial incluye pedidos aún no entregados** (enviados, facturados, en proceso y aprobados: 272.902,63, cálculo). El «ingreso entregado» es 13.221.498,11, el 98 % del anterior.

## 3. Resultados

### 3.1 Comercial

**Cifras generales (dato)**

| Indicador | Valor |
|---|---:|
| Pedidos válidos | 98.199 |
| Items vendidos | 112.101 |
| **Ingreso comercial** | **13.494.400,74** |
| Envío cobrado | 2.241.126,29 |
| Ticket medio por pedido (sin envío) | 137,42 |
| Excluido (cancelados y no disponibles) | 97.242,96 (467 pedidos, 0,7 % del ingreso bruto, cálculo) |

**Evolución de las ventas (ene 2017 a ago 2018)**

| Mes | Pedidos | Ingreso | Ticket medio | Crec. mensual |
|---|---:|---:|---:|---:|
| 2017-01 | 787 | 120.098,27 | 152,60 | |
| 2017-02 | 1.718 | 244.959,35 | 142,58 | 104,0 % |
| 2017-03 | 2.617 | 368.341,32 | 140,75 | 50,4 % |
| 2017-04 | 2.377 | 353.842,98 | 148,86 | −3,9 % |
| 2017-05 | 3.640 | 503.159,19 | 138,23 | 42,2 % |
| 2017-06 | 3.205 | 429.916,61 | 134,14 | −14,6 % |
| 2017-07 | 3.946 | 492.287,30 | 124,76 | 14,5 % |
| 2017-08 | 4.272 | 568.245,79 | 133,02 | 15,4 % |
| 2017-09 | 4.227 | 621.415,91 | 147,01 | 9,4 % |
| 2017-10 | 4.547 | 660.179,62 | 145,19 | 6,2 % |
| 2017-11 | 7.421 | 1.003.862,14 | 135,27 | 52,1 % |
| 2017-12 | 5.618 | 742.183,79 | 132,11 | −26,1 % |
| 2018-01 | 7.187 | 945.456,29 | 131,55 | 27,4 % |
| 2018-02 | 6.624 | 837.895,43 | 126,49 | −11,4 % |
| 2018-03 | 7.168 | 981.051,06 | 136,87 | 17,1 % |
| 2018-04 | 6.919 | 993.592,98 | 143,60 | 1,3 % |
| 2018-05 | 6.833 | 992.871,75 | 145,31 | −0,1 % |
| 2018-06 | 6.145 | 863.265,53 | 140,48 | −13,1 % |
| 2018-07 | 6.233 | 878.044,27 | 140,87 | 1,7 % |
| 2018-08 | 6.421 | 848.860,10 | 132,20 | −3,3 % |

**Comparación justa (mismos meses)**

| | Pedidos | Ingreso |
|---|---:|---:|
| Ene-ago 2017 | 22.562 | 3.080.850,81 |
| Ene-ago 2018 | 53.530 | 7.341.037,41 |
| Variación (cálculo) | +137 % | +138 % |

- El crecimiento viene de **más pedidos, no de un ticket mayor**: el ticket medio se mueve entre 125 y 153 sin tendencia clara.
- Dentro de 2018 el volumen mensual **no crece** (ingreso entre 837.895 y 993.593). Se desconoce la causa (saturación, captación o estacionalidad). Parte de la desaceleración interanual se debe a que la base de 2017 era pequeña y crecía deprisa.
- **Noviembre de 2017** es el mes más alto de todo el periodo. El **24 de noviembre** hay 1.166 pedidos (152.653,74 de ingreso), unas 5,8 veces la media de los nueve días anteriores (cálculo) y el 15,2 % del ingreso del mes (cálculo). *Hipótesis:* efecto Black Friday; los datos muestran el pico, no su causa. El dataset no incluye el Black Friday de 2018.

**Categorías (top 10 por ingreso, dato)**

| Categoría | Ingreso | % | Precio medio por item | Envío / ventas |
|---|---:|---:|---:|---:|
| health_beauty | 1.255.695,13 | 9,3 % | 130,34 | 14,5 % |
| watches_gifts | 1.198.185,21 | 8,9 % | 200,70 | 8,4 % |
| bed_bath_table | 1.035.964,06 | 7,7 % | 93,36 | 19,7 % |
| sports_leisure | 979.740,92 | 7,3 % | 114,06 | 17,1 % |
| computers_accessories | 904.322,02 | 6,7 % | 116,22 | 16,2 % |
| furniture_decor | 727.465,05 | 5,4 % | 87,67 | 23,7 % |
| housewares | 626.825,80 | 4,6 % | 90,65 | 23,2 % |
| cool_stuff | 620.770,49 | 4,6 % | 164,27 | 13,4 % |
| auto | 586.585,73 | 4,3 % | 139,53 | 15,7 % |
| garden_tools | 481.009,94 | 3,6 % | 111,14 | 20,5 % |

74 categorías en total (73 con traducción más `sin_categoria`). Las 14 primeras suman el 74,3 % del ingreso. `bed_bath_table` es la de **mayor demanda** entre las 14 visibles (9.399 pedidos); `watches_gifts` es la de **mayor valor por venta** (precio medio 200,70).

**Estados del cliente (dato)**

| Estado | Pedidos | Ingreso | % | Envío / ventas | Crec. ene-ago |
|---|---:|---:|---:|---:|---:|
| SP | 41.125 | 5.163.867,22 | 38,3 % | 13,8 % | +166,3 % |
| RJ | 12.697 | 1.811.623,42 | 13,4 % | 16,8 % | +103,7 % |
| MG | 11.496 | 1.573.508,20 | 11,7 % | 17,1 % | +152,4 % |
| RS | 5.415 | 742.559,78 | 5,5 % | 18,1 % | +111,3 % |
| PR | 4.982 | 676.883,06 | 5,0 % | 17,3 % | +135,8 % |
| SC | 3.599 | 518.578,28 | 3,8 % | 17,2 % | +134,4 % |
| BA | 3.344 | 507.108,83 | 3,8 % | 19,7 % | +112,8 % |

- SP + RJ + MG = **63,4 %** del ingreso; los 6 primeros estados, 77,7 %. La concentración en SP **aumenta**: pasa de 36,1 % a 40,3 % de cuota entre ene-ago 2017 y 2018.
- **RJ**, el segundo mercado, crece por debajo de la media (+103,7 % frente a +138 %) y pierde 2,1 puntos de cuota. *Hipótesis:* puede relacionarse con sus retrasos de entrega (ver 3.4); los datos solo muestran la coincidencia.
- **Por origen del vendedor**, SP genera el **64,4 %** del ingreso (1.822 vendedores), PR el 9,3 %, MG el 7,4 % y RJ el 6,2 %. La oferta está más concentrada que la demanda.
- Los porcentajes de crecimiento de estados pequeños (RR +609 %, AC −16,9 %) parten de bases diminutas y **no deben leerse como tendencia**.
- No se puede medir el mercado sin explotar por estado: el dataset no incluye población ni renta.

### 3.2 Producto

- **32.729** productos con ventas válidas (de 32.951 en catálogo: unos 222 sin ventas, cálculo).
- El mejor producto aporta el **0,47 %** del ingreso; los diez primeros, en torno al 3,3 % (cálculo). **No hay dependencia de un producto estrella.**
- Top 1 % de productos: **24,5 %** del ingreso · top 10 %: **60,8 %** · top 20 %: **74,8 %**.
- **17.983** productos se vendieron una sola vez (54,9 %, cálculo): cola larga. Se desconoce cuánto ingreso aportan.
- El top 10 mezcla productos de **volumen** (hasta 527 unidades) y de **valor** (un producto de `computers` aporta 48.899,34 con 35 unidades). El ranking mide ingreso, **no beneficio**.

### 3.3 Clientes

| Pedidos por cliente | Clientes | % clientes | % ingreso |
|---:|---:|---:|---:|
| 1 | 92.096 | 96,96 % | 94,44 % |
| 2 | 2.651 | 2,79 % | 4,82 % |
| 3 o más | 236 | 0,25 % | 0,74 % |

- **94.983** clientes con pedido válido. Con dos o más pedidos: 2.887 (**3,04 %**), que aportan el 5,56 % del ingreso (cálculo). Un cliente recurrente gasta de media unos 260 frente a unos 138 (cálculo).
- **836 de los 2.887** segundos pedidos llegan en la primera hora y 869 el mismo día. *Hipótesis:* compras divididas, no recompra real.
- **Tasa de recompra (KPI principal): 2,17 %** (2.064 clientes con compras en dos o más días distintos, de 94.983; cálculo del notebook 03). Una versión anterior daba 2,12 %, que era un mínimo por construcción. Con 12 meses de observación, las cohortes de ene-ago 2017 llegan a en torno al 3,4 % (ver `docs/03`). El 3,04 % cuenta a cualquier cliente con dos o más pedidos, aunque sean del mismo día.
- Tiempo hasta la segunda compra, sin el mismo día: **mediana 75 días, media 115,6**. Tramos: 1-30 días 29,7 % · 31-90 días 24,9 % · 91-180 días 21,0 % · más de 180 días 24,4 %. Más de la mitad (54,7 %) vuelve en los primeros 90 días.
- *Cautela:* el dataset termina en agosto de 2018, lo que sesga los tiempos a la baja y puede infravalorar la recompra a largo plazo.
- *Lectura:* el crecimiento depende de **captar clientes nuevos**.
- La segmentación RFM, las cohortes, el valor del cliente y las pruebas estadísticas están en `docs/03_analisis_avanzado_python.md`.

### 3.4 Operaciones

**Entregas (dato)**

| Indicador | Valor |
|---|---:|
| Pedidos entregados analizados | 96.470 |
| Entregas tardías | 6.534 (**6,8 %**) |
| Media de días de entrega | 12,5 (mediana 10, p90 23) |
| Plazo estimado medio | 24,4 días |
| Retraso medio de los tardíos | 10,6 días (mediana 7) |
| Entregas anteriores a la compra | 0 |

El plazo prometido supera de media en unos 12 días a la entrega real (cálculo), lo que explica que solo el 6,8 % llegue tarde.

**Retrasos por mes de compra:** entre 1,2 % y 6,6 % la mayor parte del periodo, con tres picos: **nov 2017 12,4 %**, **feb 2018 14,1 %** y **mar 2018 19,0 %**.

**Retrasos por estado (extracto):** AL 21,4 % · MA 17,4 % · SE 15,2 % · CE 13,8 % · BA 12,2 % · **RJ 12,1 %** (12.350 pedidos) · MG 4,6 % · SP 4,5 % · PR 4,0 %. RJ aporta alrededor del 23 % de todos los retrasos (cálculo). En feb-mar 2018 casi todos los estados con volumen empeoran (SP 4,5 % → 8,4 %, MG 4,6 % → 14,6 %, RJ 12,1 % → 34,3 %): fue un deterioro **generalizado**.

**Retraso y valoración (una review por pedido)**

| Situación | Pedidos con review | Puntuación media | % malas (1-2) |
|---|---:|---:|---:|
| A tiempo | 89.443 | 4,29 | 9,3 % |
| Tarde | 6.381 | 2,27 | 62,4 % |
| 1 a 3 días tarde | 1.852 | 3,29 | 32,1 % |
| 4 a 7 días tarde | 1.748 | 2,10 | 67,6 % |
| 8 a 14 días tarde | 1.446 | 1,67 | 80,2 % |
| Más de 14 días tarde | 1.335 | 1,72 | 78,4 % |

- Los pedidos tardíos (6,7 % de los pedidos con valoración) generan en torno a **un tercio de todas las malas valoraciones** (cálculo con porcentajes redondeados).
- *Cautela:* es una asociación, no una causa demostrada. El 9,3 % de pedidos a tiempo también recibe mala nota.
- 646 pedidos entregados no tienen valoración (0,7 %).

**Vendedores**

- 2.970 vendedores con entregas. Solo 1.278 de 98.666 pedidos (1,3 %) tienen items de varios vendedores.
- Los 20 vendedores con más retrasos acumulan el **24,6 %** de los retrasos. Los 10 primeros son de SP y grandes (930 a 1.819 pedidos; 5,3 % a 10,5 % de entregas tardías).
- Los peores por porcentaje (mínimo 50 pedidos) están entre el **17 % y el 30 %**.
- Los retrasos están **repartidos**; no los explican unos pocos vendedores.

**¿Dónde se pierde el tiempo?**

| | Recogida fuera de plazo | Días hasta la recogida | Días de transporte |
|---|---:|---:|---:|
| A tiempo | 4,6 % | 3,0 | 7,9 |
| Tarde | 22,3 % | 6,0 | 27,9 |

- Cerca del **78 %** de los pedidos tardíos llegó tarde aunque el vendedor entregó a tiempo (cálculo). De los 23 días extra de un pedido tardío, el **87 % se pierde en el transporte** (cálculo).
- Aun así, cuando la recogida va fuera de plazo el pedido acaba tarde en el 26,2 % de los casos, frente al 5,6 % si va a tiempo (cálculo).
- Los datos **no identifican al transportista** y no separan trayecto, almacén y última milla.

**Desglose mensual (dato)**

| Mes | Hasta recogida | Transporte | Plazo prometido | % tardíos |
|---|---:|---:|---:|---:|
| 2017-07 | 3,0 | 8,4 | 24,0 | 2,8 % |
| 2017-11 | 4,0 | 11,1 | 23,2 | 12,4 % |
| 2017-12 | 3,6 | 11,7 | 28,3 | 7,5 % |
| 2018-02 | 3,5 | 13,4 | 25,2 | 14,1 % |
| 2018-03 | 3,3 | 13,0 | 22,7 | 19,0 % |
| 2018-04 | 2,8 | 8,6 | 24,3 | 4,5 % |
| 2018-06 | 2,6 | 6,5 | 28,4 | 1,2 % |
| 2018-08 | 2,6 | 5,1 | 15,8 | 6,2 % |

- En feb-mar 2018 la recogida **no empeora**; se dispara el transporte (de 8-9 a 13 días). La causa no está en los datos.
- En noviembre de 2017 empeoran ambos tramos y el plazo prometido no cambió.
- **Margen medio** (plazo prometido menos tiempo real, cálculo): mar 2018 6,4 días → 19,0 % tardíos · feb 2018 8,3 → 14,1 % · nov 2017 8,1 → 12,4 % · abr 2018 12,9 → 4,5 % · jun 2018 19,3 → 1,2 %. A menor margen, más retrasos; la relación es clara pero no exacta (por ejemplo, dic 2017 y may 2018 tienen más retrasos de los que el margen sugiere).
- *Lectura:* parte del problema es de **calibración de la promesa** y no solo de capacidad. Un plazo más largo reduce retrasos, pero podría reducir ventas; el dataset no mide ese efecto.
- *Cautela:* los pedidos de los últimos meses aún en camino no entran (solo entregados), lo que puede sesgar a la baja los tiempos de jun-ago 2018.

### 3.5 Finanzas: envío cobrado

**Qué mide.** `freight_value` es el envío **cobrado al cliente** (el pago coincide con precio más envío en el 99,75 % de los pedidos). **No es el coste logístico real de la empresa**, que el dataset no incluye.

- Envío medio: 16,6 % de las ventas (2.241.126,29 sobre 13.494.400,74, cálculo).
- 111.552 de 112.101 items tienen distancia calculada (distancia aproximada en línea recta entre códigos postales).

| Distancia vendedor-cliente | Items | Precio medio | Envío medio | Envío / ventas |
|---|---:|---:|---:|---:|
| Menos de 100 km | 20.825 | 99,85 | 11,75 | 11,8 % |
| 100 a 500 km | 43.200 | 117,20 | 18,40 | 15,7 % |
| 500 a 1.000 km | 29.929 | 119,82 | 21,14 | 17,6 % |
| 1.000 a 2.000 km | 11.253 | 151,44 | 29,29 | 19,3 % |
| Más de 2.000 km | 6.345 | 157,43 | 35,87 | 22,8 % |

| Peso | Items | Precio medio | Envío medio | Envío / ventas |
|---|---:|---:|---:|---:|
| Menos de 500 g | 44.399 | 75,23 | 15,19 | 20,2 % |
| 500 g a 2 kg | 41.682 | 112,29 | 17,79 | 15,8 % |
| 2 a 5 kg | 11.587 | 179,11 | 22,65 | 12,6 % |
| 5 a 10 kg | 8.593 | 183,81 | 30,60 | 16,7 % |
| Más de 10 kg | 5.273 | 332,61 | 54,56 | 16,4 % |

- **La distancia encarece el envío:** el envío medio se triplica de los pedidos cercanos a los más lejanos y su peso sobre las ventas casi se duplica. Los items a más de 1.000 km son el 15,8 % del total y concentran en torno al 25 % del envío cobrado (cálculo con promedios redondeados).
- **El peso influye en el importe, pero no en el porcentaje:** la mayor carga relativa (20,2 %) recae en productos de menos de 500 g, que son el 39,8 % de los items (cálculo).
- *Hipótesis:* el envío tiene un componente mínimo casi fijo que penaliza al producto barato y ligero; los clientes lejanos solo compran artículos de más valor porque un envío caro no compensa en uno barato (el precio medio sube con la distancia).

## 4. Síntesis para la dirección

| Pregunta | Respuesta con datos |
|---|---|
| ¿Cómo evolucionan las ventas? | Ingreso ene-ago 2018 un 138 % por encima de 2017, con volumen mensual estancado en 2018 |
| ¿Qué categorías generan más ingresos? | health_beauty (9,3 %), watches_gifts (8,9 %), bed_bath_table (7,7 %); concentración moderada |
| ¿Qué regiones tienen más peso? | SP 38,3 % del ingreso (64,4 % por origen del vendedor); la concentración aumenta |
| ¿Hay concentración en productos? | Moderada: el mejor producto pesa 0,47 %, el 20 % superior aporta 74,8 % |
| ¿Qué porcentaje de clientes vuelve? | 2,17 % (3,04 % contando pedidos del mismo día); en torno al 3,4 % a 12 meses en las cohortes de 2017 |
| ¿Cuánto tarda en volver? | Mediana de 75 días entre la primera y la segunda compra |
| ¿Qué porcentaje de pedidos llega tarde? | 6,8 %, con picos del 12 % al 19 % |
| ¿Qué vendedores tienen problemas? | Repartidos: los 20 primeros solo suman el 24,6 % de los retrasos |
| ¿Cómo afecta el retraso a las valoraciones? | Nota de 4,29 a tiempo frente a 2,27 con retraso; un tercio de las malas valoraciones |
| ¿Qué impacto tiene el transporte? | Envío cobrado de 16,6 % de las ventas; 11,8 % cerca y 22,8 % a más de 2.000 km |
| ¿Dónde hay oportunidades? | Ver más abajo (líneas de trabajo, no resultados demostrados) |

**Líneas de trabajo que sugieren los datos** (a validar; no son conclusiones demostradas):

1. **Retención:** más del 97 % de los clientes compra una sola vez y más de la mitad de las recompras reales ocurre en los primeros 90 días.
2. **Logística:** el retraso nace sobre todo en el transporte, no en los vendedores; actuar sobre el transportista y sobre la calibración del plazo prometido en picos de demanda (Black Friday, feb-mar).
3. **Segundo mercado (RJ):** 12,1 % de entregas tardías y crecimiento por debajo de la media.
4. **Dependencia geográfica:** acercar la oferta al cliente captando vendedores fuera de SP reduciría distancias y envío.
5. **Envío en productos baratos y ligeros:** la mayor carga relativa recae en ellos.

## 5. Limitaciones

- **No hay costes** de adquisición, gastos generales ni inversión publicitaria: no se calcula beneficio ni rentabilidad real.
- El envío es lo **cobrado al cliente**, no el coste logístico de la empresa.
- No se identifica al **transportista**, ni se separan trayecto, almacén y última milla.
- No hay población ni renta por estado: no se puede medir mercado sin explotar.
- La geolocalización es **aproximada** (centro del código postal). 279 clientes y 7 vendedores no tienen posición; 549 items quedan fuera del análisis de distancia.
- El dataset **termina en agosto de 2018**: sesga la recompra y los tiempos de entrega de los últimos meses, y no incluye el Black Friday de 2018.
- Los porcentajes de estados con pocos pedidos son poco fiables.
- Los 249 pedidos cuyo importe de items no cuadra con los pagos siguen sin explicar.
- Las asociaciones (retraso y valoración, retraso y crecimiento de RJ) **no demuestran causalidad**.

## 6. Cómo reproducir

1. Descargar el dataset de Olist (Kaggle) y extraer los 9 CSV en `data/raw/` (no se modifican).
2. Ejecutar en SSMS `sql/01_crear_base_y_tablas.sql`.
3. Ejecutar `notebooks/02_carga_staging.py` (ajustar la ruta de los CSV). Debe imprimir 9 líneas con recuentos idénticos CSV y SQL Server.
4. Ejecutar `sql/02_carga_final_y_validacion.sql`, **una sola vez**.
5. Ejecutar `sql/03_geolocalizacion.sql` y `sql/04_vistas_analiticas.sql`.
6. Ejecutar los scripts de KPIs `sql/05` a `sql/08` (se pueden lanzar por bloques).

Requisitos: SQL Server 2025 Express (instancia `SQLEXPRESS`), SSMS, Python con `pandas`, `sqlalchemy` y `pyodbc`, y ODBC Driver 18 for SQL Server. Si SSMS muestra un error de certificado al conectar, marcar «Confiar en el certificado del servidor».

## 7. Pendiente

- La Fase 5 (Python) está documentada en `docs/03_analisis_avanzado_python.md`.
- **Fase 6 (Power BI):** dashboard ejecutivo de ventas y rendimiento, y dashboard de clientes.
- **Fase 7:** informe de recomendaciones.
- **Fase 8:** documentación final y publicación en GitHub.
- Investigar los 249 pedidos donde items y pagos no cuadran.
