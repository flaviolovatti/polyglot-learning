"""Demo de 05 (Python): GIL, processos, asyncio e tipagem gradual. Sai com código 1 se algum veredicto falhar."""

from __future__ import annotations

import asyncio
import os
import sys
from typing import Any, cast

from gilpy.bench import executar_processos, executar_serial, executar_threads, medir
from gilpy.espera import (
    batidas_durante,
    bloqueia_o_loop,
    duas_falhas_juntas,
    executar_to_thread,
    libera_o_loop,
    mil_esperas,
    run_dentro_do_loop,
    timeout_cancela_o_grupo,
)
from gilpy.legado import cobranca
from gilpy.tipos import dobro

RESULTADOS: list[tuple[bool, str]] = []


def linha(ok: bool, afirmacao: str) -> str:
    return f"OK     {afirmacao}" if ok else f"FALHA  {afirmacao}"


def veredicto(ok: bool, afirmacao: str) -> None:
    RESULTADOS.append((ok, afirmacao))
    print(linha(ok, afirmacao))


async def espera() -> None:
    """Cenário 3: tudo o que precisa de um loop rodando. Os tempos não são impressos, só comparados."""
    segundos, threads = await mil_esperas()
    veredicto(
        len(threads) == 1 and segundos < 2,
        "mil esperas de 50 ms cabem numa thread, em bem menos que os 50 s de uma depois da outra",
    )
    batidas_direto = await batidas_durante(bloqueia_o_loop)
    batidas_to_thread = await batidas_durante(libera_o_loop)
    veredicto(batidas_direto <= 1, "time.sleep dentro de uma coroutine para o loop inteiro")
    veredicto(batidas_to_thread >= 5, "asyncio.to_thread destrava o loop: o relógio continua batendo")
    veredicto(
        "running event loop" in await run_dentro_do_loop(),
        "asyncio.run de dentro de um loop que já roda é erro: o código síncrono não chama o async",
    )
    registro_grupo: list[str] = []
    vistas = await duas_falhas_juntas(registro_grupo)
    print(f"   TaskGroup entregou: {vistas}; registro = {registro_grupo}")
    veredicto(
        vistas == ["ValueError: pagamento recusado", "KeyError: conta"] and registro_grupo == ["longa cancelada"],
        "o TaskGroup entrega as duas exceções no except* e cancela a terceira tarefa",
    )
    registro_timeout: list[str] = []
    resultado_timeout = await timeout_cancela_o_grupo(registro_timeout)
    print(f"   timeout: {resultado_timeout}; registro = {sorted(registro_timeout)}")
    veredicto(
        resultado_timeout == "TimeoutError no chamador" and sorted(registro_timeout) == ["A cancelada", "B cancelada"],
        "asyncio.timeout cancela o grupo inteiro e o chamador vê TimeoutError",
    )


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

    print("\n== 3. asyncio: a espera")
    asyncio.run(espera())
    if nucleos >= 2:
        t_serial = medir(executar_serial, n, tarefas)
        ganho_to_thread = t_serial / medir(executar_to_thread, n, tarefas)
        if gil_ativo:
            veredicto(ganho_to_thread < 1.4, "com GIL, to_thread não acelera CPU pura")
        else:
            veredicto(ganho_to_thread > 1.4, "sem GIL, to_thread acelera CPU pura")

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
