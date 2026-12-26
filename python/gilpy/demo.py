"""Demo de 05 (Python): GIL, processos e tipagem gradual. Sai com código 1 se algum veredicto falhar."""

from __future__ import annotations

import os
import sys
from typing import Any, cast

from gilpy.bench import executar_processos, executar_serial, executar_threads, medir
from gilpy.legado import cobranca
from gilpy.tipos import dobro

RESULTADOS: list[tuple[bool, str]] = []


def linha(ok: bool, afirmacao: str) -> str:
    return f"OK     {afirmacao}" if ok else f"FALHA  {afirmacao}"


def veredicto(ok: bool, afirmacao: str) -> None:
    RESULTADOS.append((ok, afirmacao))
    print(linha(ok, afirmacao))


def main() -> int:
    # Grande o bastante para o custo de iniciar 4 processos (spawn) não decidir o resultado.
    n = 6_000_000
    tarefas = 4
    nucleos = os.cpu_count() or 1
    # sys._is_gil_enabled existe a partir do 3.13; antes disso, o GIL sempre esteve ativo.
    gil_ativo: bool = getattr(sys, "_is_gil_enabled", lambda: True)()

    print("== 1. CPU pura: threads × processos")
    print(f"   build: {'com GIL' if gil_ativo else 'sem GIL (free-threaded)'}")
    if nucleos < 2:
        print("AVISO  um núcleo só: o teste de paralelismo não é conclusivo")
    else:
        t_serial = medir(executar_serial, n, tarefas)
        t_threads = medir(executar_threads, n, tarefas, 4)
        t_processos = medir(executar_processos, n, tarefas, 4)
        ganho_threads = t_serial / t_threads
        ganho_processos = t_serial / t_processos
        if gil_ativo:
            veredicto(ganho_threads < 1.4, "com GIL, threads não aceleram CPU pura")
        else:
            veredicto(ganho_threads > 1.4, "sem GIL, threads aceleram CPU pura")
        veredicto(ganho_processos > 1.4, "processos aceleram CPU pura")
    if gil_ativo:
        print("AVISO  esta execução tem GIL; o caso sem GIL roda com python3.15t (o CI roda os dois)")

    print("\n== 2. Tipagem gradual: o runtime não checa anotações")
    # O mypy tipa o retorno como int; guardar em object mostra o que o runtime devolve.
    resultado: object = dobro(cast(Any, "ab"))
    veredicto(resultado == "abab", "anotação int não impede str em runtime; só o mypy pega")
    retorno: object = cobranca({"valor": "abc"})
    veredicto(retorno == "abc", "um str atravessa uma função anotada como int, sem erro em runtime")

    print("\n== Veredictos")
    for ok, afirmacao in RESULTADOS:
        print(linha(ok, afirmacao))
    if any(not ok for ok, _ in RESULTADOS):
        print("resultado: FALHOU")
        return 1
    print("resultado: todos os veredictos conferem")
    return 0


if __name__ == "__main__":
    sys.exit(main())
