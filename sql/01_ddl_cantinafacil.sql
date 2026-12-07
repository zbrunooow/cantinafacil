-- ---------------------------------------------------------------------
-- 1. Limpeza
-- ---------------------------------------------------------------------
BEGIN
  FOR t IN (SELECT column_value AS nome
            FROM TABLE(sys.odcivarchar2list(
              'LOG_ERRO','ITEM_PEDIDO','MOVIMENTO_ESTOQUE','PEDIDO',
              'PRODUTO','CLIENTE','FUNCIONARIO','FORNECEDOR','CATEGORIA')))
  LOOP
    BEGIN
      EXECUTE IMMEDIATE 'DROP TABLE ' || t.nome || ' CASCADE CONSTRAINTS PURGE';
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE != -942 THEN RAISE; END IF;
    END;
  END LOOP;
END;
/

-- ---------------------------------------------------------------------
-- 2. Tabelas de apoio
-- ---------------------------------------------------------------------
CREATE TABLE categoria (
  id_categoria  NUMBER GENERATED ALWAYS AS IDENTITY,
  nome          VARCHAR2(50) NOT NULL,
  CONSTRAINT pk_categoria PRIMARY KEY (id_categoria),
  CONSTRAINT uk_categoria_nome UNIQUE (nome)
);
COMMENT ON TABLE categoria IS 'Agrupa produtos (salgados, bebidas, doces...)';

CREATE TABLE fornecedor (
  id_fornecedor NUMBER GENERATED ALWAYS AS IDENTITY,
  nome          VARCHAR2(100) NOT NULL,
  cnpj          CHAR(14)      NOT NULL,
  telefone      VARCHAR2(20),
  CONSTRAINT pk_fornecedor PRIMARY KEY (id_fornecedor),
  CONSTRAINT uk_fornecedor_cnpj UNIQUE (cnpj)
);
COMMENT ON TABLE fornecedor IS 'Empresas que abastecem a cantina';

CREATE TABLE funcionario (
  id_funcionario NUMBER GENERATED ALWAYS AS IDENTITY,
  nome           VARCHAR2(100) NOT NULL,
  perfil         VARCHAR2(10)  DEFAULT 'ATENDENTE' NOT NULL,
  CONSTRAINT pk_funcionario PRIMARY KEY (id_funcionario),
  CONSTRAINT ck_funcionario_perfil CHECK (perfil IN ('ATENDENTE','GESTOR'))
);
COMMENT ON TABLE funcionario IS 'Quem opera o caixa (ATENDENTE) ou gerencia a cantina (GESTOR)';

CREATE TABLE cliente (
  id_cliente    NUMBER GENERATED ALWAYS AS IDENTITY,
  nome          VARCHAR2(100) NOT NULL,
  tipo          VARCHAR2(10)  DEFAULT 'ALUNO' NOT NULL,
  email         VARCHAR2(120) NOT NULL,
  saldo_credito NUMBER(10,2)  DEFAULT 0 NOT NULL,
  CONSTRAINT pk_cliente PRIMARY KEY (id_cliente),
  CONSTRAINT uk_cliente_email UNIQUE (email),
  CONSTRAINT ck_cliente_tipo CHECK (tipo IN ('ALUNO','SERVIDOR','VISITANTE')),
  CONSTRAINT ck_cliente_saldo CHECK (saldo_credito >= 0)
);
COMMENT ON COLUMN cliente.saldo_credito IS 'Crédito pré-pago; nunca fica negativo';

-- ---------------------------------------------------------------------
-- 3. Produto
-- ---------------------------------------------------------------------
CREATE TABLE produto (
  id_produto     NUMBER GENERATED ALWAYS AS IDENTITY,
  id_categoria   NUMBER        NOT NULL,
  nome           VARCHAR2(100) NOT NULL,
  preco_venda    NUMBER(8,2)   NOT NULL,
  qtd_estoque    NUMBER(8)     DEFAULT 0 NOT NULL,
  estoque_minimo NUMBER(8)     DEFAULT 5 NOT NULL,
  ativo          CHAR(1)       DEFAULT 'S' NOT NULL,
  CONSTRAINT pk_produto PRIMARY KEY (id_produto),
  CONSTRAINT fk_produto_categoria FOREIGN KEY (id_categoria) REFERENCES categoria (id_categoria),
  CONSTRAINT uk_produto_nome UNIQUE (nome),
  CONSTRAINT ck_produto_preco CHECK (preco_venda > 0),
  CONSTRAINT ck_produto_estoque CHECK (qtd_estoque >= 0),
  CONSTRAINT ck_produto_minimo CHECK (estoque_minimo >= 0),
  CONSTRAINT ck_produto_ativo CHECK (ativo IN ('S','N'))
);

