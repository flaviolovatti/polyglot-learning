import threading
import unittest
from typing import Any, cast

from gilpy.bench import carga_cpu, executar_processos, executar_serial, executar_threads
from gilpy.espera import (
    batidas_durante,
    bloqueia_o_loop,
    duas_falhas_juntas,
    executar_to_thread,
    libera_o_loop,
    mil_esperas,
    timeout_cancela_o_grupo,
)
from gilpy.legado import cobranca
from gilpy.tipos import dobro


class BenchTests(unittest.TestCase):
    def test_modos_produzem_o_mesmo_resultado(self) -> None:
        esperado = [carga_cpu(1000)] * 3
        self.assertEqual(executar_serial(1000, 3), esperado)
        self.assertEqual(executar_threads(1000, 3, 2), esperado)
        self.assertEqual(executar_processos(1000, 3, 2), esperado)


class EsperaTests(unittest.IsolatedAsyncioTestCase):
    async def test_mil_esperas_numa_thread_so(self) -> None:
        _, threads = await mil_esperas()
        self.assertEqual(threads, {threading.get_ident()})

    async def test_to_thread_destrava_o_loop(self) -> None:
        self.assertLessEqual(await batidas_durante(bloqueia_o_loop), 1)
        self.assertGreaterEqual(await batidas_durante(libera_o_loop), 5)

    async def test_taskgroup_entrega_as_duas_excecoes(self) -> None:
        registro: list[str] = []
        self.assertEqual(
            await duas_falhas_juntas(registro), ["ValueError: pagamento recusado", "KeyError: conta"]
        )
        self.assertEqual(registro, ["longa cancelada"])

    async def test_timeout_cancela_o_grupo(self) -> None:
        registro: list[str] = []
        self.assertEqual(await timeout_cancela_o_grupo(registro), "TimeoutError no chamador")
        self.assertEqual(sorted(registro), ["A cancelada", "B cancelada"])

    def test_to_thread_produz_o_mesmo_resultado_da_serie(self) -> None:
        self.assertEqual(executar_to_thread(1000, 3), executar_serial(1000, 3))


class TipagemTests(unittest.TestCase):
    def test_anotacao_nao_checada_em_runtime(self) -> None:
        self.assertEqual(dobro(cast(Any, "ab")), "abab")

    def test_any_atravessa_funcao_anotada(self) -> None:
        # Em runtime, um str passa por uma função anotada como int.
        self.assertEqual(cobranca({"valor": "abc"}), "abc")


if __name__ == "__main__":
    unittest.main()
