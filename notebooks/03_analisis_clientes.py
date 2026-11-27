"""
Proyecto : E-commerce Business Performance & Profitability (dataset Olist)
Fase 5   : Analisis avanzado de clientes en Python
           RFM, cohortes, primera experiencia, categorias, pruebas estadisticas y CLV

Requisitos : pip install pandas numpy matplotlib seaborn sqlalchemy pyodbc scipy statsmodels
             ODBC Driver 18 for SQL Server
Antes      : tener cargadas las vistas de sql/04_vistas_analiticas.sql
Uso        : pensado para ejecutarse por celdas (VS Code / Jupyter). Cada bloque
             "# %%" es una celda del notebook 03_analisis_clientes.ipynb.

Importes en reales brasileños. Todo es VALOR EN INGRESOS, no beneficio: el dataset
no incluye costes de adquisicion, margenes ni costes de captacion.
"""

# %% 1) Conexion y datos de partida -------------------------------------------------
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import seaborn as sns
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL

url = URL.create(
    "mssql+pyodbc",
    host=r"localhost\SQLEXPRESS",
    database="OlistEcommerce",
    query={
        "driver": "ODBC Driver 18 for SQL Server",
        "trusted_connection": "yes",
        "TrustServerCertificate": "yes",
    },
)
engine = create_engine(url)

# Se lee de la vista vw_items_validos: las reglas de negocio (ingreso sin envio,
# sin cancelados ni no disponibles) NO se recalculan en Python.
consulta = """
SELECT customer_unique_id,
       order_id,
       MIN(order_purchase_timestamp) AS fecha,
       SUM(price)                    AS importe,
       SUM(freight_value)            AS envio
FROM dbo.vw_items_validos
GROUP BY customer_unique_id, order_id
"""
with engine.connect() as con:
    pedidos = pd.read_sql(text(consulta), con)

pedidos["importe"] = pedidos["importe"].astype(float)
pedidos["envio"] = pedidos["envio"].astype(float)
pedidos["fecha"] = pd.to_datetime(pedidos["fecha"])

# Validacion contra SQL: 98.199 pedidos, 94.983 clientes, 13.494.400,74
print("Filas (pedidos):", len(pedidos))
print("Clientes unicos:", pedidos["customer_unique_id"].nunique())
print("Ingreso comercial:", round(pedidos["importe"].sum(), 2))
print("Primera fecha:", pedidos["fecha"].min())
print("Ultima fecha:", pedidos["fecha"].max())

# %% 2) RFM: recencia, frecuencia y valor monetario ---------------------------------
# Fecha de referencia (supuesto): dia siguiente al ultimo pedido valido (2018-09-04)
fecha_ref = pedidos["fecha"].max().normalize() + pd.Timedelta(days=1)
print("Fecha de referencia:", fecha_ref.date())

rfm = (pedidos
       .assign(dia=pedidos["fecha"].dt.normalize())
       .groupby("customer_unique_id")
       .agg(ultima_compra=("fecha", "max"),
            frecuencia_pedidos=("order_id", "nunique"),
            frecuencia_dias=("dia", "nunique"),       # los pedidos del mismo dia cuentan una vez
            monetario=("importe", "sum"))
       .reset_index())
rfm["recencia"] = (fecha_ref - rfm["ultima_compra"]).dt.days

print("Clientes:", len(rfm))
print(rfm["recencia"].describe(percentiles=[.1, .25, .5, .75, .9]).round(1))
print(rfm["monetario"].describe(percentiles=[.1, .25, .5, .75, .9, .99]).round(2))
print(rfm["frecuencia_pedidos"].value_counts().sort_index())
print(rfm["frecuencia_dias"].value_counts().sort_index())

# Tasa de recompra (KPI principal): clientes con compras en 2 o mas dias distintos
print("Tasa de recompra (%):", round(100 * (rfm["frecuencia_dias"] >= 2).mean(), 2))   # 2,17

