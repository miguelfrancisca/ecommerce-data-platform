# Plataforma de Dados de E-commerce

Projeto prático de engenharia de dados com o
[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce):
dados reais de vendas de um e-commerce brasileiro (2016 a 2018), com pedidos, clientes, produtos, vendedores, pagamentos e avaliações.

## Objetivo

Construir um pipeline completo, da ingestão ao dashboard, que responda a perguntas de negócio sobre vendas, produtos, vendedores, entregas, avaliações e clientes recorrentes.

## Arquitetura

```text
CSV ──► 🥉 bronze ──► 🥈 prata ──► 🥇 ouro (star schema) ──► 📊 dashboard
        (dado cru)    (limpo)      (fato + dimensões)          (Power BI)
```

| Camada | O que guarda | Status |
|---|---|---|
| 🥉 **Bronze** | Os 9 CSVs, gravados no banco **sem nenhuma mudança** | ✅ Pronta |
| 🥈 **Prata** | Dados limpos e validados (tipos, nulos, duplicados) | 🔜 Próxima |
| 🥇 **Ouro** | Modelagem dimensional (Kimball): tabela fato e dimensões | ⏳ |
| 📊 **Dashboard** | Power BI com as perguntas de negócio | ⏳ |

O projeto evolui em versões:

1. **Versão 1:** Python + SQL (SQLite), no computador ← *em andamento*
2. **Versão 2:** dbt
3. **Versão 3:** Docker e Airflow
4. **Versão 4:** AWS (S3, Lambda, Athena)
5. **Versão 5:** Spark (PySpark, Parquet)
6. **Extra:** tempo real com Kafka

## O que já foi feito

### Exploração dos dados

- `orders` tem **99.441** pedidos, um por linha (`order_id` é único).
- `customers` tem **99.441** linhas, mas só **96.096** clientes reais.
  - O `customer_id` muda a cada pedido. A pessoa de verdade é o `customer_unique_id`.
- **2.997** clientes compraram mais de uma vez; o recordista fez **17** pedidos.
  - A consulta está em [`sql/exploration/04_clientes_recorrentes.sql`](sql/exploration/04_clientes_recorrentes.sql).
- `order_items` tem **112.650** linhas, mais que os pedidos, porque um pedido pode ter vários itens.
  - Esse é o **grão** da tabela: 1 linha = 1 item de um pedido.

### Leitura dos 9 arquivos de uma vez

Uma função `ler()` monta o caminho de cada CSV a partir do nome, e um `for` percorre a lista dos 9 arquivos.

O arquivo `product_category_name_translation.csv` não segue o padrão de nome dos outros, por isso tem um tratamento próprio com `if` / `else`.

### Camada bronze

Os 9 CSVs foram gravados no banco com o prefixo `bronze_`, **sem mudar nada**. Assim a bronze funciona como um backup fiel da origem.

As contagens foram **validadas por dois caminhos**: no Python e no SQL (`UNION ALL`), com os mesmos números.

| Tabela | Linhas |
|---|---:|
| `bronze_orders` | 99.441 |
| `bronze_order_items` | 112.650 |
| `bronze_order_payments` | 103.886 |
| `bronze_order_reviews` | 99.224 |
| `bronze_customers` | 99.441 |
| `bronze_products` | 32.951 |
| `bronze_sellers` | 3.095 |
| `bronze_geolocation` | 1.000.163 |
| `bronze_product_category_name_translation` | 71 |

A conferência em SQL está em [`sql/bronze/07_conferir_bronze.sql`](sql/bronze/07_conferir_bronze.sql).

## Estrutura

```text
ecommerce-data-platform/
├── data/
│   └── raw/                 # os 9 CSVs do Kaggle (fora do Git)
├── docs/
│   └── data-dictionary.md   # dicionário de dados
├── sql/
│   ├── exploration/         # consultas de exploração
│   └── bronze/              # conferência da camada bronze
├── src/
│   └── profile_raw.py       # perfil rápido dos CSVs
├── exploracao.ipynb         # notebook com o passo a passo e os resumos
└── README.md
```

O banco `ecommerce.db` não vai para o GitHub (está no `.gitignore`). Ele pode ser recriado a partir dos CSVs.

## Como rodar

1. Baixe o dataset no [Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) e coloque os 9 CSVs em `data/raw/`.
2. Instale o Pandas e o Jupyter: `pip install pandas jupyter`.
3. Abra o `exploracao.ipynb` e rode as células em ordem. A camada bronze é criada no arquivo `ecommerce.db`.
4. Para conferir em SQL, abra o `ecommerce.db` no DB Browser for SQLite e rode `sql/bronze/07_conferir_bronze.sql`.

## Próximos passos

- [ ] Tratar erros na carga com `try/except` e gravar um log
- [ ] Camada prata: limpar clientes, produtos, pedidos e datas
- [ ] Testes de qualidade de dados
- [ ] Modelagem dimensional (Kimball): `fato_vendas`, `dim_cliente`, `dim_produto`, `dim_vendedor`
- [ ] Camada ouro: vendas por mês, produtos mais vendidos, clientes recorrentes, atrasos nas entregas
- [ ] Dashboard no Power BI

## Tecnologias

Python · Pandas · SQL · SQLite · Jupyter · Git/GitHub
