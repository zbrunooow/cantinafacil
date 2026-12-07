-- =====================================================================
-- Projeto: CantinaFácil - Controle de estoque e vendas de cantina escolar
-- Disciplina: Banco de Dados 2 (ARQDBA2) - TSI
-- Script: 02 - DML (dados de teste)
-- Pré-requisito: executar ANTES o 01_ddl_cantinafacil.sql, que recria as
-- tabelas do zero. Com isso os IDs (identity) recomeçam em 1 e os
-- scripts de teste (04) conseguem contar com eles.
-- Observação: nomes, e-mails e CNPJs abaixo são fictícios.
-- Coerência: qtd_estoque de cada produto = soma das ENTRADAS - soma das SAÍDAS.
-- =====================================================================
SET DEFINE OFF

-- ---------------------------------------------------------------------
-- Categorias (ids 1 a 4)
-- ---------------------------------------------------------------------
INSERT INTO categoria (nome) VALUES ('Salgados');
INSERT INTO categoria (nome) VALUES ('Bebidas');
INSERT INTO categoria (nome) VALUES ('Doces');
INSERT INTO categoria (nome) VALUES ('Lanches');

-- ---------------------------------------------------------------------
-- Fornecedores (ids 1 a 3)
-- ---------------------------------------------------------------------
INSERT INTO fornecedor (nome, cnpj, telefone) VALUES ('Padaria Pão Quente Ltda',       '11222333000181', '(16) 3333-1001');
INSERT INTO fornecedor (nome, cnpj, telefone) VALUES ('Bebidas Araraquara Distribuidora','22333444000172', '(16) 3333-2002');
INSERT INTO fornecedor (nome, cnpj, telefone) VALUES ('Doces e Cia Atacado',             '33444555000163', '(16) 3333-3003');

-- ---------------------------------------------------------------------
-- Funcionários (ids 1 a 3)
-- ---------------------------------------------------------------------
INSERT INTO funcionario (nome, perfil) VALUES ('Marcos Silva',   'ATENDENTE');
INSERT INTO funcionario (nome, perfil) VALUES ('Júlia Costa',    'ATENDENTE');
INSERT INTO funcionario (nome, perfil) VALUES ('Sérgio Almeida', 'GESTOR');

-- ---------------------------------------------------------------------
-- Clientes (ids 1 a 6)
-- ---------------------------------------------------------------------
INSERT INTO cliente (nome, tipo, email, saldo_credito) VALUES ('Ana Souza',    'ALUNO',     'ana.souza@exemplo.com',    25.00);
INSERT INTO cliente (nome, tipo, email, saldo_credito) VALUES ('Bruno Lima',   'ALUNO',     'bruno.lima@exemplo.com',    0.00);
INSERT INTO cliente (nome, tipo, email, saldo_credito) VALUES ('Carla Mendes', 'SERVIDOR',  'carla.mendes@exemplo.com', 20.00);
INSERT INTO cliente (nome, tipo, email, saldo_credito) VALUES ('Diego Rocha',  'ALUNO',     'diego.rocha@exemplo.com',   5.00);
INSERT INTO cliente (nome, tipo, email, saldo_credito) VALUES ('Elisa Prado',  'VISITANTE', 'elisa.prado@exemplo.com',   0.00);
INSERT INTO cliente (nome, tipo, email, saldo_credito) VALUES ('Fábio Nunes',  'ALUNO',     'fabio.nunes@exemplo.com',  50.00);