# %% 3) Segmentos con reglas de negocio (la frecuencia solo tiene 2 niveles utiles) --
# Umbrales (supuestos): recencia 90 y 180 dias; valor alto = 25 % superior del gasto total
rfm["valor_alto"] = rfm["monetario"] >= rfm["monetario"].quantile(0.75)   # 155,00
f1 = rfm["frecuencia_dias"] == 1
f2 = rfm["frecuencia_dias"] >= 2
condiciones = [
    f2 & (rfm["recencia"] <= 180),
    f2 & (rfm["recencia"] > 180),
    f1 & (rfm["recencia"] <= 90) & rfm["valor_alto"],
    f1 & (rfm["recencia"] <= 90),
    f1 & (rfm["recencia"] <= 180) & rfm["valor_alto"],
    f1 & (rfm["recencia"] <= 180),
    f1 & rfm["valor_alto"],
]
nombres = ["1 Fieles activos", "2 Fieles inactivos",
           "3 Nuevos alto valor", "4 Nuevos",
           "5 Enfriandose alto valor", "6 Enfriandose",
           "7 Inactivos alto valor"]
rfm["segmento"] = np.select(condiciones, nombres, default="8 Inactivos")

resumen_seg = (rfm.groupby("segmento")
                  .agg(clientes=("customer_unique_id", "count"),
                       ingreso=("monetario", "sum"),
                       gasto_medio=("monetario", "mean"),
                       recencia_media=("recencia", "mean")))
resumen_seg["pct_clientes"] = 100 * resumen_seg["clientes"] / resumen_seg["clientes"].sum()
resumen_seg["pct_ingreso"] = 100 * resumen_seg["ingreso"] / resumen_seg["ingreso"].sum()
print(resumen_seg.round(1))
print("Control -> clientes:", resumen_seg["clientes"].sum(),
      "| ingreso:", round(resumen_seg["ingreso"].sum(), 2))     # 94.983 y 13.494.400,74

ax = resumen_seg[["pct_clientes", "pct_ingreso"]].plot(kind="bar", figsize=(10, 4))
ax.set_title("Peso de cada segmento: % de clientes frente a % del ingreso")
ax.set_ylabel("%")
plt.xticks(rotation=45, ha="right")
plt.tight_layout()
plt.show()

# %% 4) Cohortes: mes de la primera compra --------------------------------------------
pedidos["dia"] = pedidos["fecha"].dt.normalize()
primera = pedidos.groupby("customer_unique_id")["fecha"].min().rename("primera_fecha")
pedidos = pedidos.drop(columns=["primera_fecha"], errors="ignore").merge(primera, on="customer_unique_id")
pedidos["dia_primera"] = pedidos["primera_fecha"].dt.normalize()
pedidos["cohorte"] = pedidos["primera_fecha"].dt.to_period("M")
pedidos["meses_desde_primera"] = ((pedidos["fecha"].dt.year - pedidos["primera_fecha"].dt.year) * 12
                                  + (pedidos["fecha"].dt.month - pedidos["primera_fecha"].dt.month))

# Periodo de analisis temporal acordado: ene-2017 a ago-2018
inicio, fin = pd.Period("2017-01", "M"), pd.Period("2018-08", "M")

clientes = pedidos.drop_duplicates("customer_unique_id")[["customer_unique_id", "cohorte"]]
clientes = clientes[(clientes["cohorte"] >= inicio) & (clientes["cohorte"] <= fin)]

# "Vuelve" = pedido en un DIA posterior al de la primera compra
vuelta = pedidos[pedidos["dia"] > pedidos["dia_primera"]]
primer_retorno = (vuelta.groupby("customer_unique_id")["meses_desde_primera"]
                  .min().rename("meses_a_volver"))
clientes = clientes.merge(primer_retorno, on="customer_unique_id", how="left")

tam = clientes.groupby("cohorte").size()
resultado = pd.DataFrame({"clientes": tam})
for k in [1, 2, 3, 6, 9, 12]:
    vol = (clientes[clientes["meses_a_volver"] <= k]
           .groupby("cohorte").size().reindex(tam.index, fill_value=0))
    observable = np.array([(c + k) <= fin for c in tam.index])      # solo plazos ya observables
    resultado[f"vuelve_en_{k}m_pct"] = np.where(observable, (100 * vol / tam).round(2), np.nan)
