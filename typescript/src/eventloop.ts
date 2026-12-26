/**
 * Ordem do event loop, observada e não presumida.
 * A ordem entre process.nextTick, callbacks de promise e timers é especificada;
 * setTimeout(0) vs setImmediate no módulo principal NÃO é, por isso não é afirmada aqui.
 */

// <region ordem>
/**
 * A chamada de agendamento precisa rodar a partir de uma macrotask. Chamada dentro de
 * uma microtask (por exemplo, depois de um `await`), o process.nextTick é drenado depois
 * dos callbacks de promise, e a ordem muda. Por isso o corpo roda dentro de setImmediate.
 */
export function scheduleOrder(): Promise<string[]> {
  return new Promise((resolve) => {
    setImmediate(() => {
      const log: string[] = [];
      log.push("sync: start");
      setTimeout(() => log.push("timer"), 0);
      process.nextTick(() => log.push("nextTick"));
      void Promise.resolve().then(() => log.push("promise"));
      queueMicrotask(() => log.push("microtask"));
      log.push("sync: end");
      setTimeout(() => resolve(log), 5);
    });
  });
}
// </region>

// <region bloqueio>
/** Trabalho síncrono de CPU: segura a thread, então nenhum timer ou callback de I/O roda enquanto isso. */
export function busyFor(ms: number): void {
  const end = performance.now() + ms;
  while (performance.now() < end) {
    // spin
  }
}

/** Devolve quanto atrasou um timer de 0 ms quando o loop ficou bloqueado por `blockMs`.
 * Para trabalho de CPU que precisa rodar em paralelo, worker_threads dá a cada worker seu próprio loop e heap. */
export function timerLatencyUnderBlock(blockMs: number): Promise<number> {
  return new Promise((resolve) => {
    const scheduled = performance.now();
    setTimeout(() => resolve(performance.now() - scheduled), 0);
    busyFor(blockMs);
  });
}
// </region>

// <region por_callback>
/**
 * As microtasks não esperam o fim da fase: o Node esvazia a fila de nextTick e a de promessas
 * depois de cada callback. Dois timers da mesma fase ficam intercalados com as promessas que agendam.
 */
export function microtasksEntreTimers(): Promise<string[]> {
  return new Promise((resolve) => {
    const log: string[] = [];
    for (const nome of ["t1", "t2"]) {
      setTimeout(() => {
        log.push(nome);
        void Promise.resolve().then(() => log.push(`promessa de ${nome}`));
      }, 0);
    }
    setTimeout(() => resolve(log), 20);
  });
}
// </region>
