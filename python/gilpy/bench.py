"""Mesma conta de CPU em 1 thread, em N threads e em N processos."""

from __future__ import annotations

import time
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor


# <region carga_cpu>
def carga_cpu(n: int) -> int:
    """Laço puro de CPU, sem I/O. Não libera o GIL em nenhum ponto relevante."""
    total = 0
    for i in range(n):
        total += i * i % 7
    return total


# </region>


def executar_serial(n: int, tarefas: int) -> list[int]:
    return [carga_cpu(n) for _ in range(tarefas)]


def executar_threads(n: int, tarefas: int, workers: int) -> list[int]:
    with ThreadPoolExecutor(max_workers=workers) as pool:
        return list(pool.map(carga_cpu, [n] * tarefas))


def executar_processos(n: int, tarefas: int, workers: int) -> list[int]:
    with ProcessPoolExecutor(max_workers=workers) as pool:
        return list(pool.map(carga_cpu, [n] * tarefas))


def medir(funcao: object, *args: object) -> float:
    """Tempo de parede de uma chamada. Usa perf_counter, que é monotônico."""
    inicio = time.perf_counter()
    _ = funcao(*args)  # type: ignore[operator]
    return time.perf_counter() - inicio
