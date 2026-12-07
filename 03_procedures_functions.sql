-- =====================================================================
-- Projeto: CantinaFácil - Controle de estoque e vendas de cantina escolar
-- Disciplina: Banco de Dados 2 (ARQDBA2) - TSI
-- Script: 03 - PL/SQL (procedures e functions)
-- Reexecutável: usa CREATE OR REPLACE.
-- Ordem de execução: 01_ddl -> 02_dml -> 03 (este) -> 04_testes
--
-- Códigos de erro de negócio (RAISE_APPLICATION_ERROR):
--   -20001 estoque insuficiente         -20002 saldo de crédito insuficiente
--   -20003 cliente não encontrado       -20004 funcionário não encontrado
--   -20005 lista de itens inválida      -20006 produto repetido na venda
--   -20007 produto não encontrado       -20008 produto inativo
--   -20009 quantidade inválida          -20010 quantidade de reposição inválida
--   -20011 produto não encontrado (reposição)
--   -20012 fornecedor não encontrado    -20020 pedido não encontrado
-- =====================================================================

-- ---------------------------------------------------------------------
-- PROC_LOG_ERRO
-- Grava uma linha em LOG_ERRO. Usa transação autônoma para que o registro
-- do erro NÃO seja desfeito pelo ROLLBACK da procedure que falhou.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE proc_log_erro (
  p_origem   IN log_erro.origem%TYPE,
  p_mensagem IN VARCHAR2
) IS
  PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
  INSERT INTO log_erro (origem, mensagem)
  VALUES (p_origem, SUBSTR(p_mensagem, 1, 500));
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;  -- o log nunca deve derrubar a operação principal
END proc_log_erro;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- FN_TOTAL_PEDIDO
-- Retorna a soma (quantidade x preço unitário) dos itens de um pedido.
-- Erros: -20020 se o pedido não existe (captura NO_DATA_FOUND).
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_total_pedido (
  p_id_pedido IN pedido.id_pedido%TYPE
) RETURN NUMBER IS
  v_id    pedido.id_pedido%TYPE;
  v_total NUMBER(10,2) := 0;
BEGIN
  -- confirma que o pedido existe
  SELECT id_pedido INTO v_id
  FROM pedido
  WHERE id_pedido = p_id_pedido;

  FOR r IN (SELECT quantidade, preco_unitario
            FROM item_pedido
            WHERE id_pedido = p_id_pedido)
  LOOP
    v_total := v_total + r.quantidade * r.preco_unitario;
  END LOOP;

  RETURN v_total;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20020, 'Pedido ' || p_id_pedido || ' não encontrado.');
END fn_total_pedido;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- FN_PRODUTOS_ABAIXO_MINIMO
-- Conta os produtos ATIVOS com qtd_estoque <= estoque_minimo, opcionalmente
-- filtrando por categoria. Lista cada um via DBMS_OUTPUT (útil na demonstração).
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_produtos_abaixo_minimo (
  p_id_categoria IN categoria.id_categoria%TYPE DEFAULT NULL
) RETURN NUMBER IS
  v_qtd NUMBER := 0;

  CURSOR c_baixo IS
    SELECT nome, qtd_estoque, estoque_minimo
    FROM produto
    WHERE ativo = 'S'
      AND qtd_estoque <= estoque_minimo
      AND (p_id_categoria IS NULL OR id_categoria = p_id_categoria)
    ORDER BY nome;
BEGIN
  FOR r IN c_baixo LOOP
    v_qtd := v_qtd + 1;
    DBMS_OUTPUT.PUT_LINE('   - ' || r.nome || ': estoque ' || r.qtd_estoque
                         || ' (mínimo ' || r.estoque_minimo || ')');
  END LOOP;

  RETURN v_qtd;
END fn_produtos_abaixo_minimo;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- PROC_REPOR_ESTOQUE
-- Registra a entrada de mercadoria de um fornecedor:
--   atualiza produto.qtd_estoque e grava movimento ENTRADA.
-- Parâmetros: IN produto, fornecedor, quantidade | OUT novo estoque.
-- Transação: COMMIT no sucesso; ROLLBACK + log + RAISE em qualquer erro.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE proc_repor_estoque (
  p_id_produto    IN  produto.id_produto%TYPE,
  p_id_fornecedor IN  fornecedor.id_fornecedor%TYPE,
  p_quantidade    IN  NUMBER,
  p_novo_estoque  OUT produto.qtd_estoque%TYPE
) IS
  v_qtd_atual produto.qtd_estoque%TYPE;
  v_id_forn   fornecedor.id_fornecedor%TYPE;
