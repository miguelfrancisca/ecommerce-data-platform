-- Aula 11: Qualidade de dados
-- Objetivo: achar problemas escondidos nas tabelas ANTES que eles cheguem
-- num relatório. Para cada problema decidimos uma de três coisas:
--   ACEITAR          o dado parece estranho, mas tem explicação de negócio
--   CONSERTAR        sabemos o valor certo (ex.: o zero do CEP na Aula 9)
--   MARCAR E AVISAR  é erro de verdade, alguém do negócio precisa resolver
-- Regra de ouro: não apagamos o dado.


-- 1. Chaves sem par: pedidos sem nenhum item
-- O LEFT JOIN mantém todos os pedidos; quem não acha item fica com NULL.
SELECT COUNT(*) AS pedidos_sem_itens                 -- 775
FROM prata_pedidos p
LEFT JOIN bronze_order_items i ON i.order_id = p.pedido_id
WHERE i.order_id IS NULL;

-- Por quê? Olhamos o status.
-- unavailable 603 e canceled 164 = ACEITAR (ninguém comprou nada)
-- created 5, invoiced 2, shipped 1 = MARCAR E AVISAR
SELECT p.status, COUNT(*) AS quantidade
FROM prata_pedidos p
LEFT JOIN bronze_order_items i ON i.order_id = p.pedido_id
WHERE i.order_id IS NULL
GROUP BY p.status
ORDER BY quantidade DESC;


-- 2. Valores impossíveis nos pagamentos
-- SUM(CASE WHEN regra THEN 1 ELSE 0 END) conta várias regras de uma vez.
SELECT
    SUM(CASE WHEN payment_value = 0        THEN 1 ELSE 0 END) AS pagamento_zero,      -- 9
    SUM(CASE WHEN payment_value < 0        THEN 1 ELSE 0 END) AS pagamento_negativo,  -- 0
    SUM(CASE WHEN payment_installments = 0 THEN 1 ELSE 0 END) AS parcelas_zero        -- 2
FROM bronze_order_payments;

-- voucher 6 = ACEITAR (o cupom cobriu tudo)
-- not_defined 3 = MARCAR E AVISAR
SELECT order_id, payment_type, payment_installments, payment_value
FROM bronze_order_payments
WHERE payment_value = 0;


-- 3. Valores impossíveis nos produtos (o frete depende do peso)
SELECT
    SUM(CASE WHEN peso_g = 0     THEN 1 ELSE 0 END) AS peso_zero,   -- 4
    SUM(CASE WHEN peso_g IS NULL THEN 1 ELSE 0 END) AS peso_vazio   -- 2
FROM prata_produtos;


-- 4. Dados que se contradizem: datas fora de ordem
-- O texto ISO ordena igual ao tempo, então o < funciona direto.
SELECT
    SUM(CASE WHEN data_envio   < data_compra THEN 1 ELSE 0 END) AS enviado_antes_da_compra,  -- 166
    SUM(CASE WHEN data_entrega < data_envio  THEN 1 ELSE 0 END) AS entregue_antes_do_envio   -- 23
FROM prata_pedidos;

-- Quantos dias de diferença? 164 têm só horas (relógio de sistemas
-- diferentes) = ACEITAR com tolerância de 1 dia. 2 (4 e 171 dias) = AVISAR.
SELECT CAST(julianday(data_compra) - julianday(data_envio) AS INTEGER) AS dias_de_diferenca,
       COUNT(*) AS quantidade
FROM prata_pedidos
WHERE data_envio < data_compra
GROUP BY dias_de_diferenca
ORDER BY dias_de_diferenca;

-- Status que contradiz a data de entrega (o AND exige as duas condições)
SELECT
    SUM(CASE WHEN status = 'delivered' AND data_entrega IS NULL     THEN 1 ELSE 0 END) AS entregue_sem_data,     -- 8
    SUM(CASE WHEN status = 'canceled'  AND data_entrega IS NOT NULL THEN 1 ELSE 0 END) AS cancelado_com_entrega  -- 6
FROM prata_pedidos;


-- 5. Nulos: vazio nem sempre é erro
-- COUNT(*) - COUNT(coluna) = quantas linhas estão vazias.
SELECT
    COUNT(*)                          AS total_pedidos,   -- 99441
    COUNT(*) - COUNT(data_aprovacao)  AS sem_aprovacao,   -- 160
    COUNT(*) - COUNT(data_envio)      AS sem_envio,       -- 1783
    COUNT(*) - COUNT(data_entrega)    AS sem_entrega      -- 2965
FROM prata_pedidos;

-- Os vazios crescem a cada etapa: o pedido que para no caminho fica sem as
-- datas seguintes. Dos 2965 sem entrega, só os 8 "delivered" são erro.
SELECT status, COUNT(*) AS quantidade
FROM prata_pedidos
WHERE data_entrega IS NULL
GROUP BY status
ORDER BY quantidade DESC;

-- Os testes automáticos (as mesmas regras em Python, com log) estão em
-- src/testes_qualidade.py