print(resultado)

act = (vuelta[vuelta["customer_unique_id"].isin(clientes["customer_unique_id"])]
       .groupby(["cohorte", "meses_desde_primera"])["customer_unique_id"].nunique()
       .unstack(fill_value=0).reindex(tam.index, fill_value=0))
ret = act.div(tam, axis=0) * 100
ret = ret.loc[:, [c for c in ret.columns if 0 <= c <= 12]]
for k in ret.columns:
    ret.loc[[(c + k) > fin for c in ret.index], k] = np.nan

plt.figure(figsize=(11, 6))
sns.heatmap(ret, cmap="Blues", annot=True, fmt=".1f", cbar_kws={"label": "% de la cohorte que vuelve"})
plt.title("Clientes que vuelven, por cohorte y meses desde su primera compra")
plt.xlabel("Meses desde la primera compra")
plt.ylabel("Cohorte (mes de primera compra)")
plt.tight_layout()
plt.show()

# %% 5) Primera experiencia (entrega tardia y valoracion) y recompra a 6 meses ---------
exp_sql = """
SELECT e.order_id, e.tarde, r.review_score
FROM dbo.vw_entregas e
LEFT JOIN dbo.vw_review_pedido r ON r.order_id = e.order_id
"""
with engine.connect() as con:
    exp = pd.read_sql(text(exp_sql), con)

primer_pedido = (pedidos.sort_values("fecha")
                 .drop_duplicates("customer_unique_id")[["customer_unique_id", "order_id"]])

# Cohortes ene-2017 a feb-2018: todas con 6 meses observables
base = (clientes.merge(primer_pedido, on="customer_unique_id")
                .merge(exp, on="order_id", how="inner"))
base = base[base["cohorte"] <= pd.Period("2018-02", "M")].copy()
base["vuelve_6m"] = (base["meses_a_volver"] <= 6)               # sin retorno = False
base["valoracion"] = pd.cut(base["review_score"], bins=[0, 2, 3, 5], labels=["1-2", "3", "4-5"])

print("Clientes analizados:", len(base))                         # 55.226
print(base.groupby("tarde")["vuelve_6m"]
          .agg(clientes="size", pct_vuelve=lambda s: round(100 * s.mean(), 2)))
print(base.groupby("valoracion", dropna=False, observed=False)["vuelve_6m"]
          .agg(clientes="size", pct_vuelve=lambda s: round(100 * s.mean(), 2)))
print(base.groupby(["tarde", "valoracion"], observed=True)["vuelve_6m"]
          .agg(clientes="size", pct_vuelve=lambda s: round(100 * s.mean(), 2)))

# %% 6) Recompra segun la categoria principal de la primera compra ----------------------
items_sql = """
SELECT order_id, categoria, SUM(price) AS importe
FROM dbo.vw_items_validos
GROUP BY order_id, categoria
"""
with engine.connect() as con:
    items = pd.read_sql(text(items_sql), con)
items["importe"] = items["importe"].astype(float)

# categoria principal = la que mas importe aporta en el pedido
principal = items.loc[items.groupby("order_id")["importe"].idxmax(), ["order_id", "categoria"]]

base2 = (clientes.merge(primer_pedido, on="customer_unique_id")
                 .merge(principal, on="order_id", how="inner"))
base2 = base2[base2["cohorte"] <= pd.Period("2018-02", "M")].copy()
base2["vuelve_6m"] = (base2["meses_a_volver"] <= 6)

print("Clientes analizados:", len(base2),                         # 56.332
      "| porcentaje medio que vuelve:", round(100 * base2["vuelve_6m"].mean(), 2))   # 2,11

cat = (base2.groupby("categoria")["vuelve_6m"]
            .agg(clientes="size", vuelven="sum",
                 pct_vuelve=lambda s: round(100 * s.mean(), 2)))
cat = cat[cat["clientes"] >= 500].sort_values("pct_vuelve", ascending=False)   # 22 categorias
print(cat.head(10))
print(cat.tail(10))

