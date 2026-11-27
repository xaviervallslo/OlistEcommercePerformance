# Fase 5 · Análisis avanzado de clientes en Python

**Proyecto:** E-commerce Business Performance & Profitability (dataset Olist)  
**Código:** `notebooks/03_analisis_clientes.py` (una celda por bloque, también como notebook `03_analisis_clientes.ipynb`)  
**Fuente de datos:** la vista `dbo.vw_items_validos` de SQL Server. Las reglas de negocio no se recalculan en Python.  
**Moneda:** reales brasileños. **Todo es valor en ingresos, no beneficio**: el dataset no incluye márgenes ni costes de captación.

> Convención: **dato** (sale directamente del análisis), **cálculo** (cifra derivada) y **supuesto** o **hipótesis** (no demostrado por el dataset).

---

## 1. Datos de partida y validación

Una fila por pedido de un cliente real (`customer_unique_id`), con fecha e importe.

| Control | Python | SQL (Fase 4) |
|---|---:|---:|
| Pedidos válidos | 98.199 | 98.199 |
| Clientes únicos | 94.983 | 94.983 |
| Ingreso comercial | 13.494.400,74 | 13.494.400,74 |

Última fecha de un pedido válido: 2018-09-03. **Fecha de referencia** para la recencia (supuesto): 2018-09-04.

## 2. RFM: segmentación de clientes

### Distribución de las tres medidas (dato)

| | Recencia (días) | Gasto total por cliente |
|---|---:|---:|
| Media | 243,3 | 142,07 |
| Mediana | 224 | 89,89 |
| Percentil 25 / 75 | 119 / 352 | 47,90 / 155,00 |
| Percentil 90 | 472 | 281,59 |
| Percentil 99 | — | 1.004,99 |
| Máximo | 729 | 13.440,00 |

- El gasto es muy asimétrico (media muy por encima de la mediana), por eso se usan medianas y percentiles además de medias.
- **Frecuencia:** 92.096 clientes con un pedido y 2.887 con dos o más; por días distintos de compra, 92.919 con un solo día y **2.064 con dos o más**. Con el 97,8 % en un único nivel, **no se pueden usar quintiles**: los segmentos se definen con reglas de negocio.
- Como casi todos compraron una sola vez, la recencia equivale a «cuánto hace que llegó el cliente».

### Tasa de recompra (KPI principal)

**Clientes con compras en dos o más días distintos: 2.064 de 94.983 = 2,17 %.** Los pedidos del mismo día cuentan como una sola compra, porque 836 de los segundos pedidos llegan en la primera hora de la primera compra (probables compras divididas). Una versión anterior daba 2,12 %: solo contaba a quien hacía su *segundo pedido* en un día posterior, por construcción un mínimo (la diferencia son 46 clientes, cálculo).

### Segmentos (supuestos de umbral: recencia 90 y 180 días; valor alto = gasto total desde 155,00, el 25 % superior)

| Segmento | Clientes | % clientes | Ingreso | % ingreso | Gasto medio | Acción sugerida |
|---|---:|---:|---:|---:|---:|---|
| 1 Fieles activos | 1.079 | 1,1 % | 296.776 | 2,2 % | 275,0 | Fidelizar |
| 2 Fieles inactivos | 985 | 1,0 % | 264.354 | 2,0 % | 268,4 | Reactivar |
| 3 Nuevos alto valor | 4.062 | 4,3 % | 1.446.615 | 10,7 % | 356,1 | Empujar 2.ª compra |
| 4 Nuevos | 13.258 | 14,0 % | 937.545 | 6,9 % | 70,7 | Empujar 2.ª compra |
| 5 Enfriándose alto valor | 4.747 | 5,0 % | 1.721.615 | 12,8 % | 362,7 | Actuar ya |
| 6 Enfriándose | 14.427 | 15,2 % | 1.038.620 | 7,7 % | 72,0 | Campaña de bajo coste |
| 7 Inactivos alto valor | 13.651 | 14,4 % | 4.791.831 | 35,5 % | 351,0 | Reactivación selectiva |
| 8 Inactivos | 42.774 | 45,0 % | 2.997.045 | 22,2 % | 70,1 | No invertir |

Control: 94.983 clientes y 13.494.400,74 de ingreso.

