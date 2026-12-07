-- =====================================================================
-- Projeto: CantinaFácil - Controle de estoque e vendas de cantina escolar
-- Disciplina: Banco de Dados 2 (ARQDBA2) - TSI
-- Script: 05 - Views e consultas relevantes
-- Reexecutável: views com CREATE OR REPLACE; consultas são só SELECT.
-- Ordem: após 01, 02 e 03. Os valores "esperado" valem para os dados
-- iniciais do 02 (antes de rodar o 04_testes, que altera estoque e saldos).
-- Requer Oracle 12c ou superior (FETCH FIRST).
-- =====================================================================
SET DEFINE OFF

-- ---------------------------------------------------------------------
-- VIEWS
-- ---------------------------------------------------------------------

-- V_ESTOQUE_ALERTA: situação do estoque de cada produto ativo, com sugestão
-- de reposição (repor até o dobro do mínimo). Usada pelo gestor e pela aplicação.
CREATE OR REPLACE VIEW v_estoque_alerta AS
SELECT p.id_produto,
       p.nome                AS produto,
       c.nome                AS categoria,
       p.qtd_estoque,
       p.estoque_minimo,
       CASE
         WHEN p.qtd_estoque = 0                     THEN 'ESGOTADO'
         WHEN p.qtd_estoque <= p.estoque_minimo     THEN 'ESTOQUE BAIXO'
         ELSE 'OK'
       END                   AS situacao,
       GREATEST(p.estoque_minimo * 2 - p.qtd_estoque, 0) AS sugestao_reposicao
FROM produto p
JOIN categoria c ON c.id_categoria = p.id_categoria
WHERE p.ativo = 'S';

-- V_VENDAS_RESUMO: uma linha por pedido, com cliente, atendente e itens.
-- LEFT JOIN em item_pedido mantém pedidos que (por algum motivo) ficaram sem itens.
CREATE OR REPLACE VIEW v_vendas_resumo AS
SELECT pe.id_pedido,
       pe.data_pedido,
       cl.nome               AS cliente,
       cl.tipo               AS tipo_cliente,
       f.nome                AS atendente,
       pe.forma_pagamento,
       pe.status,
       COUNT(ip.id_produto)  AS itens_distintos,
       NVL(SUM(ip.quantidade), 0)                      AS unidades,
       NVL(SUM(ip.quantidade * ip.preco_unitario), 0)  AS total_itens
FROM pedido pe
JOIN cliente     cl ON cl.id_cliente     = pe.id_cliente
JOIN funcionario f  ON f.id_funcionario  = pe.id_funcionario
LEFT JOIN item_pedido ip ON ip.id_pedido = pe.id_pedido
GROUP BY pe.id_pedido, pe.data_pedido, cl.nome, cl.tipo, f.nome,
         pe.forma_pagamento, pe.status;

-- ---------------------------------------------------------------------
-- Q1. Faturamento por categoria (JOIN de 4 tabelas + agregação)
-- Pergunta de negócio: quais categorias rendem mais?
-- Esperado: Salgados 25,50 | Doces 14,00 | Bebidas 12,50 | Lanches 8,00
-- ---------------------------------------------------------------------
SELECT c.nome                              AS categoria,
       SUM(ip.quantidade)                  AS unidades_vendidas,
       SUM(ip.quantidade * ip.preco_unitario) AS faturamento
FROM categoria c
JOIN produto     p  ON p.id_categoria = c.id_categoria
JOIN item_pedido ip ON ip.id_produto  = p.id_produto
JOIN pedido      pe ON pe.id_pedido   = ip.id_pedido
WHERE pe.status = 'PAGO'
GROUP BY c.nome
ORDER BY faturamento DESC;

-- ---------------------------------------------------------------------
-- Q2. Os 5 produtos mais vendidos em unidades (agregação + ranking)
-- Pergunta: o que mais sai e deve ter prioridade na reposição?
-- ---------------------------------------------------------------------
SELECT p.nome AS produto,
       SUM(ip.quantidade) AS unidades_vendidas
FROM produto p
JOIN item_pedido ip ON ip.id_produto = p.id_produto
JOIN pedido      pe ON pe.id_pedido  = ip.id_pedido
WHERE pe.status = 'PAGO'
GROUP BY p.nome
ORDER BY unidades_vendidas DESC, p.nome
FETCH FIRST 5 ROWS ONLY;

