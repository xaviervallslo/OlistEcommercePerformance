# Fase 7 · Informe de conclusiones y recomendaciones

**Proyecto:** E-commerce Business Performance & Profitability (dataset Olist)  
**Destinatario:** dirección de la empresa (lectura no técnica)  
**Fuentes:** scripts de `sql/`, `notebooks/03_analisis_clientes.py` y los dashboards de `powerbi/`. El detalle de cada cifra está en `docs/01` a `docs/04`.  
**Moneda:** reales brasileños (BRL). Todo es valor en ingresos, no beneficio.

> Convención: **dato** (viene de Olist), **cálculo** (derivado con una regla documentada) y **supuesto** (decisión de método nuestra).

---

## 1. Resumen ejecutivo

Olist más que duplicó su negocio en un año (+138 % de ingreso de enero a agosto de 2018 frente al mismo periodo de 2017). Sin embargo, el ingreso mensual dejó de crecer durante 2018, y casi todo depende de clientes que compran una sola vez: solo el 2,17 % vuelve.

**Cuatro conclusiones**

1. **Crecimiento fuerte, pero frenado desde finales de 2017.** De enero a agosto, el ingreso pasó de 3,08 mill. BRL (2017) a 7,34 mill. BRL (2018). Dentro de 2018, el ingreso mensual se mueve entre 0,84 y 0,99 mill. BRL, sin tendencia al alza.
2. **Es un negocio de compra única.** El 96,96 % de los clientes hizo un solo pedido. El CLV a 12 meses (143,52 BRL) apenas supera el ticket medio (137,42 BRL): un cliente vale, en la práctica, un pedido.
3. **El valor de un cliente se decide en su primera compra.** El 96,7 % del CLV a 12 meses viene de ella. Los clientes de una sola compra y valor alto son el 23,7 % y generan el 59,0 % del ingreso.
4. **Los retrasos hunden la valoración.** El 6,8 % de las entregas llega tarde. Con retraso, la puntuación media cae de 4,29 a 2,27 y las malas valoraciones pasan del 9,3 % al 62,4 %.

**Acciones prioritarias**

1. Conseguir la segunda compra de los clientes recientes de alto valor (8.809 clientes, 23,5 % del ingreso) mientras siguen en la ventana de 90 días en la que ocurren la mayoría de las recompras.
2. Orientar la captación hacia las categorías cuya primera compra vale más, porque la recompra añade poco (`watches_gifts`: CLV de 264,75 BRL frente a 143,52 de media).
3. Reducir los retrasos en el transporte y ajustar el plazo prometido en los picos de demanda, cuando el margen entre promesa y entrega real se estrecha.

## 2. Contexto y cómo leer las cifras

El análisis usa el dataset público de Olist (9 ficheros CSV, pedidos de 2016 a 2018) y responde a tres preguntas de la dirección: cómo evolucionan las ventas, dónde falla la operación y qué clientes valen más.

- **Periodo.** Los totales usan todo el dataset. Los análisis por mes usan de enero 2017 a agosto 2018: se excluye 2016 (arranque, 329 pedidos) y septiembre–octubre 2018 (el dataset se corta).
- **Ingreso.** Es la suma de los precios de los productos, sin envío, excluyendo pedidos cancelados y no disponibles: 13.494.400,74 BRL en 98.199 pedidos.
- **Cliente.** Es la persona real (`customer_unique_id`), porque Olist crea un `customer_id` nuevo en cada pedido. Hay 94.983 clientes.
- **Herramientas.** SQL Server para el modelo y los KPIs, Python para cohortes, RFM y CLV, y Power BI para los dos dashboards.

| Tipo | Qué es | Ejemplos |
|---|---|---|
| Dato | Viene tal cual de Olist | Precios, fechas de pedido y entrega, puntuaciones |
| Cálculo | Lo obtenemos de los datos con una regla documentada | Ticket medio, % de entregas tardías, tasa de recompra, CLV, segmentos RFM |
| Supuesto | Una decisión nuestra que el dataset no resuelve | «Tarde» = entregado un día posterior al estimado; «mala valoración» = 1 o 2 estrellas; centro aproximado de cada código postal |

Todas las cifras salen de los scripts de SQL y Python del proyecto y coinciden en SQL, Python y Power BI.

## 3. Rendimiento comercial

