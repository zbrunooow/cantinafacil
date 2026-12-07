"""
CantinaFácil - interface de linha de comando (CLI)
Disciplina: Banco de Dados 2 (ARQDBA2) - TSI

A aplicação NÃO contém regra de negócio: ela só coleta os dados e chama as
procedures e functions do Oracle (proc_registrar_venda, proc_repor_estoque,
fn_total_pedido, fn_produtos_abaixo_minimo) e as views (v_estoque_alerta,
v_vendas_resumo). Toda validação e todo COMMIT/ROLLBACK ficam no banco.

Configuração por variáveis de ambiente (nada de senha no código):
  CANTINA_USER      usuário do banco (ex.: cantina_atendente)
  CANTINA_PASSWORD  senha
  CANTINA_DSN       ex.: localhost:1521/FREEPDB1
  CANTINA_SCHEMA    (opcional) esquema dono das tabelas, ex.: CANTINA
"""
import os
import re
import sys

import oracledb


# ---------------------------------------------------------------------
# Conexão
# ---------------------------------------------------------------------
def conectar():
    usuario = os.environ.get("CANTINA_USER")
    senha = os.environ.get("CANTINA_PASSWORD")
    dsn = os.environ.get("CANTINA_DSN")
    if not (usuario and senha and dsn):
        print("Defina CANTINA_USER, CANTINA_PASSWORD e CANTINA_DSN (veja .env.example).")
        sys.exit(1)

    conexao = oracledb.connect(user=usuario, password=senha, dsn=dsn)

    esquema = os.environ.get("CANTINA_SCHEMA")
    if esquema:
        # valida o nome para não montar SQL com texto arbitrário
        if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_$#]{0,29}", esquema):
            print("CANTINA_SCHEMA inválido.")
            sys.exit(1)
        with conexao.cursor() as cur:
            cur.execute(f"ALTER SESSION SET CURRENT_SCHEMA = {esquema}")
    return conexao


# ---------------------------------------------------------------------
# Utilidades de entrada e saída
# ---------------------------------------------------------------------
def ler_int(mensagem):
    while True:
        texto = input(mensagem).strip()
        try:
            return int(texto)
        except ValueError:
            print("  Digite um número inteiro.")


def mensagem_erro(exc):
    """Pega só a primeira linha do erro Oracle (ex.: 'ORA-20001: Estoque ...')."""
    erro = exc.args[0]
    texto = getattr(erro, "message", str(erro))
    return texto.split("\n")[0]


def imprimir_tabela(cabecalhos, linhas):
    if not linhas:
        print("  (nenhum registro)")
        return
    textos = [[("" if v is None else str(v)) for v in linha] for linha in linhas]
    larguras = [max(len(c), *(len(l[i]) for l in textos)) for i, c in enumerate(cabecalhos)]
    print("  " + " | ".join(c.ljust(larguras[i]) for i, c in enumerate(cabecalhos)))
    print("  " + "-+-".join("-" * w for w in larguras))
    for linha in textos:
        print("  " + " | ".join(v.ljust(larguras[i]) for i, v in enumerate(linha)))


def consultar(conexao, sql, cabecalhos):
    with conexao.cursor() as cur:
        cur.execute(sql)
        imprimir_tabela(cabecalhos, cur.fetchall())


# ---------------------------------------------------------------------
# Opções do menu
# ---------------------------------------------------------------------
def listar_produtos(conexao):
    consultar(
        conexao,
        """SELECT p.id_produto, p.nome, c.nome, p.preco_venda, p.qtd_estoque
           FROM produto p JOIN categoria c ON c.id_categoria = p.id_categoria
           WHERE p.ativo = 'S' ORDER BY p.id_produto""",
        ["ID", "Produto", "Categoria", "Preço", "Estoque"],
    )