BEGIN
  IF p_quantidade IS NULL OR p_quantidade <= 0 THEN
    RAISE_APPLICATION_ERROR(-20010, 'A quantidade de reposição deve ser maior que zero.');
  END IF;

  -- produto existe? (FOR UPDATE bloqueia a linha contra vendas simultâneas)
  BEGIN
    SELECT qtd_estoque INTO v_qtd_atual
    FROM produto
    WHERE id_produto = p_id_produto
    FOR UPDATE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20011, 'Produto ' || p_id_produto || ' não encontrado.');
  END;

  -- fornecedor existe?
  BEGIN
    SELECT id_fornecedor INTO v_id_forn
    FROM fornecedor
    WHERE id_fornecedor = p_id_fornecedor;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20012, 'Fornecedor ' || p_id_fornecedor || ' não encontrado.');
  END;

  UPDATE produto
  SET qtd_estoque = qtd_estoque + p_quantidade
  WHERE id_produto = p_id_produto
  RETURNING qtd_estoque INTO p_novo_estoque;

  INSERT INTO movimento_estoque (id_produto, id_fornecedor, tipo, quantidade)
  VALUES (p_id_produto, p_id_fornecedor, 'ENTRADA', p_quantidade);

  COMMIT;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    p_novo_estoque := NULL;
    proc_log_erro('PROC_REPOR_ESTOQUE', SQLERRM);
    RAISE;  -- devolve o erro original para quem chamou
END proc_repor_estoque;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- PROC_REGISTRAR_VENDA
-- Regra de negócio principal. Em uma única transação:
--   1. valida cliente, funcionário e listas de itens;
--   2. cria o pedido;
--   3. para cada item (FOR loop): valida produto/estoque, baixa o estoque,
--      grava item_pedido (com o preço do momento) e movimento SAIDA;
--   4. calcula o total (fn_total_pedido);
--   5. se pagamento = CREDITO, desconta do saldo do cliente;
--   6. marca o pedido como PAGO e dá COMMIT.
-- Qualquer falha => ROLLBACK de tudo (nenhuma venda "pela metade").
-- Parâmetros: IN cliente, funcionário, forma de pagamento, produtos e
-- quantidades (listas paralelas) | OUT id do pedido e valor total.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE proc_registrar_venda (
  p_id_cliente      IN  cliente.id_cliente%TYPE,
  p_id_funcionario  IN  funcionario.id_funcionario%TYPE,
  p_forma_pagamento IN  pedido.forma_pagamento%TYPE,
  p_produtos        IN  sys.odcinumberlist,
  p_quantidades     IN  sys.odcinumberlist,
  p_id_pedido       OUT pedido.id_pedido%TYPE,
  p_valor_total     OUT pedido.valor_total%TYPE
) IS
  -- exceções definidas pelo usuário
  e_estoque_insuficiente EXCEPTION;
  e_saldo_insuficiente   EXCEPTION;

  v_saldo     cliente.saldo_credito%TYPE;
  v_id_func   funcionario.id_funcionario%TYPE;
  v_nome_prod produto.nome%TYPE;
  v_preco     produto.preco_venda%TYPE;
  v_estoque   produto.qtd_estoque%TYPE;
  v_ativo     produto.ativo%TYPE;
