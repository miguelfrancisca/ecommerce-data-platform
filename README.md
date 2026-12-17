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
| 🥈 **Prata** | Dados limpos e validados (tipos, nulos, duplicados) | 🔨 Em andamento |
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

### Carga à prova de erros: `try/except` e log

Se um arquivo faltar, a carga **não para**: o `try/except FileNotFoundError` avisa e segue para o próximo.

Tudo fica anotado num arquivo de log (`carga_bronze.log`), com data, hora, nível e mensagem:

```text
2026-12-16 09:47:12,358 | INFO  | bronze_orders: 99441 linhas gravadas, confere com o arquivo
2026-12-16 09:47:12,358 | ERROR | arquivo_que_nao_existe: arquivo não encontrado
```

Depois de gravar cada tabela, o código pergunta ao banco quantas linhas ele tem (`SELECT COUNT(*)`) e compara com o arquivo. A validação por dois caminhos ficou **automática**.

### Camada prata: clientes e produtos

A prata cria tabelas **novas** (prefixo `prata_`) com os dados consertados. A bronze continua intacta.

Roteiro usado para limpar cada tabela:

1. Os nomes das colunas são claros?
2. Os tipos estão certos?
3. Tem nulos?
4. Tem espaços ou maiúsculas bagunçados?
5. Tem duplicados?
6. Tem valores impossíveis?

O que foi encontrado e consertado:

| Problema | Onde | Solução (SQL / Python) |
|---|---|---|
| CEP perdeu o zero da frente (`09790` virou `9790`), em **23.995** clientes | `customers` | `printf('%05d', cep)` / `.astype(str).str.zfill(5)` |
| Erro de digitação no arquivo original: `lenght` em vez de `length` | `products` | colunas renomeadas para português |
| **610** produtos sem categoria | `products` | `COALESCE(categoria, 'sem_categoria')` / `.fillna("sem_categoria")` |
| Espaços e maiúsculas nas cidades | `customers` | conferido: **0** casos, não precisou mexer |
| Produtos duplicados | `products` | conferido: **0** casos |

A mesma limpeza foi feita em SQL e em Python, e as tabelas ficaram **idênticas** (`.equals()` = `True`).
SQL em [`sql/prata/09_prata_clientes_produtos.sql`](sql/prata/09_prata_clientes_produtos.sql).

### Camada prata: pedidos e datas

No SQLite a data é guardada como **texto** no formato ISO (`2017-10-02 10:56:33`), que ordena certo. No Pandas, ela vira data de verdade com `pd.to_datetime`.

A `prata_pedidos` ganhou 3 colunas calculadas:

| Coluna | O que é | SQLite | Python |
|---|---|---|---|
| `ano_mes` | mês da compra | `strftime('%Y-%m', data)` | `.dt.strftime("%Y-%m")` |
| `dias_entrega` | dias entre a compra e a entrega | `julianday(entrega) - julianday(compra)` | `(entrega - compra).dt.days` |
| `atrasou` | 1 = chegou depois do prometido | `CASE WHEN ... THEN 1 ELSE 0 END` | `entrega.dt.normalize() > prevista` |

Resultado (igual em SQL e Python): **99.441** pedidos, **96.476** com entrega e **6.535** atrasados (6,8%).
SQL em [`sql/prata/10_prata_pedidos.sql`](sql/prata/10_prata_pedidos.sql).

Na revisão desta aula apareceram dois erros comuns, e as soluções ficaram anotadas no notebook:

| Erro | Causa | Solução |
|---|---|---|
| `database is locked` | o DB Browser segurava o banco depois de um `CREATE TABLE` | gravar (Ctrl+S) e fechar o DB Browser antes de usar o Python |
| `KeyError` | a variável ainda tinha os nomes antigos, porque a célula anterior falhou | rodar as células do notebook na ordem, de cima para baixo |

### Qualidade de dados

Antes de um número chegar num relatório, ele é testado. Para cada problema encontrado decidimos uma de três coisas, **sem apagar o dado**:

- **aceitar**: parece estranho, mas tem explicação de negócio;
- **consertar**: sabemos o valor certo (como o zero do CEP);
- **marcar e avisar**: é erro de verdade, e o time de negócio precisa resolver.

| Verificação | Encontrados | Explicação | Erros de verdade |
|---|---|---|---|
| Pedidos sem nenhum item (`LEFT JOIN ... IS NULL`) | 775 | 603 indisponíveis e 164 cancelados: ninguém comprou nada | 8 |
| Pagamento de R$ 0 | 9 | 6 pagos com voucher (o cupom cobriu tudo) | 3 (`not_defined`) |
| Cartão com zero parcelas | 2 | nenhuma | 2 |
| Produto com peso 0 g | 4 | nenhuma (o frete depende do peso) | 4 |
| Envio antes da compra | 166 | 164 com só horas de diferença: relógio de sistemas diferentes | 2 |
| Entrega antes do envio | 23 | nenhuma | 23 |
| Status contradiz a entrega | 14 | nenhuma | 8 entregues sem data, 6 cancelados com entrega |
| Pedidos sem data de entrega | 2.965 | estão a caminho, cancelados, indisponíveis ou em preparo | 8 (os mesmos `delivered`) |

O que aprendi:

- **Quase todo dado esquisito tem explicação.** Por isso investigamos o motivo (normalmente pelo `status`) antes de decidir.
- **Vazio nem sempre é erro.** Os nulos crescem a cada etapa (aprovação 160, envio 1.783, entrega 2.965), porque o pedido que para no caminho fica sem as datas seguintes. Um vazio só é erro quando o status diz que a etapa já aconteceu.
- **Tolerância:** não exigimos perfeição. Até 1 dia de diferença de relógio é aceito.
- **Validação cruzada:** o SQL e o Python (`merge(..., indicator=True)`) deram os mesmos 775 pedidos sem itens.

