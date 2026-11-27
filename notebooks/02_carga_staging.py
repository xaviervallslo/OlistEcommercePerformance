"""
Proyecto : E-commerce Business Performance & Profitability (dataset Olist)
Paso     : 02 - Carga de los 9 CSV en SQL Server (esquema stg, copia fiel)

Requisitos : pip install pandas sqlalchemy pyodbc
             ODBC Driver 18 for SQL Server instalado
Antes      : ejecutar sql/01_crear_base_y_tablas.sql
Despues    : ejecutar sql/02_carga_final_y_validacion.sql

Idea: todo se carga como TEXTO (dtype=str) para que los datos lleguen identicos
a los CSV. La conversion de tipos se hace despues, en SQL, donde se puede ver
que fila falla y por que.
"""
import pandas as pd
from pathlib import Path
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL
from sqlalchemy.types import NVARCHAR

# AJUSTAR: carpeta con los 9 CSV originales (no se modifican nunca)
ruta = Path(r"C:\ruta\a\tu\proyecto\ecommerce-olist\data\raw")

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
engine = create_engine(url, fast_executemany=True)

archivos = {
    "olist_customers_dataset.csv": "customers",
    "olist_geolocation_dataset.csv": "geolocation",
    "olist_order_items_dataset.csv": "order_items",
    "olist_order_payments_dataset.csv": "order_payments",
    "olist_order_reviews_dataset.csv": "order_reviews",
    "olist_orders_dataset.csv": "orders",
    "olist_products_dataset.csv": "products",
    "olist_sellers_dataset.csv": "sellers",
    "product_category_name_translation.csv": "category_translation",
}

for archivo, tabla in archivos.items():
    df = pd.read_csv(ruta / archivo, dtype=str)
    tipos = {c: NVARCHAR(500) for c in df.columns}
    for c in ("review_comment_title", "review_comment_message"):
        if c in df.columns:
            tipos[c] = NVARCHAR(None)  # None = tamano maximo (comentarios largos)
    df.to_sql(tabla, engine, schema="stg", if_exists="replace",
              index=False, dtype=tipos, chunksize=5000)
    with engine.connect() as con:
        n = con.execute(text(f"SELECT COUNT(*) FROM stg.{tabla}")).scalar()
    print(f"{tabla:22} CSV: {len(df):>9,}   SQL Server: {n:>9,}")

# Recuentos esperados (validados): customers 99.441 | geolocation 1.000.163 |
# order_items 112.650 | order_payments 103.886 | order_reviews 99.224 |
# orders 99.441 | products 32.951 | sellers 3.095 | category_translation 71
