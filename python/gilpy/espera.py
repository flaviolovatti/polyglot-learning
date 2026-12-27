"""A espera: asyncio. Uma thread e muitas tarefas, a cor da função e o TaskGroup com ExceptionGroup."""

from __future__ import annotations

import asyncio
import threading
import time
from collections.abc import Awaitable, Callable

from gilpy.bench import carga_cpu


# <region mil_esperas>
async def _espera(segundos: float, threads: set[int]) -> None:
    await asyncio.sleep(segundos)
    threads.add(threading.get_ident())


async def mil_esperas() -> tuple[float, set[int]]:
    """1000 esperas de 50 ms numa thread só. Uma depois da outra, seriam 50 s."""
    threads: set[int] = set()
    inicio = time.perf_counter()
    async with asyncio.TaskGroup() as grupo:
        for _ in range(1000):
            grupo.create_task(_espera(0.05, threads))
    return time.perf_counter() - inicio, threads


# </region>


# <region cor_da_funcao>
async def bloqueia_o_loop() -> None:
    time.sleep(0.2)  # função comum chamada direto: o loop inteiro para junto


async def libera_o_loop() -> None:
    await asyncio.to_thread(time.sleep, 0.2)  # a mesma função, numa thread do pool


async def batidas_durante(trabalho: Callable[[], Awaitable[None]]) -> int:
    """Quantas vezes um relógio de 10 ms bateu enquanto o trabalho rodava."""
    batidas = 0
    parar = asyncio.Event()

    async def relogio() -> None:
        nonlocal batidas
        while not parar.is_set():
            await asyncio.sleep(0.01)
            batidas += 1

    tarefa = asyncio.create_task(relogio())
    await asyncio.sleep(0)  # deixa o relógio começar
    await trabalho()
    parar.set()
    await tarefa
    return batidas


async def _nada() -> None:
    return None


async def run_dentro_do_loop() -> str:
    """O caminho inverso, do código síncrono para o async, não existe de dentro de um loop que já roda."""
    corrotina = _nada()
    try:
        asyncio.run(corrotina)
    except RuntimeError as erro:
        return str(erro)
    finally:
        corrotina.close()
    return "rodou"


# </region>


async def cpu_em_to_thread(n: int, tarefas: int) -> list[int]:
    return list(await asyncio.gather(*(asyncio.to_thread(carga_cpu, n) for _ in range(tarefas))))


def executar_to_thread(n: int, tarefas: int) -> list[int]:
    """Mesma conta de bench.py, com cada tarefa numa thread do pool do asyncio."""
    return asyncio.run(cpu_em_to_thread(n, tarefas))


# <region taskgroup_duas_falhas>
async def duas_falhas_juntas(registro: list[str]) -> list[str]:
    """Duas tarefas falham na mesma volta do loop: o grupo cancela a terceira e entrega as duas exceções juntas."""
    largada = asyncio.Event()
    vistas: list[str] = []

    async def falha(erro: Exception) -> None:
        await largada.wait()
        raise erro

    async def longa() -> None:
        try:
            await asyncio.sleep(10)
        except asyncio.CancelledError:
            registro.append("longa cancelada")
            raise  # relança, como no Kotlin: quem engole o cancelamento quebra o grupo

    try:
        async with asyncio.TaskGroup() as grupo:
            grupo.create_task(falha(ValueError("pagamento recusado")))
            grupo.create_task(falha(KeyError("conta")))
            grupo.create_task(longa())
            await asyncio.sleep(0)  # as três já estão esperando
            largada.set()
    except* ValueError as so_valor:
        vistas += [f"ValueError: {e.args[0]}" for e in so_valor.exceptions]
    except* KeyError as so_chave:
        vistas += [f"KeyError: {e.args[0]}" for e in so_chave.exceptions]
    return vistas


# </region>


# <region timeout_cancela_o_grupo>
async def timeout_cancela_o_grupo(registro: list[str]) -> str:
    """asyncio.timeout cancela o bloco inteiro: as tarefas do grupo são canceladas e o chamador vê TimeoutError."""

    async def lenta(nome: str) -> None:
        try:
            await asyncio.sleep(10)
        except asyncio.CancelledError:
            registro.append(f"{nome} cancelada")
            raise

    try:
        async with asyncio.timeout(0.05):
            async with asyncio.TaskGroup() as grupo:
                grupo.create_task(lenta("A"))
                grupo.create_task(lenta("B"))
    except TimeoutError:
        return "TimeoutError no chamador"
    return "terminou"


# </region>