El negocio creció un 138 % de un año a otro, pero su nivel mensual se estabilizó tras el Black Friday de 2017. El ingreso depende de pocos productos y de una sola región.

**Crecimiento**

- De enero a agosto de 2018 hubo 53.530 pedidos y 7,34 mill. BRL de ingreso, frente a 22.562 pedidos y 3,08 mill. BRL en el mismo periodo de 2017.
- El mes de mayor ingreso es noviembre 2017 (1,00 mill. BRL). El 24 de noviembre hubo 1.166 pedidos, unas 5,8 veces la media de los nueve días anteriores: todo apunta al Black Friday.
- En 2018 el ingreso mensual oscila entre 0,84 y 0,99 mill. BRL, sin crecer. El crecimiento viene de más pedidos, no de un ticket mayor: el ticket medio se mueve entre 125 y 153 BRL todo el periodo.

**Productos y categorías**

- Hay 74 categorías y ninguna domina. Las primeras son `health_beauty` (9,3 % del ingreso), `watches_gifts` (8,9 %) y `bed_bath_table` (7,7 %).
- Por producto, la concentración es alta. De 32.729 productos vendidos, el 1 % más vendido genera el 24,5 % del ingreso y el 10 % genera el 60,8 %.
- 17.983 productos (el 55 %) se vendieron una sola vez: una cola larga que aporta variedad pero poco ingreso.

**Geografía**

- São Paulo (SP) genera el 38,3 % del ingreso, y su peso crece: del 36,1 % al 40,3 % entre enero–agosto de 2017 y de 2018. Con Río de Janeiro (13,4 %) y Minas Gerais (11,7 %) suma el 63,4 %. Río, el segundo mercado, crece menos que la media (+103,7 % frente a +138 %).
- La oferta está aún más concentrada: los vendedores de SP generan el 64,4 % del ingreso. Por eso los pedidos de otros estados recorren más distancia, con más coste de envío y más riesgo de retraso.

## 4. Operaciones y logística

El 6,8 % de las entregas llega tarde (6.534 de 96.470 pedidos entregados). Un retraso convierte a un cliente satisfecho en uno descontento: las malas valoraciones pasan del 9,3 % al 62,4 %.

**Plazos**

- La entrega tarda 12,5 días de media (mediana 10, y el 90 % llega en 23 días o menos). El plazo prometido es de 24,4 días de media: Olist promete casi el doble de lo que tarda. Cuando ese margen se estrecha, los retrasos suben: en marzo 2018 fue de 6,4 días (19,0 % tardíos) y en junio 2018 de 19,3 días (1,2 %).
- Cuando hay retraso, es de 10,6 días de media (mediana 7).

**Cuándo falla**

- Los retrasos se disparan en tres meses: noviembre 2017 (12,4 %), febrero 2018 (14,1 %) y marzo 2018 (19,0 %). Por estado, el peor gran mercado es Río de Janeiro: 12,1 % de entregas tardías y alrededor del 23 % de todos los retrasos.
- Noviembre coincide con el Black Friday. En febrero y marzo el deterioro fue general (Río pasó del 12,1 % al 34,3 %, Minas Gerais del 4,6 % al 14,6 %). La recogida no empeoró, pero el transporte pasó de 8–9 a 13 días. Los datos no identifican al transportista, así que la causa queda abierta.

**Dónde se origina**

- Sobre todo en el transporte: concentra el 87 % del tiempo extra de los pedidos tardíos.
- El vendedor también influye. El 22,3 % de los pedidos tardíos se entregó al transportista fuera de plazo, frente al 4,6 % de los puntuales.
- Los retrasos están repartidos entre vendedores: los 20 con más retrasos, de 2.970, solo suman el 24,6 %.

**Efecto en el cliente**

- La puntuación media es 4,16 sobre 5. Con entrega puntual es 4,29; con retraso, 2,27. Los pedidos tardíos son el 6,7 % de los valorados, pero generan alrededor de un tercio de las malas valoraciones.
- Los clientes cuya primera entrega llegó tarde vuelven algo menos en los 6 meses siguientes: 1,66 % frente a 2,15 % (IC 95 % de la diferencia: 0,05 a 0,92 puntos; p = 0,048). La evidencia es débil, y ni siquiera la buena experiencia retiene: entre los clientes satisfechos (4–5 estrellas), el 97,8 % no vuelve.

