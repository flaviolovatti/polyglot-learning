"""Tipagem gradual: o que o mypy garante e o que o runtime não checa."""

from __future__ import annotations


# <region dobro>
def dobro(x: int) -> int:
    # A anotação não é checada em runtime: quem chama com str recebe concatenação.
    return x * 2
# </region>