BEGIN
  -- 1. valida as listas de itens
  IF p_produtos IS NULL OR p_quantidades IS NULL
     OR p_produtos.COUNT = 0
     OR p_produtos.COUNT <> p_quantidades.COUNT THEN
    RAISE_APPLICATION_ERROR(-20005,
      'Informe ao menos um item, com a mesma quantidade de produtos e de quantidades.');
  END IF;

  -- cliente (FOR UPDATE: evita dois descontos de saldo ao mesmo tempo)
  BEGIN
    SELECT saldo_credito INTO v_saldo
    FROM cliente
    WHERE id_cliente = p_id_cliente
    FOR UPDATE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003, 'Cliente ' || p_id_cliente || ' não encontrado.');
  END;

  -- funcionário
  BEGIN
    SELECT id_funcionario INTO v_id_func
    FROM funcionario
    WHERE id_funcionario = p_id_funcionario;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20004, 'Funcionário ' || p_id_funcionario || ' não encontrado.');
  END;

  -- 2. cria o pedido
  INSERT INTO pedido (id_cliente, id_funcionario, forma_pagamento)
  VALUES (p_id_cliente, p_id_funcionario, p_forma_pagamento)
  RETURNING id_pedido INTO p_id_pedido;

  -- 3. processa cada item
  FOR i IN 1 .. p_produtos.COUNT LOOP
    BEGIN
      SELECT nome, preco_venda, qtd_estoque, ativo
        INTO v_nome_prod, v_preco, v_estoque, v_ativo
      FROM produto
      WHERE id_produto = p_produtos(i)
      FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20007, 'Produto ' || p_produtos(i) || ' não encontrado.');
    END;

    IF v_ativo = 'N' THEN
      RAISE_APPLICATION_ERROR(-20008, 'O produto "' || v_nome_prod || '" está inativo.');
    END IF;

    IF p_quantidades(i) IS NULL OR p_quantidades(i) <= 0 THEN
      RAISE_APPLICATION_ERROR(-20009, 'Quantidade inválida para o produto "' || v_nome_prod || '".');
    END IF;

    IF v_estoque < p_quantidades(i) THEN
      RAISE e_estoque_insuficiente;
    END IF;

    UPDATE produto
    SET qtd_estoque = qtd_estoque - p_quantidades(i)
    WHERE id_produto = p_produtos(i);

    INSERT INTO item_pedido (id_pedido, id_produto, quantidade, preco_unitario)
    VALUES (p_id_pedido, p_produtos(i), p_quantidades(i), v_preco);

    INSERT INTO movimento_estoque (id_produto, tipo, quantidade)
    VALUES (p_produtos(i), 'SAIDA', p_quantidades(i));
  END LOOP;

  -- 4. total do pedido
  p_valor_total := fn_total_pedido(p_id_pedido);

  -- 5. pagamento com crédito pré-pago
  IF p_forma_pagamento = 'CREDITO' THEN
    IF v_saldo < p_valor_total THEN
      RAISE e_saldo_insuficiente;
    END IF;

    UPDATE cliente
    SET saldo_credito = saldo_credito - p_valor_total
    WHERE id_cliente = p_id_cliente;
  END IF;

  -- 6. fecha o pedido
  UPDATE pedido
  SET valor_total = p_valor_total,
      status      = 'PAGO'
  WHERE id_pedido = p_id_pedido;

  COMMIT;
EXCEPTION
  WHEN e_estoque_insuficiente THEN
    ROLLBACK;
    p_id_pedido   := NULL;
    p_valor_total := NULL;
    proc_log_erro('PROC_REGISTRAR_VENDA',
                  'Estoque insuficiente: ' || v_nome_prod || ' (disponível ' || v_estoque || ')');
    RAISE_APPLICATION_ERROR(-20001,
      'Estoque insuficiente para "' || v_nome_prod || '" (disponível: ' || v_estoque || ').');

  WHEN e_saldo_insuficiente THEN
    ROLLBACK;
    p_id_pedido   := NULL;
    p_valor_total := NULL;
    proc_log_erro('PROC_REGISTRAR_VENDA',
                  'Saldo insuficiente do cliente ' || p_id_cliente);
    RAISE_APPLICATION_ERROR(-20002,
      'Saldo de crédito insuficiente (saldo: ' || v_saldo || ').');

  WHEN DUP_VAL_ON_INDEX THEN
    -- mesmo produto informado duas vezes: viola a PK de item_pedido
    ROLLBACK;
    p_id_pedido   := NULL;
    p_valor_total := NULL;
    proc_log_erro('PROC_REGISTRAR_VENDA', 'Produto repetido na mesma venda.');
    RAISE_APPLICATION_ERROR(-20006, 'O mesmo produto aparece mais de uma vez na venda.');

  WHEN OTHERS THEN
    -- cobre também os erros -20003/-20004/-20005/-20007/-20008/-20009 acima
    -- e violações de CHECK/FK (ex.: forma de pagamento inválida)
    ROLLBACK;
    p_id_pedido   := NULL;
    p_valor_total := NULL;
    proc_log_erro('PROC_REGISTRAR_VENDA', SQLERRM);
    RAISE;  -- devolve o erro original
END proc_registrar_venda;
/
SHOW ERRORS