# %% 7) Pruebas estadisticas ----------------------------------------------------------------
from scipy.stats import chi2_contingency
from statsmodels.stats.proportion import proportion_confint

# A) Primera entrega tardia frente a puntual
tab = pd.crosstab(base["tarde"], base["vuelve_6m"])
chi2, p_a, _, _ = chi2_contingency(tab, correction=False)
t = base.loc[base["tarde"] == 1, "vuelve_6m"]
o = base.loc[base["tarde"] == 0, "vuelve_6m"]
dif = o.mean() - t.mean()
ee = np.sqrt(t.mean() * (1 - t.mean()) / len(t) + o.mean() * (1 - o.mean()) / len(o))
print("A) Vuelve si puntual:", round(100 * o.mean(), 2), "% | si tarde:", round(100 * t.mean(), 2), "%")
print("   Diferencia (puntos):", round(100 * dif, 2),
      "| IC 95 %:", round(100 * (dif - 1.96 * ee), 2), "a", round(100 * (dif + 1.96 * ee), 2),
      "| p =", round(p_a, 4))                                      # 0,49 | 0,05 a 0,92 | p = 0,0479

# B) Diferencias entre categorias (IC al 99,9 % para evitar falsos positivos por comparaciones multiples)
c2 = cat.copy()
c2["no_vuelven"] = c2["clientes"] - c2["vuelven"]
chi2, p_b, _, _ = chi2_contingency(c2[["vuelven", "no_vuelven"]])
print("B) Categorias analizadas:", len(c2), "| p global =", p_b)    # 22 | 1,7e-08

lo, hi = proportion_confint(c2["vuelven"], c2["clientes"], alpha=0.001, method="wilson")
c2["ic_inf"], c2["ic_sup"] = (100 * lo).round(2), (100 * hi).round(2)
media = 100 * base2["vuelve_6m"].mean()
c2["frente_a_la_media"] = np.where(c2["ic_inf"] > media, "por encima",
                          np.where(c2["ic_sup"] < media, "por debajo", "sin diferencia clara"))
print(c2[c2["frente_a_la_media"] != "sin diferencia clara"]
        [["clientes", "vuelven", "pct_vuelve", "ic_inf", "ic_sup", "frente_a_la_media"]]
        .sort_values("pct_vuelve", ascending=False))               # bed_bath_table y cool_stuff

# %% 8) CLV a 12 meses (valor en INGRESOS) ----------------------------------------------------
# Cohortes ene-ago 2017: las unicas con 12 meses completos observables
ped = pedidos.copy()
ok = (ped["cohorte"] >= pd.Period("2017-01", "M")) & (ped["cohorte"] <= pd.Period("2017-08", "M"))
p12 = ped[ok & (ped["fecha"] <= ped["primera_fecha"] + pd.Timedelta(days=365))].copy()

p12["importe_primera"] = np.where(p12["dia"] == p12["dia_primera"], p12["importe"], 0.0)
p12["importe_despues"] = np.where(p12["dia"] > p12["dia_primera"], p12["importe"], 0.0)

v = (p12.groupby("customer_unique_id")
        .agg(cohorte=("cohorte", "first"),
             primera=("importe_primera", "sum"),
             despues=("importe_despues", "sum"))
        .reset_index())
v["clv12"] = v["primera"] + v["despues"]

resumen_clv = (v.groupby("cohorte")
                 .agg(clientes=("customer_unique_id", "count"),
                      primera_media=("primera", "mean"),
                      despues_media=("despues", "mean"),
                      clv12_medio=("clv12", "mean")))
resumen_clv["pct_valor_de_recompra"] = 100 * resumen_clv["despues_media"] / resumen_clv["clv12_medio"]

print("Clientes analizados:", len(v))                               # 21.933
print(resumen_clv.round(2))
print("Total -> primera:", round(v["primera"].mean(), 2),
      "| despues:", round(v["despues"].mean(), 2),
      "| CLV 12 meses:", round(v["clv12"].mean(), 2),
      "| mediana:", round(v["clv12"].median(), 2),
      "| % de valor por recompra:", round(100 * v["despues"].sum() / v["clv12"].sum(), 2))