- **Los clientes de una sola compra y valor alto** (segmentos 3, 5 y 7) son el 23,7 % de los clientes y generan el **59,0 %** del ingreso (cálculo).
- **El segmento 7** es el mayor bolsillo de ingreso: 14,4 % de los clientes y 35,5 % del ingreso, con clientes que compraron una vez con importe alto y no regresaron. *Hipótesis:* artículos duraderos.
- **Los fieles no son los que más gastan:** unos 272 de media en total (cálculo), por debajo de los 351 a 363 de un cliente de una sola compra y valor alto. El valor alto viene de **una compra grande**, no de comprar muchas veces.
- **Margen de actuación inmediato:** los segmentos 3 y 5 suman 8.809 clientes y el 23,5 % del ingreso, y siguen dentro de la ventana en la que ocurre la mayor parte de las recompras. Los datos no miden cuánto lograría una campaña.

## 3. Cohortes (mes de la primera compra)

**Vuelve** = pedido en un día posterior al de la primera compra. Se analizan las cohortes de enero de 2017 a agosto de 2018 (94.693 clientes; los 290 restantes son de 2016 y de septiembre de 2018). Un hueco significa que ese plazo aún no es observable.

| Cohorte | Clientes | 1 mes | 2 meses | 3 meses | 6 meses | 9 meses | 12 meses |
|---|---:|---:|---:|---:|---:|---:|---:|
| 2017-01 | 752 | 0,66 % | 0,93 % | 1,06 % | 1,99 % | 2,13 % | 3,06 % |
| 2017-02 | 1.690 | 0,65 % | 0,95 % | 1,07 % | 1,83 % | 2,25 % | 2,72 % |
| 2017-03 | 2.571 | 0,70 % | 1,05 % | 1,40 % | 1,98 % | 2,68 % | 3,19 % |
| 2017-04 | 2.325 | 0,95 % | 1,16 % | 1,33 % | 2,19 % | 2,97 % | 3,40 % |
| 2017-05 | 3.541 | 1,04 % | 1,47 % | 1,78 % | 2,60 % | 3,11 % | 3,78 % |
| 2017-06 | 3.102 | 0,84 % | 1,19 % | 1,55 % | 2,42 % | 2,97 % | 3,68 % |
| 2017-07 | 3.822 | 0,94 % | 1,23 % | 1,44 % | 2,22 % | 2,67 % | 3,22 % |
| 2017-08 | 4.130 | 1,02 % | 1,33 % | 1,55 % | 2,62 % | 3,00 % | 3,49 % |
| 2017-09 | 4.075 | 1,23 % | 1,72 % | 1,99 % | 2,70 % | 3,29 % | — |
| 2017-10 | 4.392 | 1,00 % | 1,23 % | 1,32 % | 1,87 % | 2,60 % | — |
| 2017-11 | 7.188 | 0,86 % | 1,22 % | 1,38 % | 1,86 % | 2,18 % | — |
| 2017-12 | 5.437 | 0,51 % | 0,79 % | 1,12 % | 1,73 % | — | — |
| 2018-01 | 6.951 | 0,70 % | 1,06 % | 1,32 % | 1,87 % | — | — |
| 2018-02 | 6.356 | 0,74 % | 1,09 % | 1,37 % | 2,03 % | — | — |
| 2018-03 | 6.931 | 0,74 % | 1,01 % | 1,27 % | — | — | — |
| 2018-04 | 6.698 | 0,99 % | 1,30 % | 1,52 % | — | — | — |
| 2018-05 | 6.586 | 0,99 % | 1,23 % | 1,41 % | — | — | — |
| 2018-06 | 5.920 | 0,73 % | 0,95 % | — | — | — | — |
| 2018-07 | 6.017 | 0,86 % | — | — | — | — | — |
| 2018-08 | 6.209 | — | — | — | — | — | — |

- **A 12 meses vuelve entre el 2,7 % y el 3,8 %** de cada cohorte con ese plazo observable, con una media ponderada de **en torno al 3,4 %** (cohortes ene-ago 2017, cálculo). El 2,17 % global es más bajo porque incluye cohortes recientes que no han tenido tiempo de volver. Aun a 12 meses, **más del 96 % no ha vuelto**.
- La retención se acumula despacio y de forma regular; no hay un momento claro en el que el cliente «se enganche».
- Las cohortes de **mayo a septiembre de 2017** retienen mejor a 6 meses (2,4 % a 2,7 %) que las de **octubre de 2017 en adelante** (1,7 % a 2,0 %).
- La cohorte de **noviembre de 2017 (Black Friday)** es la mayor (7.188 clientes, el 7,6 % de la base, cálculo) y a 9 meses vuelve el 2,18 %, frente al 3,29 % de septiembre. La de diciembre es la más baja a 1 mes (0,51 %).
- *Hipótesis* sobre esa caída: coincidencia temporal con los meses de más retrasos. La sección 4 la contrasta.

## 4. Primera experiencia y recompra a 6 meses

