import { execFileSync, spawnSync } from "node:child_process";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

// <region roda_sem_checar>
/** O arquivo com erro de tipo, fora do build: typescript/apagamento/dobro.ts. */
const arquivo = fileURLToPath(new URL("../../apagamento/dobro.ts", import.meta.url));

/** Roda o .ts direto no Node, que só apaga os tipos, e devolve o que ele imprimiu. */
export function rodarNoNode(): string {
  return execFileSync(process.execPath, [arquivo], { encoding: "utf8" }).trim();
}

/** Passa o mesmo arquivo pelo tsc, que checa os tipos. Devolve o código de saída e a mensagem. */
export function checarNoTsc(): { codigo: number | null; saida: string } {
  const tsc = join(dirname(createRequire(import.meta.url).resolve("typescript/package.json")), "bin", "tsc");
  const r = spawnSync(process.execPath, [tsc, "--ignoreConfig", "--noEmit", "--strict", arquivo], { encoding: "utf8" });
  return { codigo: r.status, saida: r.stdout + r.stderr };
}
// </region>
