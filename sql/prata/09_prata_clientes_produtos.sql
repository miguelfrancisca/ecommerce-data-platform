-- Aula 9: Camada prata, clientes e produtos
-- A prata arruma o que estiver errado na bronze, para todo mundo poder confiar nos dados.
-- A bronze continua intacta: a prata é uma tabela NOVA, com o prefixo "prata_".
--
-- Roteiro da limpeza:
--   1. Nomes das colunas claros?      4. Espaços ou maiúsculas bagunçados?
--   2. Tipos certos?                  5. Duplicados?
--   3. Nulos?                         6. Valores impossíveis? (Aula 11)
-- No DB Browser, depois de criar as tabelas, aperte Ctrl+S para gravar.


-- ===== CLIENTES =====

-- Problema 1: o CEP perdeu o zero da frente.
-- No CSV era "09790", mas o Pandas leu como número e gravou 9790.
-- 23.995 clientes foram afetados.
-- printf('%05d', ...) escreve com 5 dígitos, completando com zeros.
SELECT customer_city,
       customer_zip_code_prefix AS cep_bronze,
       printf('%05d', customer_zip_code_prefix) AS cep_prata
FROM bronze_customers
WHERE customer_city = 'sao bernardo do campo'
LIMIT 3;

-- Cria a prata de clientes: CEP consertado e colunas em português.
DROP TABLE IF EXISTS prata_clientes;

CREATE TABLE prata_clientes AS
SELECT
    customer_id                                AS cliente_id,
    customer_unique_id                         AS cliente_unico_id,
    printf('%05d', customer_zip_code_prefix)   AS cep_prefixo,
    customer_city                              AS cidade,
    customer_state                             AS estado
FROM bronze_customers;

-- Conferência: 99.441 linhas, igual à bronze.
SELECT COUNT(*) FROM prata_clientes;

-- Conferir antes de limpar: alguma cidade com espaço sobrando ou maiúscula?
-- Resultado: 0. As cidades já vieram limpas, não precisa mexer.
SELECT COUNT(*) AS cidades_baguncadas
FROM prata_clientes
WHERE cidade <> TRIM(LOWER(cidade));


-- ===== PRODUTOS =====

-- Problema 1: erro de digitação no arquivo original ("lenght" em vez de "length").
-- Problema 2: 610 produtos sem categoria (NULL).
-- Atenção: para nulo use IS NULL, nunca = NULL.
SELECT COUNT(*) AS sem_categoria
FROM bronze_products
WHERE product_category_name IS NULL;

-- Cria a prata de produtos: colunas em português (o erro some)
-- e COALESCE troca a categoria vazia por 'sem_categoria'.
DROP TABLE IF EXISTS prata_produtos;

CREATE TABLE prata_produtos AS
SELECT
    product_id                                         AS produto_id,
    COALESCE(product_category_name, 'sem_categoria')   AS categoria,
    product_name_lenght                                AS tamanho_nome,
    product_description_lenght                         AS tamanho_descricao,
    product_photos_qty                                 AS qtd_fotos,
    product_weight_g                                   AS peso_g,
    product_length_cm                                  AS comprimento_cm,
    product_height_cm                                  AS altura_cm,
    product_width_cm                                   AS largura_cm
FROM bronze_products;

-- Conferência: nenhuma categoria vazia e 610 'sem_categoria'.
SELECT categoria, COUNT(*) AS produtos
FROM prata_produtos
WHERE categoria = 'sem_categoria' OR categoria IS NULL
GROUP BY categoria;

-- A mesma limpeza foi feita em Python (rename, astype(str).str.zfill(5), fillna)
-- e as tabelas ficaram idênticas: .equals() deu True para clientes e produtos.