-- ---------------------------------------------------------------------
-- 4. Vendas
-- ---------------------------------------------------------------------
CREATE TABLE pedido (
  id_pedido       NUMBER GENERATED ALWAYS AS IDENTITY,
  id_cliente      NUMBER       NOT NULL,
  id_funcionario  NUMBER       NOT NULL,
  data_pedido     DATE         DEFAULT SYSDATE NOT NULL,
  forma_pagamento VARCHAR2(10) NOT NULL,
  status          VARCHAR2(10) DEFAULT 'ABERTO' NOT NULL,
  valor_total     NUMBER(10,2) DEFAULT 0 NOT NULL,
  CONSTRAINT pk_pedido PRIMARY KEY (id_pedido),
  CONSTRAINT fk_pedido_cliente FOREIGN KEY (id_cliente) REFERENCES cliente (id_cliente),
  CONSTRAINT fk_pedido_funcionario FOREIGN KEY (id_funcionario) REFERENCES funcionario (id_funcionario),
  CONSTRAINT ck_pedido_pagamento CHECK (forma_pagamento IN ('DINHEIRO','PIX','CREDITO')),
  CONSTRAINT ck_pedido_status CHECK (status IN ('ABERTO','PAGO','CANCELADO')),
  CONSTRAINT ck_pedido_total CHECK (valor_total >= 0)
);
COMMENT ON COLUMN pedido.forma_pagamento IS 'CREDITO = desconta de cliente.saldo_credito';

CREATE TABLE item_pedido (
  id_pedido      NUMBER      NOT NULL,
  id_produto     NUMBER      NOT NULL,
  quantidade     NUMBER(5)   NOT NULL,
  preco_unitario NUMBER(8,2) NOT NULL,
  CONSTRAINT pk_item_pedido PRIMARY KEY (id_pedido, id_produto),
  CONSTRAINT fk_item_pedido_pedido FOREIGN KEY (id_pedido) REFERENCES pedido (id_pedido) ON DELETE CASCADE,
  CONSTRAINT fk_item_pedido_produto FOREIGN KEY (id_produto) REFERENCES produto (id_produto),
  CONSTRAINT ck_item_quantidade CHECK (quantidade > 0),
  CONSTRAINT ck_item_preco CHECK (preco_unitario > 0)
);
COMMENT ON COLUMN item_pedido.preco_unitario IS 'Preço no momento da venda (histórico), não muda se o produto mudar de preço';

-- ---------------------------------------------------------------------
-- 5. Estoque
-- ---------------------------------------------------------------------
CREATE TABLE movimento_estoque (
  id_movimento    NUMBER GENERATED ALWAYS AS IDENTITY,
  id_produto      NUMBER       NOT NULL,
  id_fornecedor   NUMBER,
  tipo            VARCHAR2(10) NOT NULL,
  quantidade      NUMBER(8)    NOT NULL,
  data_movimento  DATE         DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_movimento_estoque PRIMARY KEY (id_movimento),
  CONSTRAINT fk_mov_produto FOREIGN KEY (id_produto) REFERENCES produto (id_produto),
  CONSTRAINT fk_mov_fornecedor FOREIGN KEY (id_fornecedor) REFERENCES fornecedor (id_fornecedor),
  CONSTRAINT ck_mov_tipo CHECK (tipo IN ('ENTRADA','SAIDA','AJUSTE')),
  CONSTRAINT ck_mov_quantidade CHECK (quantidade > 0),
  CONSTRAINT ck_mov_fornecedor CHECK (tipo <> 'ENTRADA' OR id_fornecedor IS NOT NULL)
);
COMMENT ON TABLE movimento_estoque IS 'Histórico de entradas (compras), saídas (vendas) e ajustes';

-- ---------------------------------------------------------------------
-- 6. Log de erros
-- ---------------------------------------------------------------------
CREATE TABLE log_erro (
  id_log     NUMBER GENERATED ALWAYS AS IDENTITY,
  data_hora  TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  origem     VARCHAR2(60)  NOT NULL,
  mensagem   VARCHAR2(500) NOT NULL,
  CONSTRAINT pk_log_erro PRIMARY KEY (id_log)
);

-- ---------------------------------------------------------------------
-- 7. Índices nas FKs mais consultadas
-- ---------------------------------------------------------------------
CREATE INDEX ix_produto_categoria ON produto (id_categoria);
CREATE INDEX ix_pedido_cliente    ON pedido (id_cliente);
CREATE INDEX ix_pedido_data       ON pedido (data_pedido);
CREATE INDEX ix_mov_produto       ON movimento_estoque (id_produto, data_movimento);