vc = v.merge(primer_pedido, on="customer_unique_id").merge(principal, on="order_id")
porcat = (vc.groupby("categoria")
            .agg(clientes=("customer_unique_id", "count"),
                 primera_media=("primera", "mean"),
                 despues_media=("despues", "mean"),
                 clv12_medio=("clv12", "mean")))
porcat = porcat[porcat["clientes"] >= 300].sort_values("clv12_medio", ascending=False)
print(porcat.head(8).round(2))
print(porcat.tail(8).round(2))

# %% 9) Exportar resultados a SQL Server para Power BI (Fase 6) -----------------------------
# Crea tablas resumen en dbo para el dashboard de clientes. Requiere haber ejecutado
# antes las celdas 3 (rfm), 4 (clientes, vuelta, tam, ret, resultado, fin), 6 (cat) y 8 (v, porcat).
from sqlalchemy.types import VARCHAR

engine_w = create_engine(url, fast_executemany=True)

def guardar(df, nombre, dtype=None):
    df.to_sql(nombre, engine_w, schema="dbo", if_exists="replace",
              index=False, dtype=dtype, chunksize=5000)
    print(f"{nombre}: {len(df):,} filas")

# 1) Segmentos RFM: un registro por cliente (94.983 filas)
rfm_bi = rfm[["customer_unique_id", "recencia", "frecuencia_dias",
              "monetario", "segmento", "valor_alto"]].copy()
rfm_bi["valor_alto"] = rfm_bi["valor_alto"].astype(int)
guardar(rfm_bi, "bi_clientes_rfm", {"customer_unique_id": VARCHAR(32), "segmento": VARCHAR(40)})

# 2) Cohortes: % de cada cohorte que vuelve en cada mes (formato largo, plazos observables; 182 filas)
tam_txt = pd.Series(tam.values, index=tam.index.astype(str))
coh_bi = (ret.reset_index()
             .melt(id_vars="cohorte", var_name="meses_desde_primera", value_name="pct_vuelve")
             .dropna())
coh_bi["cohorte"] = coh_bi["cohorte"].astype(str)
coh_bi["clientes_cohorte"] = coh_bi["cohorte"].map(tam_txt)
coh_bi["pct_vuelve"] = coh_bi["pct_vuelve"].round(2)
guardar(coh_bi, "bi_cohortes", {"cohorte": VARCHAR(7)})

# 3) Recompra ACUMULADA por cohorte y plazo (1, 2, 3, 6, 9 y 12 meses)
acum = resultado.reset_index()
acum_bi = (acum.melt(id_vars=["cohorte", "clientes"], var_name="plazo", value_name="pct_acumulado")
               .dropna())
acum_bi["plazo_meses"] = acum_bi["plazo"].str.extract(r"vuelve_en_(\d+)m")[0].astype(int)
acum_bi["cohorte"] = acum_bi["cohorte"].astype(str)
acum_bi = acum_bi.drop(columns="plazo").rename(columns={"clientes": "clientes_cohorte"})
guardar(acum_bi, "bi_cohortes_acumulado", {"cohorte": VARCHAR(7)})

# 4) CLV a 12 meses por cohorte (8 filas) y por categoria de la primera compra (21 filas)
clv_c = (v.groupby("cohorte")
          .agg(clientes=("customer_unique_id", "count"),
               primera_media=("primera", "mean"),
               despues_media=("despues", "mean"),
               clv12_medio=("clv12", "mean"))
          .reset_index())
clv_c["cohorte"] = clv_c["cohorte"].astype(str)
guardar(clv_c.round(2), "bi_clv_cohorte", {"cohorte": VARCHAR(7)})
guardar(porcat.reset_index().round(2), "bi_clv_categoria", {"categoria": VARCHAR(60)})

# 5) Recompra a 6 meses por categoria (22 filas)
guardar(cat.reset_index(), "bi_recompra_categoria", {"categoria": VARCHAR(60)})
