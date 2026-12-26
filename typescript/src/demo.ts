/** Demo de 04 (TypeScript/Node). Imprime cada afirmação, repete o bloco de veredictos e sai com código 1 se algum falhar. */
import { checarNoTsc, rodarNoNode } from "./apagamento.js";
import { microtasksEntreTimers, scheduleOrder, timerLatencyUnderBlock } from "./eventloop.js";
import { describe as describeEvent, parseEvent, toPaymentId } from "./events.js";
import { Estorno, rotular, type Cobranca } from "./structural.js";

const resultados: Array<{ ok: boolean; afirmacao: string }> = [];
function linha(ok: boolean, afirmacao: string): string {
  return ok ? `OK     ${afirmacao}` : `FALHA  ${afirmacao}`;
}
function veredicto(ok: boolean, afirmacao: string): void {
  resultados.push({ ok, afirmacao });
  console.log(linha(ok, afirmacao));
}

async function main(): Promise<void> {
  console.log("== 1. Event loop");
  const ordem = await scheduleOrder();
  const em = (s: string) => ordem.indexOf(s);
  veredicto(em("sync: end") < em("nextTick"), "código síncrono termina antes de qualquer callback");
  veredicto(em("nextTick") < em("promise") && em("promise") < em("timer"),
    "nextTick roda antes de promise, e ambos antes de timer");

  const intercalado = await microtasksEntreTimers();
  veredicto(intercalado.join(",") === "t1,promessa de t1,t2,promessa de t2",
    "as microtasks rodam depois de cada callback, e não só no fim da fase");

  const atraso = await timerLatencyUnderBlock(150);
  veredicto(atraso >= 100, "CPU síncrona de 150 ms atrasa um timer de 0 ms");

  console.log("\n== 2. Tipo não valida em runtime");
  const mentira = { type: "payment.succeeded", id: "pay_abc12345", amountCents: -5 } as unknown as { amountCents: number };
  veredicto(mentira.amountCents < 0, "cast aceita valor inválido sem reclamar em runtime");
  veredicto(!parseEvent({ type: "payment.succeeded", id: "pay_abc12345", amountCents: -5 }).ok,
    "parseEvent rejeita o mesmo valor inválido");
  const id = toPaymentId("pay_abc12345");
  const evento = id === null ? null : parseEvent({ type: "refund.created", id, amountCents: 5 });
  const descricao = evento?.ok ? describeEvent(evento.value) : "";
  veredicto(descricao === "refunded 5 cents",
    "evento validado vira valor tipado e passa pelo switch exaustivo");

  console.log("\n== 3. Tipagem estrutural");
  const estorno = new Estorno("e1", "duplicado");
  const cobranca: Cobranca = { id: "c1", valorCentavos: 1000, moeda: "BRL" };
  veredicto(rotular(estorno) === "#e1" && rotular(cobranca) === "#c1",
    "classe sem herança e tipo literal são aceitos pela forma");

  console.log("\n== 4. Tipos apagados: o Node roda .ts sem checar");
  veredicto(rodarNoNode() === "42", "o Node roda um .ts com erro de tipo: \"21\" * 2 vira 42");
  const tsc = checarNoTsc();
  veredicto(tsc.codigo !== 0 && tsc.saida.includes("TS2345"), "o tsc recusa o mesmo arquivo (TS2345)");

  console.log("\n== Veredictos");
  for (const r of resultados) console.log(linha(r.ok, r.afirmacao));
  if (resultados.some((r) => !r.ok)) {
    console.log("resultado: FALHOU");
    process.exitCode = 1;
  } else {
    console.log("resultado: todos os veredictos conferem");
  }
}

void main();