def alertas_estoque(conexao):
    consultar(
        conexao,
        """SELECT id_produto, produto, qtd_estoque, estoque_minimo, situacao, sugestao_reposicao
           FROM v_estoque_alerta WHERE situacao <> 'OK' ORDER BY qtd_estoque""",
        ["ID", "Produto", "Estoque", "Mínimo", "Situação", "Repor"],
    )
    with conexao.cursor() as cur:
        total = cur.callfunc("fn_produtos_abaixo_minimo", int, [None])
    print(f"  Total de produtos no mínimo ou abaixo (fn_produtos_abaixo_minimo): {total}")


def registrar_venda(conexao):
    cliente = ler_int("ID do cliente: ")
    atendente = ler_int("ID do atendente: ")
    forma = input("Forma de pagamento (DINHEIRO/PIX/CREDITO): ").strip().upper()

    produtos, quantidades = [], []
    while True:
        produto = ler_int("ID do produto (0 para encerrar a lista): ")
        if produto == 0:
            break
        produtos.append(produto)
        quantidades.append(ler_int("  Quantidade: "))

    tipo_lista = conexao.gettype("SYS.ODCINUMBERLIST")
    with conexao.cursor() as cur:
        id_pedido = cur.var(int)
        valor_total = cur.var(float)
        try:
            cur.callproc(
                "proc_registrar_venda",
                [cliente, atendente, forma,
                 tipo_lista.newobject(produtos), tipo_lista.newobject(quantidades),
                 id_pedido, valor_total],
            )
            print(f"  Venda registrada! Pedido {int(id_pedido.getvalue())}, "
                  f"total R$ {valor_total.getvalue():.2f}")
        except oracledb.DatabaseError as exc:
            print(f"  Venda RECUSADA (nada foi gravado): {mensagem_erro(exc)}")


def repor_estoque(conexao):
    produto = ler_int("ID do produto: ")
    fornecedor = ler_int("ID do fornecedor: ")
    quantidade = ler_int("Quantidade recebida: ")
    with conexao.cursor() as cur:
        novo_estoque = cur.var(int)
        try:
            cur.callproc("proc_repor_estoque", [produto, fornecedor, quantidade, novo_estoque])
            print(f"  Reposição registrada. Novo estoque: {int(novo_estoque.getvalue())}")
        except oracledb.DatabaseError as exc:
            print(f"  Reposição RECUSADA: {mensagem_erro(exc)}")


def relatorio_vendas(conexao):
    consultar(
        conexao,
        """SELECT id_pedido, TO_CHAR(data_pedido, 'DD/MM/YYYY'), cliente, atendente,
                  forma_pagamento, unidades, total_itens
           FROM v_vendas_resumo ORDER BY id_pedido DESC FETCH FIRST 15 ROWS ONLY""",
        ["Pedido", "Data", "Cliente", "Atendente", "Pagamento", "Unid.", "Total"],
    )


def total_do_pedido(conexao):
    pedido = ler_int("ID do pedido: ")
    with conexao.cursor() as cur:
        try:
            total = cur.callfunc("fn_total_pedido", float, [pedido])
            print(f"  Total do pedido {pedido}: R$ {total:.2f}")
        except oracledb.DatabaseError as exc:
            print(f"  Erro: {mensagem_erro(exc)}")


MENU = {
    "1": ("Listar produtos e estoque", listar_produtos),
    "2": ("Alertas de estoque baixo", alertas_estoque),
    "3": ("Registrar venda", registrar_venda),
    "4": ("Repor estoque (gestor)", repor_estoque),
    "5": ("Relatório das últimas vendas", relatorio_vendas),
    "6": ("Total de um pedido", total_do_pedido),
}


def main():
    conexao = conectar()
    print("=== CantinaFácil ===")
    try:
        while True:
            print()
            for chave, (titulo, _) in MENU.items():
                print(f"  {chave} - {titulo}")
            print("  0 - Sair")
            opcao = input("Opção: ").strip()
            if opcao == "0":
                break
            if opcao in MENU:
                try:
                    MENU[opcao][1](conexao)
                except oracledb.DatabaseError as exc:
                    print(f"  Erro do banco: {mensagem_erro(exc)}")
            else:
                print("  Opção inválida.")
    finally:
        conexao.close()


if __name__ == "__main__":
    main()
