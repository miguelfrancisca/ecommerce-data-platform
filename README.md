# Plataforma Analítica de E-commerce

Projeto prático de engenharia de dados com o
[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce).

## Objetivo

Construir um pipeline completo — da ingestão ao dashboard — capaz de responder a perguntas sobre vendas, produtos, vendedores, entregas, avaliações e clientes recorrentes.

## Arquitetura planeada

```text
CSV → bronze → prata com dbt → ouro em esquema em estrela → dashboard
```

Fases seguintes: Airflow, Azure e Spark.

## Estrutura

```text
ecommerce-data-platform/
├── data/
│   └── raw/            # CSVs do Kaggle (não versionar)
├── docs/
│   └── data-dictionary.md
├── sql/
│   └── exploration/    # queries de exploração da Semana 1
├── src/                # pipeline Python (semanas 3–4)
└── README.md
```

## Semana 1

1. ~~Descarregar os 9 CSVs do Kaggle para `data/raw/`.~~ Feito — 9 ficheiros em `data/raw/` (fora do Git).
2. Correr `python3 src/profile_raw.py` e confirmar o grão, as chaves, os nulos e as relações de cada tabela.
3. Preencher `docs/data-dictionary.md`.
4. Responder às cinco perguntas em `sql/exploration/README.md`.
