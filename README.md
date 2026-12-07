# CantinaFácil

Sistema de controle de estoque e vendas de uma cantina escolar, em Oracle (SQL e PL/SQL) com interface de linha de comando em Python.
Projeto Final de Banco de Dados 2 (ARQDBA2) – TSI.

Equipe: Gabriel Dagnoni Pereira Lopes

## Estrutura do repositório

```
/sql
  01_ddl_cantinafacil.sql        tabelas, restrições e índices (reexecutável)
  02_dml_dados_teste.sql         dados de teste
  03_procedures_functions.sql    procedures e functions com exceções
  04_testes.sql                  testes das rotinas ([OK]/[FALHOU])
  05_consultas_views.sql         2 views e 7 consultas
  06_trigger_alerta_estoque.sql  trigger de alerta de estoque mínimo
  07_seguranca.sql               papéis e usuários com privilégio mínimo
/app
  cantina_cli.py                 interface de linha de comando
  requirements.txt  .env.example
/docs
  DER_conceitual_CantinaFacil.png
  DER_logico_CantinaFacil.png
  /prints                        evidências do protótipo funcionando
README.md  .gitignore
```

## Como executar (do zero)

No SQL Developer ou em um Oracle local, como **script** (F5), **nesta ordem**:

1. `01_ddl_cantinafacil.sql`
2. `02_dml_dados_teste.sql`
3. `03_procedures_functions.sql`
4. `04_testes.sql` (com a saída DBMS_OUTPUT habilitada)
5. `05_consultas_views.sql`
6. `06_trigger_alerta_estoque.sql`
7. `07_seguranca.sql` (precisa de privilégios de administrador; pede as senhas na execução)

Para repetir tudo, rode de novo a partir do passo 1: o DDL recria as tabelas e os IDs voltam a 1.

## Aplicação (CLI)

A aplicação só chama o banco: não tem regra de negócio própria.
Ela precisa de uma conexão Oracle de rede.

```
docker run -d --name oracle -p 1521:1521 -e ORACLE_PASSWORD=<senha-admin> \
  -e APP_USER=cantina -e APP_USER_PASSWORD=<senha-app> gvenzl/oracle-free:slim
```

Depois, execute os scripts SQL no esquema `cantina` e rode:

```
cd app
python -m venv .venv && source .venv/bin/activate     # Windows: .venv\Scripts\activate
pip install -r requirements.txt
export CANTINA_USER=cantina CANTINA_PASSWORD=<senha-app> CANTINA_DSN=localhost:1521/FREEPDB1
python cantina_cli.py
```

## Rotinas PL/SQL

| Objeto | Tipo | O que faz |
|---|---|---|
| `PROC_REGISTRAR_VENDA` | procedure | Cria pedido e itens, baixa estoque, desconta crédito, COMMIT/ROLLBACK |
| `PROC_REPOR_ESTOQUE` | procedure | Registra entrada de fornecedor e atualiza o estoque |
| `PROC_LOG_ERRO` | procedure | Grava erros em `LOG_ERRO` (transação autônoma) |
| `FN_TOTAL_PEDIDO` | function | Soma os itens de um pedido (FOR loop) |
| `FN_PRODUTOS_ABAIXO_MINIMO` | function | Conta e lista produtos no mínimo ou abaixo (cursor) |
| `TRG_PRODUTO_ESTOQUE_BAIXO` | trigger | Registra alerta quando o estoque cruza o mínimo |

Códigos de erro de negócio (`RAISE_APPLICATION_ERROR`): -20001 a -20012 e -20020, descritos no cabeçalho do `03`.

## Segurança

`ROLE_ATENDENTE` (vende e consulta) e `ROLE_GESTOR` (também repõe estoque e vê relatórios). Nenhum dos dois altera tabelas diretamente: escrevem só pelas procedures. Nenhuma senha é versionada.

## Uso de IA

Ferramenta: Claude (Anthropic). Finalidade: apoio no DER, nos scripts PL, na aplicação e nos testes. A que a equipe revisou, executou e modificou.