-- ---------------------------------------------------------------------
-- Produtos (ids 1 a 12)  colunas: categoria, nome, preço, estoque, mínimo, ativo
-- Estoque baixo (<= mínimo) de propósito: Pão de queijo, Suco de laranja, Hambúrguer
-- O produto 12 está inativo (usado para testar erro de produto inativo)
-- ---------------------------------------------------------------------
INSERT INTO produto (id_categoria, nome, preco_venda, qtd_estoque, estoque_minimo, ativo) VALUES (1, 'Coxinha',               6.00, 20,  5, 'S');
INSERT INTO produto (id_categoria, nome, preco_venda, qtd_estoque, estoque_minimo, ativo) VALUES (1, 'Pão de queijo',         4.50,  3,  5, 'S');
INSERT INTO produto (id_categoria, nome, preco_venda, qtd_estoque, estoque_minimo, ativo) VALUES (1, 'Empada de frango',      5.50, 15,  5, 'S');
INSERT INTO produto (id_categoria, nome, preco_venda, qtd_estoque, estoque_minimo, ativo) VALUES (2, 'Refrigerante lata',     5.00, 24, 10, 'S');
INSERT INTO produto (id_categoria, nome, preco_venda, qtd_estoque, estoque_minimo, ativo) VALUES (2, 'Suco de laranja 300ml', 4.50,  2,  6, 'S');
INSERT INTO produto (id_categoria, nome, preco_venda, qtd_estoque, estoque_minimo, ativo) VALUES (2, 'Água mineral 500ml',    3.00, 30, 10, 'S');
INSERT INTO produto (id_categoria, nome, preco_venda, qtd_estoque, estoque_minimo, ativo) VALUES (3, 'Brigadeiro',            3.50, 16,  5, 'S');
INSERT INTO produto (id_categoria, nome, preco_venda, qtd_estoque, estoque_minimo, ativo) VALUES (3, 'Barra de chocolate',    6.50, 10,  5, 'S');
INSERT INTO produto (id_categoria, nome, preco_venda, qtd_estoque, estoque_minimo, ativo) VALUES (4, 'Misto quente',          8.00,  8,  5, 'S');
INSERT INTO produto (id_categoria, nome, preco_venda, qtd_estoque, estoque_minimo, ativo) VALUES (4, 'Hambúrguer simples',   12.00,  4,  5, 'S');
INSERT INTO produto (id_categoria, nome, preco_venda, qtd_estoque, estoque_minimo, ativo) VALUES (3, 'Bolo no pote',          7.00, 12,  5, 'S');
INSERT INTO produto (id_categoria, nome, preco_venda, qtd_estoque, estoque_minimo, ativo) VALUES (2, 'Suco de uva 300ml',     4.50,  0,  5, 'N');

-- ---------------------------------------------------------------------
-- Pedidos históricos (ids 1 a 4), já pagos
-- ---------------------------------------------------------------------
INSERT INTO pedido (id_cliente, id_funcionario, data_pedido, forma_pagamento, status, valor_total)
VALUES (1, 1, SYSDATE - 9, 'DINHEIRO', 'PAGO', 17.00);
INSERT INTO pedido (id_cliente, id_funcionario, data_pedido, forma_pagamento, status, valor_total)
VALUES (2, 1, SYSDATE - 7, 'PIX',      'PAGO', 18.00);
INSERT INTO pedido (id_cliente, id_funcionario, data_pedido, forma_pagamento, status, valor_total)
VALUES (3, 2, SYSDATE - 5, 'CREDITO',  'PAGO', 11.00);
INSERT INTO pedido (id_cliente, id_funcionario, data_pedido, forma_pagamento, status, valor_total)
VALUES (1, 2, SYSDATE - 2, 'PIX',      'PAGO', 14.00);

-- Itens: (pedido, produto, quantidade, preço no momento da venda)
INSERT INTO item_pedido (id_pedido, id_produto, quantidade, preco_unitario) VALUES (1, 1, 2, 6.00);  -- 2 coxinhas
INSERT INTO item_pedido (id_pedido, id_produto, quantidade, preco_unitario) VALUES (1, 4, 1, 5.00);  -- 1 refrigerante
INSERT INTO item_pedido (id_pedido, id_produto, quantidade, preco_unitario) VALUES (2, 2, 3, 4.50);  -- 3 pães de queijo
INSERT INTO item_pedido (id_pedido, id_produto, quantidade, preco_unitario) VALUES (2, 5, 1, 4.50);  -- 1 suco de laranja
INSERT INTO item_pedido (id_pedido, id_produto, quantidade, preco_unitario) VALUES (3, 9, 1, 8.00);  -- 1 misto quente
INSERT INTO item_pedido (id_pedido, id_produto, quantidade, preco_unitario) VALUES (3, 6, 1, 3.00);  -- 1 água
INSERT INTO item_pedido (id_pedido, id_produto, quantidade, preco_unitario) VALUES (4, 7, 4, 3.50);  -- 4 brigadeiros

