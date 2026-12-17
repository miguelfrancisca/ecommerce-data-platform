"""Testes automáticos de qualidade de dados — Aula 11.

Roda todas as verificações de uma vez e anota o resultado em qualidade.log.
Cada teste tem um nome, a quantidade encontrada e um limite aceitável:
se a quantidade passar do limite, o teste falha e vira WARNING no log.

As mesmas regras, em SQL, estão em sql/qualidade/11_qualidade_dados.sql.

Uso (na pasta do projeto, com o DB Browser fechado):
    python src/testes_qualidade.py
"""

import logging
import sqlite3

import pandas as pd

# ---------- 1. Preparar o log (um arquivo só para qualidade) ----------
log = logging.getLogger("qualidade")
log.setLevel(logging.INFO)
if not log.handlers:  # evita anotar 2x se rodar de novo no Jupyter
    arquivo = logging.FileHandler("qualidade.log", encoding="utf-8")
    arquivo.setFormatter(logging.Formatter("%(asctime)s | %(levelname)s | %(message)s"))
    log.addHandler(arquivo)

# ---------- 2. Ler as tabelas ----------
conexao = sqlite3.connect("ecommerce.db")
pedidos = pd.read_sql("SELECT * FROM prata_pedidos", conexao)
pagamentos = pd.read_sql("SELECT * FROM bronze_order_payments", conexao)
produtos = pd.read_sql("SELECT * FROM prata_produtos", conexao)
conexao.close()

# As datas chegam como texto: viram data de verdade (Aula 10)
for coluna in ["data_compra", "data_aprovacao", "data_envio", "data_entrega"]:
    pedidos[coluna] = pd.to_datetime(pedidos[coluna])


# ---------- 3. A função que faz cada teste ----------
def verificar(nome, quantidade, limite):
    """Compara a quantidade encontrada com o limite aceitável."""
    if quantidade <= limite:
        log.info(f"OK    | {nome}: {quantidade} (limite {limite})")
        print(f"OK    {nome}: {quantidade}")
    else:
        log.warning(f"FALHA | {nome}: {quantidade} (limite {limite})")
        print(f"FALHA {nome}: {quantidade} (limite {limite})")


# ---------- 4. Os testes ----------
# Pagamentos
verificar("Pagamento negativo", (pagamentos["payment_value"] < 0).sum(), 0)
verificar(
    "Pagamento zero fora de voucher",  # voucher pode ser zero
    ((pagamentos["payment_value"] == 0) & (pagamentos["payment_type"] != "voucher")).sum(),
    0,
)
verificar("Cartão com zero parcelas", (pagamentos["payment_installments"] == 0).sum(), 0)

# Produtos
verificar("Produto com peso zero", (produtos["peso_g"] == 0).sum(), 0)

# Datas fora de ordem (tolerância de 1 dia para o relógio dos sistemas)
um_dia = pd.Timedelta(days=1)
verificar(
    "Envio mais de 1 dia antes da compra",
    (pedidos["data_compra"] - pedidos["data_envio"] > um_dia).sum(),
    0,
)
verificar("Entrega antes do envio", (pedidos["data_entrega"] < pedidos["data_envio"]).sum(), 0)

# Status que contradiz a data
verificar(
    "Entregue sem data de entrega",
    ((pedidos["status"] == "delivered") & pedidos["data_entrega"].isna()).sum(),
    0,
)
verificar(
    "Cancelado com data de entrega",
    ((pedidos["status"] == "canceled") & pedidos["data_entrega"].notna()).sum(),
    0,
)
