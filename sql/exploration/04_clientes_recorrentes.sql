-- Pergunta 4: quantos customer_unique_id fizeram mais de um pedido?
-- Aprendizado: customer_id muda a cada pedido (99.441 = um por pedido);
-- a pessoa de verdade é o customer_unique_id (96.096 pessoas).
-- Resultado: 2.997 pessoas compraram mais de uma vez (cerca de 3%); a que mais comprou fez 17 pedidos.
-- Conferido também em Pandas: (clientes["customer_unique_id"].value_counts() > 1).sum() → 2997
SELECT COUNT(*) FROM (
    SELECT customer_unique_id
    FROM clientes
    GROUP BY customer_unique_id
    HAVING COUNT(*) > 1
);