-- ---------------------------------------------------------------------
-- Movimentos de estoque: entradas (compras) e saídas (as vendas acima)
-- ---------------------------------------------------------------------
-- Entradas (produto, fornecedor, quantidade)
INSERT INTO movimento_estoque (id_produto, id_fornecedor, tipo, quantidade, data_movimento) VALUES ( 1, 1, 'ENTRADA', 22, SYSDATE - 30);
INSERT INTO movimento_estoque (id_produto, id_fornecedor, tipo, quantidade, data_movimento) VALUES ( 2, 1, 'ENTRADA',  6, SYSDATE - 30);
INSERT INTO movimento_estoque (id_produto, id_fornecedor, tipo, quantidade, data_movimento) VALUES ( 3, 1, 'ENTRADA', 15, SYSDATE - 30);
INSERT INTO movimento_estoque (id_produto, id_fornecedor, tipo, quantidade, data_movimento) VALUES ( 4, 2, 'ENTRADA', 25, SYSDATE - 30);
INSERT INTO movimento_estoque (id_produto, id_fornecedor, tipo, quantidade, data_movimento) VALUES ( 5, 2, 'ENTRADA',  3, SYSDATE - 30);
INSERT INTO movimento_estoque (id_produto, id_fornecedor, tipo, quantidade, data_movimento) VALUES ( 6, 2, 'ENTRADA', 31, SYSDATE - 30);
INSERT INTO movimento_estoque (id_produto, id_fornecedor, tipo, quantidade, data_movimento) VALUES ( 7, 3, 'ENTRADA', 20, SYSDATE - 30);
INSERT INTO movimento_estoque (id_produto, id_fornecedor, tipo, quantidade, data_movimento) VALUES ( 8, 3, 'ENTRADA', 10, SYSDATE - 30);
INSERT INTO movimento_estoque (id_produto, id_fornecedor, tipo, quantidade, data_movimento) VALUES ( 9, 1, 'ENTRADA',  9, SYSDATE - 30);
INSERT INTO movimento_estoque (id_produto, id_fornecedor, tipo, quantidade, data_movimento) VALUES (10, 1, 'ENTRADA',  4, SYSDATE - 30);
INSERT INTO movimento_estoque (id_produto, id_fornecedor, tipo, quantidade, data_movimento) VALUES (11, 3, 'ENTRADA', 12, SYSDATE - 30);

-- Saídas (produto, quantidade) - uma para cada item dos pedidos 1 a 4
INSERT INTO movimento_estoque (id_produto, tipo, quantidade, data_movimento) VALUES (1, 'SAIDA', 2, SYSDATE - 9);
INSERT INTO movimento_estoque (id_produto, tipo, quantidade, data_movimento) VALUES (4, 'SAIDA', 1, SYSDATE - 9);
INSERT INTO movimento_estoque (id_produto, tipo, quantidade, data_movimento) VALUES (2, 'SAIDA', 3, SYSDATE - 7);
INSERT INTO movimento_estoque (id_produto, tipo, quantidade, data_movimento) VALUES (5, 'SAIDA', 1, SYSDATE - 7);
INSERT INTO movimento_estoque (id_produto, tipo, quantidade, data_movimento) VALUES (9, 'SAIDA', 1, SYSDATE - 5);
INSERT INTO movimento_estoque (id_produto, tipo, quantidade, data_movimento) VALUES (6, 'SAIDA', 1, SYSDATE - 5);
INSERT INTO movimento_estoque (id_produto, tipo, quantidade, data_movimento) VALUES (7, 'SAIDA', 4, SYSDATE - 2);

COMMIT;

-- ---------------------------------------------------------------------
-- Conferência rápida (esperado: 4 / 3 / 3 / 6 / 12 / 4 / 7 / 18)
-- ---------------------------------------------------------------------
SELECT 'categoria' AS tabela, COUNT(*) AS linhas FROM categoria
UNION ALL SELECT 'fornecedor',        COUNT(*) FROM fornecedor
UNION ALL SELECT 'funcionario',       COUNT(*) FROM funcionario
UNION ALL SELECT 'cliente',           COUNT(*) FROM cliente
UNION ALL SELECT 'produto',           COUNT(*) FROM produto
UNION ALL SELECT 'pedido',            COUNT(*) FROM pedido
UNION ALL SELECT 'item_pedido',       COUNT(*) FROM item_pedido
UNION ALL SELECT 'movimento_estoque', COUNT(*) FROM movimento_estoque;
