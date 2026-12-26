import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { describe as describeEvent, parseEvent, toPaymentId, type PaymentEvent } from "../src/events.js";
import { microtasksEntreTimers, scheduleOrder, timerLatencyUnderBlock } from "../src/eventloop.js";

describe("event loop", () => {
  it("roda nextTick antes de promessas, e ambos antes de timers", async () => {
    const log = await scheduleOrder();
    const at = (s: string) => log.indexOf(s);
    assert.ok(at("sync: end") < at("nextTick"));
    assert.ok(at("nextTick") < at("promise"));
    assert.ok(at("promise") < at("timer"));
    assert.equal(at("promise"), at("microtask") - 1);
  });

  it("esvazia as microtasks depois de cada callback de timer", async () => {
    assert.deepEqual(await microtasksEntreTimers(), ["t1", "promessa de t1", "t2", "promessa de t2"]);
  });

  it("uma thread bloqueada atrasa os timers", async () => {
    const latency = await timerLatencyUnderBlock(120);
    assert.ok(latency >= 100, `expected >= 100 ms, got ${latency}`);
  });
});

describe("parsing unknown input", () => {
  const good = { type: "payment.succeeded", id: "pay_abc12345", amountCents: 1000 };

  it("aceita um evento válido e devolve um valor tipado", () => {
    const r = parseEvent(good);
    assert.equal(r.ok, true);
    if (r.ok) assert.equal(describeEvent(r.value), "charged 1000 cents");
  });

  it("rejeita valores, ids e motivos inválidos", () => {
    assert.equal(parseEvent({ ...good, amountCents: -1 }).ok, false);
    assert.equal(parseEvent({ ...good, amountCents: 1.5 }).ok, false);
    assert.equal(parseEvent({ ...good, id: "nope" }).ok, false);
    assert.equal(parseEvent({ type: "payment.failed", id: "pay_abc12345", reason: "bored" }).ok, false);
    assert.equal(parseEvent({ type: "x" }).ok, false);
    assert.equal(parseEvent(null).ok, false);
    assert.equal(parseEvent([]).ok, false);
  });

  it("só strings validadas viram PaymentId", () => {
    assert.equal(toPaymentId("pay_abc12345") !== null, true);
    assert.equal(toPaymentId("abc"), null);
  });
});

describe("compile-time guarantees", () => {
  it("um PaymentId não pode ser uma string comum sem validação", () => {
    // @ts-expect-error - uma string comum não é um PaymentId; a marca obriga o uso de toPaymentId
    const id: import("../src/events.js").PaymentId = "pay_abc12345";
    assert.equal(typeof id, "string");
  });

  it("o switch sobre PaymentEvent é exaustivo", () => {
    const id = toPaymentId("pay_abc12345")!;
    const events: PaymentEvent[] = [
      { type: "refund.created", id, amountCents: 5 },
      { type: "payment.failed", id, reason: "declined" },
    ];
    assert.deepEqual(events.map(describeEvent), ["refunded 5 cents", "failed: declined"]);
  });
});
