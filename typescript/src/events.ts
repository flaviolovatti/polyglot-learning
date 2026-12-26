/**
 * Uniões discriminadas, ids com marca e validação em runtime.
 * Os tipos são apagados em runtime: `as PaymentEvent` sobre um dado não confiável é uma mentira que
 * o compilador aceita. O parser abaixo é o único lugar em que `unknown` vira um valor tipado.
 */

// <region marca>
declare const paymentIdBrand: unique symbol;
export type PaymentId = string & { readonly [paymentIdBrand]: true };

const PAYMENT_ID = /^pay_[a-z0-9]{8,}$/;

/** Valida e marca um id. É o único jeito de obter um PaymentId a partir de uma string. */
export function toPaymentId(raw: string): PaymentId | null {
  return PAYMENT_ID.test(raw) ? (raw as PaymentId) : null;
}
// </region>

// <region uniao>
export type FailureReason = "insufficient_funds" | "expired" | "declined";

export type PaymentEvent =
  | { readonly type: "payment.succeeded"; readonly id: PaymentId; readonly amountCents: number }
  | { readonly type: "payment.failed"; readonly id: PaymentId; readonly reason: FailureReason }
  | { readonly type: "refund.created"; readonly id: PaymentId; readonly amountCents: number };

export type Result<T, E> = { ok: true; value: T } | { ok: false; error: E };

export function assertNever(x: never): never {
  throw new Error(`unhandled case: ${JSON.stringify(x)}`);
}

/** Exaustivo: adicionar uma variante nova a PaymentEvent quebra o build aqui. */
export function describe(event: PaymentEvent): string {
  switch (event.type) {
    case "payment.succeeded":
      return `charged ${event.amountCents} cents`;
    case "payment.failed":
      return `failed: ${event.reason}`;
    case "refund.created":
      return `refunded ${event.amountCents} cents`;
    default:
      return assertNever(event);
  }
}
// </region>

// <region parser>
const REASONS: readonly FailureReason[] = ["insufficient_funds", "expired", "declined"];

function isRecord(v: unknown): v is Record<string, unknown> {
  return typeof v === "object" && v !== null && !Array.isArray(v);
}

export function parseEvent(input: unknown): Result<PaymentEvent, string> {
  if (!isRecord(input)) return { ok: false, error: "não é um objeto" };
  const id = typeof input.id === "string" ? toPaymentId(input.id) : null;
  if (id === null) return { ok: false, error: "id inválido" };

  switch (input.type) {
    case "payment.succeeded":
    case "refund.created": {
      const amount = input.amountCents;
      if (typeof amount !== "number" || !Number.isInteger(amount) || amount <= 0) {
        return { ok: false, error: "amountCents deve ser um inteiro positivo" };
      }
      return { ok: true, value: { type: input.type, id, amountCents: amount } };
    }
    case "payment.failed": {
      const reason = input.reason;
      if (typeof reason !== "string" || !REASONS.includes(reason as FailureReason)) {
        return { ok: false, error: "motivo de falha desconhecido" };
      }
      return { ok: true, value: { type: "payment.failed", id, reason: reason as FailureReason } };
    }
    default:
      return { ok: false, error: "tipo de evento desconhecido" };
  }
}
// </region>
