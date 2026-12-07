-- =====================================================================
-- Projeto: CantinaFácil - Controle de estoque e vendas de cantina escolar
-- Disciplina: Banco de Dados 2 (ARQDBA2) - TSI
-- Script: 07 - Segurança (papéis e usuários com privilégios mínimos)
--
-- Princípio do menor privilégio:
--   * As procedures rodam com os direitos do DONO do esquema (padrão do Oracle,
--     "definer's rights"). Por isso quem registra venda NÃO precisa de INSERT,
--     UPDATE ou DELETE nas tabelas: só de EXECUTE na procedure.
--   * ROLE_ATENDENTE: vende e consulta. ROLE_GESTOR: faz tudo do atendente
--     e ainda repõe estoque. Nenhum dos dois altera tabelas diretamente
--     nem apaga objetos.
--
-- ATENÇÃO: criar usuário e papel exige privilégios de administrador
-- (CREATE USER / CREATE ROLE). Se o esquema da equipe não tiver, execute em
-- um banco local (veja o README) ou apresente este script como proposta
-- de segurança e mostre as GRANTs aplicadas ao seu usuário.
-- Senhas são digitadas na execução e NÃO ficam no arquivo nem no Git.
-- =====================================================================
SET DEFINE ON
SET VERIFY OFF

ACCEPT dono            CHAR PROMPT 'Esquema dono das tabelas (ex.: CANTINA): '
ACCEPT senha_atendente CHAR PROMPT 'Senha para CANTINA_ATENDENTE: ' HIDE
ACCEPT senha_gestor    CHAR PROMPT 'Senha para CANTINA_GESTOR: '    HIDE

-- ---------------------------------------------------------------------
-- 1. Limpeza (reexecutável): ignora "usuário/papel não existe"
-- ---------------------------------------------------------------------
BEGIN
  FOR u IN (SELECT column_value AS nome
            FROM TABLE(sys.odcivarchar2list('CANTINA_ATENDENTE','CANTINA_GESTOR')))
  LOOP
    BEGIN
      EXECUTE IMMEDIATE 'DROP USER ' || u.nome || ' CASCADE';
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE != -1918 THEN RAISE; END IF;   -- ORA-01918: usuário não existe
    END;
  END LOOP;

  FOR r IN (SELECT column_value AS nome
            FROM TABLE(sys.odcivarchar2list('ROLE_ATENDENTE','ROLE_GESTOR')))
  LOOP
    BEGIN
      EXECUTE IMMEDIATE 'DROP ROLE ' || r.nome;
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE != -1919 THEN RAISE; END IF;   -- ORA-01919: papel não existe
    END;
  END LOOP;
END;
/

-- ---------------------------------------------------------------------
-- 2. Papéis
-- ---------------------------------------------------------------------
CREATE ROLE role_atendente;
CREATE ROLE role_gestor;

-- Atendente: registra vendas e consulta o necessário para atender
GRANT EXECUTE ON &dono..proc_registrar_venda  TO role_atendente;
GRANT EXECUTE ON &dono..fn_total_pedido       TO role_atendente;
GRANT SELECT  ON &dono..produto               TO role_atendente;
GRANT SELECT  ON &dono..categoria             TO role_atendente;
GRANT SELECT  ON &dono..cliente               TO role_atendente;
GRANT SELECT  ON &dono..v_estoque_alerta      TO role_atendente;

-- Gestor: tudo do atendente + reposição, relatórios e consulta de fornecedores
GRANT role_atendente TO role_gestor;
GRANT EXECUTE ON &dono..proc_repor_estoque          TO role_gestor;
GRANT EXECUTE ON &dono..fn_produtos_abaixo_minimo   TO role_gestor;
GRANT SELECT  ON &dono..v_vendas_resumo             TO role_gestor;
GRANT SELECT  ON &dono..fornecedor                  TO role_gestor;
GRANT SELECT  ON &dono..movimento_estoque           TO role_gestor;
GRANT SELECT  ON &dono..pedido                      TO role_gestor;
GRANT SELECT  ON &dono..item_pedido                 TO role_gestor;
GRANT SELECT  ON &dono..funcionario                 TO role_gestor;

-- ---------------------------------------------------------------------
-- 3. Usuários (apenas conexão + o papel correspondente)
-- ---------------------------------------------------------------------
CREATE USER cantina_atendente IDENTIFIED BY "&senha_atendente";
GRANT CREATE SESSION, role_atendente TO cantina_atendente;

CREATE USER cantina_gestor IDENTIFIED BY "&senha_gestor";
GRANT CREATE SESSION, role_gestor TO cantina_gestor;

-- ---------------------------------------------------------------------
-- 4. Como demonstrar (conectado como CANTINA_ATENDENTE)
--    Cada linha mostra o que deve acontecer:
--
--    ALTER SESSION SET CURRENT_SCHEMA = <dono>;      -- facilita o acesso
--    SELECT * FROM produto;                          -- OK (tem SELECT)
--    DELETE FROM produto;                            -- ORA-01031/00942: sem privilégio
--    DROP TABLE produto;                             -- ORA-01031: sem privilégio
--    EXEC proc_repor_estoque(...);                   -- ORA-00942/06550: só o gestor
--    -- registrar venda (OK): usar o bloco anônimo do 04_testes, T2.
-- ---------------------------------------------------------------------

-- Conferência: privilégios concedidos aos papéis
SELECT grantee AS papel, table_name AS objeto, privilege
FROM dba_tab_privs
WHERE grantee IN ('ROLE_ATENDENTE', 'ROLE_GESTOR')
ORDER BY grantee, table_name;
