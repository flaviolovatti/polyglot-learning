import unittest
from typing import Any, cast

from gilpy.bench import carga_cpu, executar_processos, executar_serial, executar_threads
from gilpy.legado import cobranca
from gilpy.tipos import dobro


class BenchTests(unittest.TestCase):
    def test_modos_produzem_o_mesmo_resultado(self) -> None:
        esperado = [carga_cpu(1000)] * 3
        self.assertEqual(executar_serial(1000, 3), esperado)
        self.assertEqual(executar_threads(1000, 3, 2), esperado)
        self.assertEqual(executar_processos(1000, 3, 2), esperado)


class TipagemTests(unittest.TestCase):
    def test_anotacao_nao_checada_em_runtime(self) -> None:
        self.assertEqual(dobro(cast(Any, "ab")), "abab")

    def test_any_atravessa_funcao_anotada(self) -> None:
        # Em runtime, um str passa por uma função anotada como int.
        self.assertEqual(cobranca({"valor": "abc"}), "abc")


if __name__ == "__main__":
    unittest.main()