Clientes con primera compra entre enero de 2017 y febrero de 2018 y primera entrega realizada (55.226), todos con 6 meses observables.

| Primera entrega | Clientes | Vuelve en 6 meses |
|---|---:|---:|
| A tiempo | 51.557 | 2,15 % |
| Tarde | 3.669 | 1,66 % |

| Valoración de la primera compra | Clientes | Vuelve en 6 meses |
|---|---:|---:|
| 1-2 | 7.199 | 1,79 % |
| 3 | 4.783 | 2,07 % |
| 4-5 | 42.833 | 2,18 % |
| Sin valoración | 411 | 1,46 % |

- **Incluso entre los clientes satisfechos (4-5), el 97,8 % no vuelve.** La mala experiencia no es la causa principal de la baja recompra.
- Si los 3.669 clientes con entrega tardía hubieran vuelto como los puntuales, habría unos **18 clientes más** (cálculo).
- Los subgrupos de la tabla cruzada de retraso y valoración son muy pequeños (por ejemplo, retraso y valoración 3: 365 clientes, unos 11 que vuelven) y **no deben interpretarse**.
- Son asociaciones, no causalidad: no se controla por estado, producto ni cohorte.

## 5. Recompra según la categoría de la primera compra

Categoría principal = la que más importe aporta en el primer pedido. 56.332 clientes (cohortes ene-2017 a feb-2018), media de recompra a 6 meses del **2,11 %**, 22 categorías con al menos 500 clientes.

| | Categoría | Clientes | Vuelven | % |
|---|---|---:|---:|---:|
| Más alta | fashion_bags_accessories | 1.156 | 40 | 3,46 % |
| | pet_shop | 823 | 26 | 3,16 % |
| | bed_bath_table | 5.449 | 161 | 2,95 % |
| | sports_leisure | 4.568 | 126 | 2,76 % |
| Más baja | computers_accessories | 3.837 | 62 | 1,62 % |
| | office_furniture | 780 | 11 | 1,41 % |
| | consoles_games | 748 | 10 | 1,34 % |
| | cool_stuff | 2.612 | 30 | 1,15 % |

Ninguna categoría supera el 3,5 %. La hipótesis de que el tipo de producto (duradero o consumible) explique la recompra queda **solo parcialmente apoyada**: `pet_shop` es alta y `office_furniture` y `consoles_games` bajas, pero `health_beauty` (2,21 %) y `perfumery` (2,26 %) quedan en la media.

## 6. Pruebas estadísticas

| Contraste | Resultado | Fiabilidad |
|---|---|---|
| Entrega tardía frente a puntual en la recompra a 6 meses | Diferencia de 0,49 puntos; IC 95 % de 0,05 a 0,92; p = 0,048 | **Débil**: significativa por muy poco; el efecto real podría ser casi nulo |
| ¿Todas las categorías recompran igual? | p global = 1,7 × 10⁻⁸ | **Sólida**: hay diferencias reales entre categorías |
| `bed_bath_table` frente a la media (2,11 %) | 2,95 %; IC 99,9 % de 2,29 % a 3,81 % | **Sólida**: por encima |
| `cool_stuff` frente a la media | 1,15 %; IC 99,9 % de 0,64 % a 2,06 % | **Sólida**: por debajo |
| `fashion_bags_accessories` y `pet_shop` por encima de la media | No se confirman con el criterio exigente | Indicio, no confirmado |

Con unas 22 comparaciones a la vez, algunas parecerían distintas solo por azar; por eso las categorías se contrastan con un intervalo del 99,9 %.

## 7. Valor del cliente a 12 meses (CLV, en ingresos)

Cohortes de enero a agosto de 2017 (21.933 clientes), las únicas con 12 meses completos. «Primera compra» incluye los pedidos del mismo día; lo posterior cuenta como recompra.

| Cohorte | Clientes | 1.ª compra (media) | Después (media) | CLV 12 meses | % por recompra |
|---|---:|---:|---:|---:|---:|
| 2017-01 | 752 | 159,56 | 2,66 | 162,22 | 1,64 % |
| 2017-02 | 1.690 | 144,53 | 2,98 | 147,51 | 2,02 % |
| 2017-03 | 2.571 | 142,78 | 4,71 | 147,50 | 3,19 % |
| 2017-04 | 2.325 | 150,90 | 5,42 | 156,32 | 3,47 % |
| 2017-05 | 3.541 | 140,05 | 5,49 | 145,54 | 3,77 % |
| 2017-06 | 3.102 | 136,67 | 4,75 | 141,42 | 3,36 % |
| 2017-07 | 3.822 | 126,56 | 4,33 | 130,90 | 3,31 % |
| 2017-08 | 4.130 | 134,97 | 5,34 | 140,31 | 3,80 % |
| **Total** | **21.933** | **138,75** | **4,77** | **143,52** | **3,32 %** |

