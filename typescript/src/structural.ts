/**
 * Tipagem estrutural: a compatibilidade é decidida pelo formato, não pela herança declarada.
 * Java exige `implements`; aqui duas declarações sem relação são intercambiáveis.
 */

// <region forma>
export interface Identificado {
  readonly id: string;
}

/** Declarada à parte: sem `implements` e sem base comum. */
export class Estorno {
  constructor(
    readonly id: string,
    readonly motivo: string,
  ) {}
}

export type Cobranca = { id: string; valorCentavos: number; moeda: "BRL" };

export function rotular(x: Identificado): string {
  return `#${x.id}`;
}
// </region>
