-- Aula 10: Camada prata, pedidos e datas
-- Objetivo: deixar as datas dos pedidos prontas para análise
-- (pedidos por mês, dias de entrega e atrasos).
-- No DB Browser, depois de criar a tabela, aperte Ctrl+S para gravar.


-- 1. Como a data está guardada?
-- O SQLite NÃO tem tipo "data": ela fica como TEXTO, no formato ISO
-- (ano-mês-dia hora:min:seg). Por isso ordenar funciona.
SELECT order_purchase_timestamp,
       typeof(order_purchase_timestamp) AS tipo
FROM bronze_orders
LIMIT 3;


-- 2. Funções de data do SQLite
--   DATE(x)               tira a hora:            2017-10-02 10:56:33 -> 2017-10-02
--   strftime('%Y-%m', x)  pega pedaços da data:   -> 2017-10
--   julianday(x)          transforma em número de dias, para poder subtrair
--   CAST(... AS INTEGER)  tira a parte quebrada:  8.44 -> 8
--
-- No SQL Server seria: CAST(x AS DATE), FORMAT(x, 'yyyy-MM'),
-- DATEDIFF(DAY, compra, entrega) e TOP 3 em vez de LIMIT 3.
SELECT
    order_purchase_timestamp                          AS compra,
    DATE(order_purchase_timestamp)                    AS so_data,
    strftime('%Y-%m', order_purchase_timestamp)       AS ano_mes,
    order_delivered_customer_date                     AS entrega,
    CAST(julianday(order_delivered_customer_date)
       - julianday(order_purchase_timestamp) AS INTEGER) AS dias_entrega
FROM bronze_orders
LIMIT 3;


-- 3. Cria a prata de pedidos, com 3 colunas calculadas:
--   ano_mes       para contar pedidos por mês
--   dias_entrega  quantos dias a entrega levou
--   atrasou       1 = chegou depois do prometido, 0 = no prazo, NULL = não chegou
DROP TABLE IF EXISTS prata_pedidos;

CREATE TABLE prata_pedidos AS
SELECT
    order_id                                     AS pedido_id,
    customer_id                                  AS cliente_id,
    order_status                                 AS status,
    order_purchase_timestamp                     AS data_compra,
    order_approved_at                            AS data_aprovacao,
    order_delivered_carrier_date                 AS data_envio,
    order_delivered_customer_date                AS data_entrega,
    DATE(order_estimated_delivery_date)          AS data_prevista,
    strftime('%Y-%m', order_purchase_timestamp)  AS ano_mes,
    CAST(julianday(order_delivered_customer_date)
       - julianday(order_purchase_timestamp) AS INTEGER) AS dias_entrega,
    CASE
        WHEN order_delivered_customer_date IS NULL THEN NULL
        WHEN DATE(order_delivered_customer_date) > DATE(order_estimated_delivery_date) THEN 1
        ELSE 0
    END                                          AS atrasou
FROM bronze_orders;


-- 4. Conferência
--   COUNT(*)      conta todas as linhas
--   COUNT(coluna) conta só as linhas em que a coluna não está vazia
-- Resultado: 99.441 pedidos, 96.476 com entrega, 6.535 atrasados (6,8%).
-- O Python (pd.to_datetime, .dt.strftime, .dt.days) chegou nos mesmos números.
SELECT COUNT(*)            AS pedidos,
       COUNT(dias_entrega) AS com_entrega,
       SUM(atrasou)        AS atrasados
FROM prata_pedidos;

-- Dados contraditórios encontrados (tratar na Aula 11, qualidade de dados):
--   8 pedidos "delivered" sem data de entrega
--   6 pedidos "canceled" com data de entrega
