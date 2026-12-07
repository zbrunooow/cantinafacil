-- =====================================================================
-- Projeto: CantinaFácil - Controle de estoque e vendas de cantina escolar
-- Disciplina: Banco de Dados 2 (ARQDBA2) - TSI
-- Script: 06 - Trigger de DML (item desejável)
-- Ordem: após 01, 02, 03 e 05. Rode o 04_testes ANTES deste, para que os
-- alertas deste script não apareçam na listagem de LOG_ERRO do 04.
--
-- TRG_PRODUTO_ESTOQUE_BAIXO
-- Dispara depois de cada UPDATE de produto.qtd_estoque. Quando o estoque
-- CRUZA o mínimo (estava acima e passou a ficar igual ou abaixo), grava um
-- alerta em LOG_ERRO com origem 'ALERTA_ESTOQUE'.
-- Decisão: o INSERT é feito direto (não via PROC_LOG_ERRO, que é autônoma),
-- para que o alerta participe da mesma transação da venda. Se a venda sofrer
-- ROLLBACK, o alerta também some, e o estoque volta ao valor anterior.
-- A cláusula WHEN evita alertas repetidos enquanto o estoque já estava baixo.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

CREATE OR REPLACE TRIGGER trg_produto_estoque_baixo
AFTER UPDATE OF qtd_estoque ON produto
FOR EACH ROW
WHEN (NEW.qtd_estoque <= NEW.estoque_minimo AND OLD.qtd_estoque > OLD.estoque_minimo)
BEGIN
  INSERT INTO log_erro (origem, mensagem)
  VALUES ('ALERTA_ESTOQUE',
          'Produto "' || :NEW.nome || '" atingiu o estoque mínimo ('
          || :NEW.qtd_estoque || ' unidades; mínimo ' || :NEW.estoque_minimo || ').');
END trg_produto_estoque_baixo;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- Demonstração (dados iniciais do 02):
-- Barra de chocolate (id 8) tem estoque 10 e mínimo 5.
-- Vender 6 unidades leva o estoque a 4 => deve gerar 1 alerta.
-- ---------------------------------------------------------------------
PROMPT
PROMPT ===== Demo do trigger: venda de 6 barras de chocolate =====
DECLARE
  v_id    pedido.id_pedido%TYPE;
  v_total pedido.valor_total%TYPE;
BEGIN
  proc_registrar_venda(6, 1, 'PIX',
                       sys.odcinumberlist(8), sys.odcinumberlist(6),
                       v_id, v_total);
  DBMS_OUTPUT.PUT_LINE('Venda ' || v_id || ' registrada. Total: ' || v_total);
END;
/

SELECT id_log, origem, mensagem
FROM log_erro
WHERE origem = 'ALERTA_ESTOQUE'
ORDER BY id_log;