**Envío**

- El envío cobrado al cliente suma 2,24 mill. BRL, el 16,6 % de las ventas. No es el coste logístico de Olist, que el dataset no incluye.
- Pesa más con la distancia: del 11,8 % de las ventas (menos de 100 km) al 22,8 % (más de 2.000 km).
- También pesa más en productos pequeños: un 20,2 % en los de menos de 500 g.

## 5. Clientes

Olist casi no retiene clientes: solo el 2,17 % compra en dos o más días distintos, y a 12 meses vuelve en torno al 3,4 % de cada cohorte. El valor de un cliente lo decide su primera compra.

**Recompra**

- 92.096 de los 94.983 clientes (96,96 %) hicieron un solo pedido. Además, 836 segundos pedidos llegan en la primera hora: son compras divididas, no recompra. Por eso el KPI cuenta días distintos de compra.
- A 12 meses vuelve entre el 2,72 % y el 3,78 % de las cohortes de enero a agosto de 2017. Un año después, más del 96 % no ha vuelto.
- Quien vuelve lo hace pronto: la mediana hasta la segunda compra es de 75 días, y el 54,7 % vuelve en los primeros 90.
- Las cohortes desde octubre de 2017 retienen peor a 6 meses (1,7 % a 2,0 %) que las de mayo a septiembre (2,4 % a 2,7 %). La del Black Friday es la mayor (7.188 clientes), pero a 9 meses solo vuelve el 2,18 %, frente al 3,29 % de septiembre.

**Valor del cliente (CLV a 12 meses, en ingresos)**

- Un cliente vale 143,52 BRL en sus primeros 12 meses (mediana 89,18). De eso, 138,75 son la primera compra y solo 4,77 llegan después: el 96,7 % del valor está en la primera compra.
- La categoría de entrada marca la diferencia. Un cliente captado con `watches_gifts` vale 264,75 BRL; uno captado con `telephony`, 61,00 (4,3 veces menos). La diferencia viene del importe de la primera compra, no de la recompra.
- La recompra sí varía algo por categoría. A 6 meses, `bed_bath_table` (2,95 %) retiene por encima de la media (2,11 %) y `cool_stuff` (1,15 %) por debajo; ambas diferencias están contrastadas al 99,9 %.

**Segmentos**

| Segmento | Clientes | % clientes | % ingreso |
|---|---:|---:|---:|
| 1 Fieles activos | 1.079 | 1,1 % | 2,2 % |
| 2 Fieles inactivos | 985 | 1,0 % | 2,0 % |
| **3 Nuevos alto valor** | 4.062 | 4,3 % | **10,7 %** |
| 4 Nuevos | 13.258 | 14,0 % | 6,9 % |
| **5 Enfriándose alto valor** | 4.747 | 5,0 % | **12,8 %** |
| 6 Enfriándose | 14.427 | 15,2 % | 7,7 % |
| **7 Inactivos alto valor** | 13.651 | 14,4 % | **35,5 %** |
| 8 Inactivos | 42.774 | 45,0 % | 22,2 % |

- **«Inactivos alto valor» es el mayor bolsillo de ingreso** (13.651 clientes, 35,5 %), pero son clientes que compraron una vez, caro, hace más de 180 días. Como casi nadie repite, «inactivo» es el estado normal de un cliente, no una fuga: reactivarlos es una apuesta incierta.
- **La oportunidad más clara son los segmentos 3 y 5** (8.809 clientes, 23,5 % del ingreso). Siguen dentro de la ventana de 90 días en la que ocurren la mayoría de las recompras.
- **Los fieles no son los que más gastan.** Los 2.064 clientes que repiten gastan unos 272 BRL de media en total, menos que los 351–363 BRL de un cliente de una sola compra y valor alto.

Los umbrales de los segmentos son supuestos: recencia de 90 y 180 días, y «valor alto» desde 155 BRL de gasto (el 25 % superior). Fecha de referencia: 2018-09-04.

## 6. Recomendaciones

Las tres primeras acciones son las prioritarias: cubren la captación, la ventana de recompra y la principal causa de malas valoraciones. Ninguna se puede valorar en beneficio, porque el dataset no tiene costes: cada una debe probarse antes de escalarla.

