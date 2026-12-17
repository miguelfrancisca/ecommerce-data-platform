-- Aula 12: Modelagem dimensional (Kimball) - star schema
-- Objetivo: organizar os dados para ANÁLISE. No meio, a tabela fato (os
-- números de cada venda); nas pontas, as dimensões (quem, o quê, quando, onde).
--
--                  dim_cliente
--                       |
--   dim_produto --- fato_vendas --- dim_vendedor
--                       |
--                   dim_data
--
-- Regras:
--   Grão da fato: 1 linha = 1 item vendido (o menor detalhe possível).
--   Numa dimensão, cada chave aparece UMA vez só (senão o JOIN duplica a venda).
--   DROP TABLE IF EXISTS deixa o script idempotente: rodar 1 ou 10 vezes dá o
--   mesmo resultado. Pode apagar porque tudo é recriado a partir da bronze/prata.
-- No DB Browser, depois de criar as tabelas, aperte Ctrl+S para gravar.


-- 1. dim_produto: o quê (32.951 produtos)
DROP TABLE IF EXISTS dim_produto;
CREATE TABLE dim_produto AS
SELECT produto_id, categoria, peso_g, comprimento_cm, altura_cm, largura_cm
FROM prata_produtos;

SELECT COUNT(*) AS linhas, COUNT(DISTINCT produto_id) AS produtos FROM dim_produto;


-- 2. dim_cliente: quem comprou (96.096 pessoas reais)
-- Teste antes de construir: com DISTINCT dá 96.352 linhas para 96.096 pessoas,
-- porque 252 pessoas mudaram de endereço entre uma compra e outra.
SELECT COUNT(*) AS linhas, COUNT(DISTINCT cliente_unico_id) AS pessoas
FROM (SELECT DISTINCT cliente_unico_id, cep_prefixo, cidade, estado FROM prata_clientes);

-- Decisão: SCD Tipo 1 = guardar só o endereço MAIS RECENTE (perde o histórico).
-- Aceitável porque são só 0,26% dos clientes. O Tipo 2 (histórico) fica para depois.
DROP TABLE IF EXISTS dim_cliente;
CREATE TABLE dim_cliente AS
WITH enderecos AS (
    SELECT c.cliente_unico_id, c.cep_prefixo, c.cidade, c.estado,
           ROW_NUMBER() OVER (
               PARTITION BY c.cliente_unico_id   -- recomeça a contagem para cada pessoa
               ORDER BY p.data_compra DESC       -- a compra mais nova primeiro
           ) AS ordem
    FROM prata_clientes c
    JOIN prata_pedidos  p ON p.cliente_id = c.cliente_id
)
SELECT cliente_unico_id, cep_prefixo, cidade, estado
FROM enderecos
WHERE ordem = 1;

SELECT COUNT(*) AS linhas, COUNT(DISTINCT cliente_unico_id) AS pessoas FROM dim_cliente;


-- 3. dim_vendedor: quem vendeu (3.095 vendedores, 1.027 CEPs ganharam o zero)
DROP TABLE IF EXISTS dim_vendedor;
CREATE TABLE dim_vendedor AS
SELECT seller_id                              AS vendedor_id,
       printf('%05d', seller_zip_code_prefix) AS cep_prefixo,
       seller_city                            AS cidade,
       seller_state                           AS estado
FROM bronze_sellers;

SELECT COUNT(*) AS linhas, COUNT(DISTINCT vendedor_id) AS vendedores,
       SUM(CASE WHEN cep_prefixo LIKE '0%' THEN 1 ELSE 0 END) AS ceps_com_zero
FROM dim_vendedor;


-- 4. dim_data: quando (634 dias com compra)
DROP TABLE IF EXISTS dim_data;
CREATE TABLE dim_data AS
SELECT DISTINCT
       DATE(data_compra)                            AS data,
       CAST(strftime('%Y', data_compra) AS INTEGER) AS ano,
       CAST(strftime('%m', data_compra) AS INTEGER) AS mes,
       strftime('%Y-%m', data_compra)               AS ano_mes,
       (CAST(strftime('%m', data_compra) AS INTEGER) + 2) / 3 AS trimestre,
       CASE strftime('%w', data_compra)             -- 0 = domingo ... 6 = sábado
            WHEN '0' THEN 'domingo' WHEN '1' THEN 'segunda' WHEN '2' THEN 'terça'
            WHEN '3' THEN 'quarta'  WHEN '4' THEN 'quinta'  WHEN '5' THEN 'sexta'
            ELSE 'sábado'
       END                                          AS dia_semana,
       CASE WHEN strftime('%w', data_compra) IN ('0', '6') THEN 1 ELSE 0 END AS fim_de_semana
FROM prata_pedidos;

SELECT COUNT(*) AS linhas, COUNT(DISTINCT data) AS dias FROM dim_data;
SELECT * FROM dim_data WHERE data = '2017-10-02';   -- segunda-feira, trimestre 4


-- 5. fato_vendas: o centro da estrela (112.650 itens)
-- Guarda o cliente_unico_id (pessoa real), e não o cliente_id (que muda a cada pedido).
DROP TABLE IF EXISTS fato_vendas;
CREATE TABLE fato_vendas AS
SELECT i.order_id                AS pedido_id,
       i.order_item_id           AS item_numero,
       i.product_id              AS produto_id,      -- -> dim_produto
       i.seller_id               AS vendedor_id,     -- -> dim_vendedor
       c.cliente_unico_id,                           -- -> dim_cliente
       DATE(p.data_compra)       AS data,            -- -> dim_data
       p.status,
       i.price                   AS preco,
       i.freight_value           AS frete,
       i.price + i.freight_value AS valor_total
FROM bronze_order_items i
JOIN prata_pedidos  p ON p.pedido_id  = i.order_id
JOIN prata_clientes c ON c.cliente_id = p.cliente_id;

SELECT COUNT(*) AS linhas,                          -- 112650
       ROUND(SUM(preco), 2) AS total_produtos,      -- 13591643.70
       ROUND(SUM(frete), 2) AS total_frete          -- 2251909.54
FROM fato_vendas;


-- 6. Usando a estrela: toda pergunta é "fato + a dimensão que eu preciso"
-- SP 38,3% · RJ 13,4% · MG 11,7% · RS 5,5% · PR 5,0% (igual no Pandas)
SELECT d.estado,
       COUNT(DISTINCT f.pedido_id) AS pedidos,
       ROUND(SUM(f.preco), 2)      AS total_vendido
FROM fato_vendas f
JOIN dim_cliente d ON d.cliente_unico_id = f.cliente_unico_id
GROUP BY d.estado
ORDER BY total_vendido DESC
LIMIT 5;