Os **testes automáticos** rodam as 8 regras de uma vez e anotam o resultado em `qualidade.log`: `INFO` quando passa e `WARNING` quando falha. Resultado hoje: 1 passou (nenhum pagamento negativo) e 7 falharam. Uma falha não é um defeito do teste: o teste fez o trabalho dele, que é avisar.
SQL em [`sql/qualidade/11_qualidade_dados.sql`](sql/qualidade/11_qualidade_dados.sql) e testes em [`src/testes_qualidade.py`](src/testes_qualidade.py).

### Modelagem dimensional (Kimball): star schema

As tabelas limpas foram organizadas para **análise**, no modelo estrela do Ralph Kimball. No meio fica a **fato**, com os números de cada venda. Nas pontas ficam as **dimensões**, com as descrições: quem, o quê, quando e onde.

```text
                 dim_cliente
               (96.096 pessoas)
                      │
dim_produto ──── fato_vendas ──── dim_vendedor
 (32.951)       (112.650 itens)      (3.095)
                      │
                  dim_data
                 (634 dias)
```

| Tabela | 1 linha = | Linhas | Como foi feita |
|---|---|---:|---|
| `fato_vendas` | 1 item vendido | 112.650 | itens + pedidos + clientes; medidas `preco`, `frete`, `valor_total` |
| `dim_cliente` | 1 pessoa real | 96.096 | endereço da compra mais recente (`ROW_NUMBER`) |
| `dim_produto` | 1 produto | 32.951 | colunas da `prata_produtos` |
| `dim_vendedor` | 1 vendedor | 3.095 | da bronze, com o zero do CEP devolvido em 1.027 vendedores |
| `dim_data` | 1 dia com compra | 634 | ano, mês, trimestre, dia da semana e fim de semana |

Decisões e regras:

- **Grão:** 1 item, e não 1 pedido. É o menor detalhe possível, e por isso dá para saber qual produto e qual vendedor de cada venda.
- **Cada chave aparece uma vez só** numa dimensão. Se não, o `JOIN` duplica a venda. Todas as dimensões foram conferidas com `COUNT(*) = COUNT(DISTINCT chave)`.
- **Endereço do cliente (SCD Tipo 1):** 252 pessoas mudaram de endereço entre compras. A `dim_cliente` guarda só o endereço mais recente. Isso é aceitável, porque são 0,26% dos clientes, mas uma venda antiga pode aparecer no estado novo. Guardar o histórico (Tipo 2) fica para depois.
- **Script idempotente:** cada tabela começa com `DROP TABLE IF EXISTS`. Rodar 1 ou 10 vezes dá o mesmo resultado.

Resultado: **R$ 13,59 milhões** em produtos e **R$ 2,25 milhões** de frete. Para responder uma pergunta, basta juntar a fato com a dimensão que ela precisa. Vendas por estado, igual em SQL e em Pandas (`merge` + `groupby` + `agg`):

| Estado | Pedidos | Vendido | % |
|---|---:|---:|---:|
| SP | 41.381 | R$ 5.205.024,43 | 38,3% |
| RJ | 12.763 | R$ 1.823.953,48 | 13,4% |
| MG | 11.541 | R$ 1.585.069,01 | 11,7% |
| RS | 5.432 | R$ 750.384,02 | 5,5% |
| PR | 4.996 | R$ 682.128,89 | 5,0% |

SQL em [`sql/modelagem/12_star_schema.sql`](sql/modelagem/12_star_schema.sql).

## Estrutura

```text
ecommerce-data-platform/
├── data/
│   └── raw/                 # os 9 CSVs do Kaggle (fora do Git)
├── docs/
│   └── data-dictionary.md   # dicionário de dados
├── sql/
│   ├── exploration/         # consultas de exploração
│   ├── bronze/              # conferência da camada bronze
│   ├── prata/               # limpeza da camada prata
│   ├── modelagem/           # star schema (fato e dimensões)
│   └── qualidade/           # verificações de qualidade de dados
├── src/
│   ├── profile_raw.py       # perfil rápido dos CSVs
│   └── testes_qualidade.py  # testes automáticos de qualidade
├── exploracao.ipynb         # notebook com o passo a passo e os resumos
└── README.md
```

O banco `ecommerce.db` não vai para o GitHub (está no `.gitignore`). Ele pode ser recriado a partir dos CSVs.

## Como rodar

1. Baixe o dataset no [Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) e coloque os 9 CSVs em `data/raw/`.
2. Instale o Pandas e o Jupyter: `pip install pandas jupyter`.
3. Abra o `exploracao.ipynb` e rode as células em ordem. A camada bronze é criada no arquivo `ecommerce.db`.
4. Para conferir em SQL, abra o `ecommerce.db` no DB Browser for SQLite e rode os arquivos da pasta `sql/` em ordem (`07`, `09`, `10`, `11`, `12`...).
5. Para rodar os testes de qualidade: `python src/testes_qualidade.py` (o resultado fica em `qualidade.log`).

## Próximos passos

- [x] Tratar erros na carga com `try/except` e gravar um log
- [x] Camada prata: limpar clientes, produtos, pedidos e datas
- [x] Testes de qualidade de dados
- [x] Modelagem dimensional (Kimball): `fato_vendas`, `dim_cliente`, `dim_produto`, `dim_vendedor`, `dim_data`
- [ ] Camada ouro: vendas por mês, produtos mais vendidos, clientes recorrentes, atrasos nas entregas ← *próxima aula*
- [ ] Dashboard no Power BI

## Tecnologias

Python · Pandas · SQL · SQLite · Jupyter · Git/GitHub