Mediana del CLV a 12 meses: **89,18** (la media está empujada por unos pocos clientes de gasto alto).

**El 96,7 % del valor a 12 meses viene de la primera compra:** la recompra añade de media 4,77 por cliente. El valor de un cliente se decide sobre todo **en el momento de captarlo**.

### CLV a 12 meses según la categoría de la primera compra (categorías con al menos 300 clientes)

| Mayor CLV | Clientes | CLV 12 m | | Menor CLV | Clientes | CLV 12 m |
|---|---:|---:|---|---|---:|---:|
| watches_gifts | 784 | 264,75 | | telephony | 1.020 | 61,00 |
| office_furniture | 390 | 197,50 | | fashion_bags_accessories | 483 | 81,54 |
| auto | 686 | 189,03 | | electronics | 334 | 90,51 |
| cool_stuff | 1.214 | 176,71 | | housewares | 1.376 | 98,07 |
| garden_tools | 883 | 166,08 | | stationery | 355 | 111,01 |
| perfumery | 775 | 162,25 | | furniture_decor | 1.677 | 112,21 |
| computers_accessories | 1.405 | 160,92 | | sin_categoria | 420 | 120,05 |
| health_beauty | 1.668 | 150,95 | | toys | 1.004 | 120,86 |

- Un cliente captado con `watches_gifts` vale unas **4,3 veces** lo que uno captado con `telephony` (cálculo), y casi el doble de la media.
- El ranking lo marca el **importe de la primera compra**: lo que se añade después va de 1,75 a 6,42 por cliente en todas las categorías. `cool_stuff` es la categoría con menor recompra y, sin embargo, tiene el cuarto CLV más alto.
- Las medias por categoría son sensibles a pocos pedidos muy grandes (la mediana global es 89,18 frente a una media de 143,52).

## 8. Síntesis de la fase

| Pregunta | Respuesta con datos |
|---|---|
| ¿Qué segmentos generan más facturación? | Clientes de una sola compra y valor alto: 23,7 % de los clientes y 59,0 % del ingreso; el segmento «Inactivos alto valor» solo, 35,5 % |
| ¿Qué clientes vuelven? | 2,17 % observado; en torno al 3,4 % a 12 meses |
| ¿Es un problema de experiencia? | Solo en parte: incluso entre satisfechos el 97,8 % no vuelve; la entrega tardía se asocia a una caída pequeña y de evidencia débil |
| ¿Importa el tipo de producto? | Sí, parcialmente: `bed_bath_table` retiene por encima de la media y `cool_stuff` por debajo (ambos contrastados) |
| ¿Cuánto vale un cliente? | 143,52 a 12 meses (mediana 89,18), el 96,7 % de la primera compra |

**Líneas de trabajo que sugieren los datos** (a validar; no son resultados demostrados):

1. La palanca principal de valor es **qué cliente se capta** (importe de la primera compra), no tanto la recompra.
2. `bed_bath_table` combina alta demanda, recompra por encima de la media y volumen suficiente: buen punto de entrada para fidelizar.
3. Los segmentos 3 y 5 (8.809 clientes, 23,5 % del ingreso, aún dentro de la ventana de recompra) son el objetivo natural de una acción de retención.
4. Mejorar la logística sigue valiendo por la satisfacción, pero **por sí sola no resolvería la retención**.

## 9. Limitaciones

- Valor en **ingresos**, no en beneficio: no hay márgenes ni costes de captación, así que no se puede decir si captar en una categoría es rentable.
- Los umbrales de los segmentos (90 y 180 días, valor alto desde 155,00) son supuestos.
- El dataset **termina en septiembre de 2018**: limita el tiempo observable para volver y sesga la recencia.
- Los porcentajes por categoría o subgrupo con pocos clientes son poco fiables; solo se interpretan los contrastados.
- Las asociaciones (entrega tardía y recompra, Black Friday y retención) **no demuestran causalidad**: no se controla por estado, producto ni cohorte.
- El CLV a 12 meses solo existe para las cohortes de enero a agosto de 2017 y no incluye el Black Friday de 2017.

## 10. Cómo reproducir

1. Haber ejecutado los scripts de `sql/` hasta `04_vistas_analiticas.sql`.
2. Instalar: `pip install pandas numpy matplotlib seaborn sqlalchemy pyodbc scipy statsmodels`.
3. Ejecutar `notebooks/03_analisis_clientes.py` por celdas (VS Code o Jupyter). Los resultados esperados están anotados en los comentarios.