| # | Acción | Por qué (dato) | KPI de seguimiento | Cómo validarla |
|---|---|---|---|---|
| 1 | Programa de segunda compra para los clientes recientes de valor alto (segmentos 3 y 5), con contacto entre los días 30 y 90 | 8.809 clientes y 23,5 % del ingreso; el 54,7 % de las recompras ocurre en los primeros 90 días | Recompra a 90 días de los segmentos 3 y 5 | Test A/B con un grupo de control sin campaña |
| 2 | Orientar la captación hacia categorías con primera compra de más valor (`watches_gifts`, `office_furniture`, `auto`) y usar `bed_bath_table` como puerta de fidelización | El 96,7 % del CLV está en la primera compra; `watches_gifts` vale 264,75 BRL frente a 143,52 de media; `bed_bath_table` retiene un 2,95 % frente a 2,11 % | CLV a 12 meses de los nuevos clientes, por categoría de entrada | Necesita el coste de captación por categoría, que el dataset no tiene |
| 3 | Calibrar el plazo prometido y reforzar el transporte antes de los picos de demanda (Black Friday) | Con 6,4 días de margen, el 19,0 % llegó tarde; el 87 % del tiempo extra está en el transporte; con retraso, el 62,4 % de las valoraciones son malas | % de entregas tardías por mes y margen entre plazo prometido y entrega real | Comparar el próximo pico con noviembre 2017, vigilando la conversión al alargar plazos |
| 4 | Plan logístico específico para Río de Janeiro | 12,1 % de entregas tardías, alrededor del 23 % de todos los retrasos, y crecimiento por debajo de la media (+103,7 % frente a +138 %) | % de entregas tardías y cuota de ingreso de Río | Seguimiento mensual frente a SP y MG |
| 5 | Captar vendedores fuera de São Paulo | Los vendedores de SP generan el 64,4 % del ingreso; el envío pasa del 11,8 % de las ventas (menos de 100 km) al 22,8 % (más de 2.000 km) | % del ingreso de vendedores fuera de SP; envío sobre ventas por distancia | Piloto en un estado con mucha demanda y poca oferta local |
| 6 | Revisar el envío de productos baratos y ligeros (envío combinado o umbral de envío gratis) | En productos de menos de 500 g, el envío es el 20,2 % de las ventas, y son el 39,8 % de los items | Envío sobre ventas en productos ligeros; ticket medio | Test de umbral de envío gratis en una categoría |

**Lo que no se recomienda:** campañas masivas de reactivación. El segmento 8 (45,0 % de los clientes) gasta 70 BRL de media, y los «Inactivos alto valor» compraron hace más de 180 días. Con ellos, como mucho, una prueba pequeña antes de invertir.

## 7. Limitaciones y próximos pasos

La principal limitación es que el análisis mide ingresos, no beneficio. El dataset no incluye el coste de los productos, los gastos generales ni la inversión en marketing.

**Limitaciones**

- **Sin costes.** No se puede calcular margen ni rentabilidad. El envío es lo cobrado al cliente, no el coste logístico de Olist.
- **Periodo corto.** El dataset termina en agosto de 2018. Eso infravalora la recompra de los clientes recientes, deja el CLV a 12 meses solo para las cohortes de enero a agosto de 2017 y excluye el Black Friday de 2018.
- **Sin transportista.** No se puede atribuir el retraso a un transportista ni separar trayecto, almacén y última milla.
- **Umbrales elegidos por nosotros.** Los segmentos (90 y 180 días, valor alto desde 155 BRL) y la definición de «tarde» son supuestos. Con otros umbrales, los porcentajes de cada segmento cambiarían.
- **Asociaciones, no causas.** La relación entre retraso y valoración, o entre retraso y crecimiento de Río, no demuestra causalidad.
- **Datos pendientes.** 249 pedidos (0,25 %) cuyo importe de productos no cuadra con el pago siguen sin explicar. Los porcentajes de estados pequeños son poco fiables.

**Próximos pasos**

1. Añadir un supuesto de margen por categoría (en Excel, editable) para estimar la rentabilidad y priorizar las recomendaciones 2 y 6.
2. Investigar el pico de retrasos de febrero–marzo de 2018 con datos del transportista, si Olist los facilita.
3. Diseñar el test A/B de la recomendación 1: tamaño de muestra, grupo de control y duración.
4. Investigar los 249 pedidos cuyo importe no cuadra con los pagos.