-- ---------------------------------------------------------------------
-- Q3. Clientes que gastaram acima da média (SUBCONSULTA no HAVING)
-- Pergunta: quem são os melhores clientes?
-- Esperado: Ana Souza (31,00; a média por cliente é 20,00)
-- ---------------------------------------------------------------------
SELECT cl.nome, SUM(pe.valor_total) AS total_gasto
FROM cliente cl
JOIN pedido pe ON pe.id_cliente = cl.id_cliente
WHERE pe.status = 'PAGO'
GROUP BY cl.nome
HAVING SUM(pe.valor_total) > (SELECT AVG(total)
                              FROM (SELECT SUM(valor_total) AS total
                                    FROM pedido
                                    WHERE status = 'PAGO'
                                    GROUP BY id_cliente))
ORDER BY total_gasto DESC;

-- ---------------------------------------------------------------------
-- Q4. Produtos ativos que nunca foram vendidos (OUTER JOIN)
-- Pergunta: o que está parado na prateleira?
-- Esperado: Empada de frango, Barra de chocolate, Hambúrguer simples, Bolo no pote
-- ---------------------------------------------------------------------
SELECT p.nome AS produto, p.qtd_estoque
FROM produto p
LEFT JOIN item_pedido ip ON ip.id_produto = p.id_produto
WHERE ip.id_produto IS NULL
  AND p.ativo = 'S'
ORDER BY p.nome;

-- ---------------------------------------------------------------------
-- Q5. Ticket médio por tipo de cliente (JOIN + várias agregações)
-- Pergunta: aluno ou servidor gasta mais por pedido?
-- ---------------------------------------------------------------------
SELECT cl.tipo,
       COUNT(*)                        AS pedidos,
       ROUND(AVG(pe.valor_total), 2)   AS ticket_medio,
       SUM(pe.valor_total)             AS total
FROM cliente cl
JOIN pedido pe ON pe.id_cliente = cl.id_cliente
WHERE pe.status = 'PAGO'
GROUP BY cl.tipo
ORDER BY ticket_medio DESC;

-- ---------------------------------------------------------------------
-- Q6. Compras por fornecedor (JOIN + COUNT DISTINCT + SUM)
-- Pergunta: quanto cada fornecedor abasteceu e com quantos produtos?
-- ---------------------------------------------------------------------
SELECT f.nome                           AS fornecedor,
       COUNT(DISTINCT m.id_produto)     AS produtos_fornecidos,
       SUM(m.quantidade)                AS unidades_entregues,
       MAX(m.data_movimento)            AS ultima_entrega
FROM fornecedor f
JOIN movimento_estoque m ON m.id_fornecedor = f.id_fornecedor
WHERE m.tipo = 'ENTRADA'
GROUP BY f.nome
ORDER BY unidades_entregues DESC;

-- ---------------------------------------------------------------------
-- Q7. Produtos que exigem atenção (OPERADOR DE CONJUNTO: UNION + NOT EXISTS)
-- Une dois motivos: estoque baixo OU sem venda nos últimos 30 dias.
-- Um produto pode aparecer nos dois motivos (ex.: Hambúrguer simples).
-- ---------------------------------------------------------------------
SELECT nome AS produto, 'ESTOQUE BAIXO' AS motivo
FROM produto
WHERE ativo = 'S' AND qtd_estoque <= estoque_minimo
UNION
SELECT p.nome, 'SEM VENDAS EM 30 DIAS'
FROM produto p
WHERE p.ativo = 'S'
  AND NOT EXISTS (SELECT 1
                  FROM item_pedido ip
                  JOIN pedido pe ON pe.id_pedido = ip.id_pedido
                  WHERE ip.id_produto = p.id_produto
                    AND pe.data_pedido >= SYSDATE - 30)
ORDER BY 1, 2;

-- ---------------------------------------------------------------------
-- Uso das views
-- ---------------------------------------------------------------------
SELECT * FROM v_estoque_alerta WHERE situacao <> 'OK' ORDER BY qtd_estoque;
SELECT * FROM v_vendas_resumo ORDER BY data_pedido DESC;
