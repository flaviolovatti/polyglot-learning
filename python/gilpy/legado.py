"""Código sem anotação, como um legado que ainda não foi tipado.

Esta casa fica fora do `mypy --strict` do projeto (ver pyproject.toml), de propósito:
o mypy aponta o que está aqui, e a página mostra essas mensagens.
"""

from __future__ import annotations


# <region any_se_espalha>
def ler_valor(dado):  # sem anotação: o mypy trata o retorno como Any
    return dado["valor"]


def cobranca(dado: dict[str, object]) -> int:
    # A assinatura diz int, mas ler_valor devolve Any: o mypy --strict aponta o retorno.
    return ler_valor(dado)
# </region>
