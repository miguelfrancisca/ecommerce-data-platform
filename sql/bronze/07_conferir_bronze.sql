-- Aula 7: Camada bronze
-- A bronze guarda os 9 CSVs da Olist no banco SEM mudar nada.
-- As tabelas foram gravadas pelo Python (for + to_sql), com o prefixo "bronze_".
-- Aqui conferimos pelo SQL se está tudo certo.

-- 1. Lista todas as tabelas do banco.
--    O sqlite_master é a "lista de tudo" que o SQLite guarda sozinho.
SELECT name
FROM sqlite_master
WHERE type = 'table'
ORDER BY name;

-- 2. Apaga as tabelas de teste, que tinham os mesmos dados sem o prefixo.
--    DROP TABLE apaga a tabela inteira e não tem lixeira: confira o nome antes!
--    IF EXISTS evita erro se a tabela já não existir.
--    No DB Browser, depois de rodar, aperte Ctrl+S para gravar.
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS sellers;
DROP TABLE IF EXISTS clientes;

-- 3. Conta as linhas de cada tabela bronze.
--    UNION ALL empilha os resultados, um embaixo do outro.
--    Os números precisam ser iguais aos do Python (validação por dois caminhos).
SELECT 'bronze_orders' AS tabela, COUNT(*) AS linhas FROM bronze_orders
UNION ALL
SELECT 'bronze_order_items', COUNT(*) FROM bronze_order_items
UNION ALL
SELECT 'bronze_order_payments', COUNT(*) FROM bronze_order_payments
UNION ALL
SELECT 'bronze_order_reviews', COUNT(*) FROM bronze_order_reviews
UNION ALL
SELECT 'bronze_customers', COUNT(*) FROM bronze_customers
UNION ALL
SELECT 'bronze_products', COUNT(*) FROM bronze_products
UNION ALL
SELECT 'bronze_sellers', COUNT(*) FROM bronze_sellers
UNION ALL
SELECT 'bronze_geolocation', COUNT(*) FROM bronze_geolocation
UNION ALL
SELECT 'bronze_product_category_name_translation', COUNT(*) FROM bronze_product_category_name_translation;

-- Resultado (11/12/2026):
-- bronze_orders                              99441
-- bronze_order_items                        112650
-- bronze_order_payments                     103886
-- bronze_order_reviews                       99224
-- bronze_customers                           99441
-- bronze_products                            32951
-- bronze_sellers                              3095
-- bronze_geolocation                       1000163
-- bronze_product_category_name_translation      71
