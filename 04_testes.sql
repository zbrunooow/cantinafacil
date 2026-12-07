-- =====================================================================
-- Projeto: CantinaFácil - Controle de estoque e vendas de cantina escolar
-- Disciplina: Banco de Dados 2 (ARQDBA2) - TSI
-- Script: 04 - Testes das procedures e functions
-- Ordem: rodar após 01_ddl, 02_dml e 03_procedures_functions.
-- Rodar como SCRIPT (F5 no SQL Developer), com a saída DBMS_OUTPUT visível.
-- Cada teste imprime [OK] se o resultado foi o esperado e [FALHOU] se não.
-- Reexecutar: rode 01 e 02 de novo antes, para voltar aos dados iniciais.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT ===== T1: FN_PRODUTOS_ABAIXO_MINIMO (esperado: 3 produtos) =====
DECLARE
  v_qtd NUMBER;
BEGIN
  v_qtd := fn_produtos_abaixo_minimo;
  IF v_qtd = 3 THEN
    DBMS_OUTPUT.PUT_LINE('[OK] 3 produtos abaixo do mínimo.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('[FALHOU] esperado 3, obtido ' || v_qtd);
  END IF;
END;
/

PROMPT
PROMPT ===== T2: venda com CREDITO (Ana, 2 coxinhas + 1 refrigerante = 17,00) =====
DECLARE
  v_id    pedido.id_pedido%TYPE;
  v_total pedido.valor_total%TYPE;
  v_saldo cliente.saldo_credito%TYPE;
  v_est   produto.qtd_estoque%TYPE;
BEGIN
  proc_registrar_venda(1, 1, 'CREDITO',
                       sys.odcinumberlist(1, 4),
                       sys.odcinumberlist(2, 1),
                       v_id, v_total);

  SELECT saldo_credito INTO v_saldo FROM cliente WHERE id_cliente = 1;
  SELECT qtd_estoque   INTO v_est   FROM produto WHERE id_produto = 1;

  DBMS_OUTPUT.PUT_LINE('Pedido ' || v_id || ' | total ' || v_total
                       || ' | saldo da Ana ' || v_saldo || ' | estoque de coxinha ' || v_est);

  IF v_total = 17 AND v_saldo = 8 AND v_est = 18 AND fn_total_pedido(v_id) = 17 THEN
    DBMS_OUTPUT.PUT_LINE('[OK] venda registrada, saldo e estoque atualizados.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('[FALHOU] valores diferentes do esperado (17 / 8 / 18).');
  END IF;
END;
/

PROMPT
PROMPT ===== T3: estoque insuficiente (10 hambúrgueres; há 4) -> erro -20001 =====
DECLARE
  v_id    pedido.id_pedido%TYPE;
  v_total pedido.valor_total%TYPE;
  v_est   produto.qtd_estoque%TYPE;
BEGIN
  proc_registrar_venda(2, 1, 'DINHEIRO',
                       sys.odcinumberlist(10), sys.odcinumberlist(10),
                       v_id, v_total);
  DBMS_OUTPUT.PUT_LINE('[FALHOU] a venda deveria ter sido recusada.');
EXCEPTION
  WHEN OTHERS THEN
    SELECT qtd_estoque INTO v_est FROM produto WHERE id_produto = 10;
    IF SQLCODE = -20001 AND v_est = 4 THEN
      DBMS_OUTPUT.PUT_LINE('[OK] ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE('     estoque continua 4 (ROLLBACK funcionou).');
    ELSE
      DBMS_OUTPUT.PUT_LINE('[FALHOU] erro ' || SQLCODE || ' | estoque ' || v_est);
    END IF;
END;
/

PROMPT
PROMPT ===== T4: saldo insuficiente (Bruno tem 0,00; água custa 3,00) -> -20002 =====
DECLARE
  v_id    pedido.id_pedido%TYPE;
  v_total pedido.valor_total%TYPE;
  v_est   produto.qtd_estoque%TYPE;
BEGIN
  proc_registrar_venda(2, 1, 'CREDITO',
                       sys.odcinumberlist(6), sys.odcinumberlist(1),
                       v_id, v_total);
  DBMS_OUTPUT.PUT_LINE('[FALHOU] a venda deveria ter sido recusada.');
EXCEPTION
  WHEN OTHERS THEN
    SELECT qtd_estoque INTO v_est FROM produto WHERE id_produto = 6;
    IF SQLCODE = -20002 AND v_est = 30 THEN
      DBMS_OUTPUT.PUT_LINE('[OK] ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE('     estoque da água continua 30 (ROLLBACK funcionou).');
    ELSE
      DBMS_OUTPUT.PUT_LINE('[FALHOU] erro ' || SQLCODE || ' | estoque ' || v_est);
    END IF;
END;
/

PROMPT
PROMPT ===== T5: cliente inexistente (id 999) -> -20003 =====
DECLARE
  v_id    pedido.id_pedido%TYPE;
  v_total pedido.valor_total%TYPE;
BEGIN
  proc_registrar_venda(999, 1, 'PIX',
                       sys.odcinumberlist(1), sys.odcinumberlist(1),
                       v_id, v_total);
  DBMS_OUTPUT.PUT_LINE('[FALHOU] a venda deveria ter sido recusada.');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20003 THEN
      DBMS_OUTPUT.PUT_LINE('[OK] ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('[FALHOU] erro inesperado ' || SQLCODE);
    END IF;
END;
/

PROMPT
PROMPT ===== T6: produto repetido na mesma venda (DUP_VAL_ON_INDEX) -> -20006 =====
DECLARE
  v_id    pedido.id_pedido%TYPE;
  v_total pedido.valor_total%TYPE;
BEGIN
  proc_registrar_venda(4, 1, 'PIX',
                       sys.odcinumberlist(3, 3), sys.odcinumberlist(1, 1),
                       v_id, v_total);
  DBMS_OUTPUT.PUT_LINE('[FALHOU] a venda deveria ter sido recusada.');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20006 THEN
      DBMS_OUTPUT.PUT_LINE('[OK] ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('[FALHOU] erro inesperado ' || SQLCODE);
    END IF;
END;
/

PROMPT
PROMPT ===== T7: produto inativo (suco de uva, id 12) -> -20008 =====
DECLARE
  v_id    pedido.id_pedido%TYPE;
  v_total pedido.valor_total%TYPE;
BEGIN
  proc_registrar_venda(4, 1, 'PIX',
                       sys.odcinumberlist(12), sys.odcinumberlist(1),
                       v_id, v_total);
  DBMS_OUTPUT.PUT_LINE('[FALHOU] a venda deveria ter sido recusada.');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20008 THEN
      DBMS_OUTPUT.PUT_LINE('[OK] ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('[FALHOU] erro inesperado ' || SQLCODE);
    END IF;
END;
/

PROMPT
PROMPT ===== T8: PROC_REPOR_ESTOQUE (pão de queijo: 3 + 20 = 23) =====
DECLARE
  v_novo produto.qtd_estoque%TYPE;
BEGIN
  proc_repor_estoque(2, 1, 20, v_novo);
  IF v_novo = 23 THEN
    DBMS_OUTPUT.PUT_LINE('[OK] novo estoque do pão de queijo: ' || v_novo);
  ELSE
    DBMS_OUTPUT.PUT_LINE('[FALHOU] esperado 23, obtido ' || v_novo);
  END IF;
END;
/

PROMPT
PROMPT ===== T9: reposição com quantidade inválida (0) -> -20010 =====
DECLARE
  v_novo produto.qtd_estoque%TYPE;
BEGIN
  proc_repor_estoque(2, 1, 0, v_novo);
  DBMS_OUTPUT.PUT_LINE('[FALHOU] a reposição deveria ter sido recusada.');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20010 THEN
      DBMS_OUTPUT.PUT_LINE('[OK] ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('[FALHOU] erro inesperado ' || SQLCODE);
    END IF;
END;
/

PROMPT
PROMPT ===== T10: reposição com fornecedor inexistente (id 99) -> -20012 =====
DECLARE
  v_novo produto.qtd_estoque%TYPE;
BEGIN
  proc_repor_estoque(2, 99, 5, v_novo);
  DBMS_OUTPUT.PUT_LINE('[FALHOU] a reposição deveria ter sido recusada.');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20012 THEN
      DBMS_OUTPUT.PUT_LINE('[OK] ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('[FALHOU] erro inesperado ' || SQLCODE);
    END IF;
END;
/

PROMPT
PROMPT ===== T11: FN_TOTAL_PEDIDO de pedido inexistente (9999) -> -20020 =====
DECLARE
  v_total NUMBER;
BEGIN
  v_total := fn_total_pedido(9999);
  DBMS_OUTPUT.PUT_LINE('[FALHOU] deveria ter dado erro.');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20020 THEN
      DBMS_OUTPUT.PUT_LINE('[OK] ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('[FALHOU] erro inesperado ' || SQLCODE);
    END IF;
END;
/

PROMPT
PROMPT ===== T12: FN_PRODUTOS_ABAIXO_MINIMO após a reposição (esperado: 2) =====
DECLARE
  v_qtd NUMBER;
BEGIN
  v_qtd := fn_produtos_abaixo_minimo;
  IF v_qtd = 2 THEN
    DBMS_OUTPUT.PUT_LINE('[OK] 2 produtos abaixo do mínimo.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('[FALHOU] esperado 2, obtido ' || v_qtd);
  END IF;
END;
/

PROMPT
PROMPT ===== Registro de erros gravado em LOG_ERRO =====
SELECT id_log, origem, SUBSTR(mensagem, 1, 90) AS mensagem
FROM log_erro
ORDER BY id_log;
