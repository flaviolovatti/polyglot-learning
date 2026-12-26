import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { Estorno, rotular, type Identificado } from "../src/structural.js";

describe("structural typing", () => {
  it("aceita uma classe sem relação declarada com a interface", () => {
    assert.equal(rotular(new Estorno("e1", "duplicado")), "#e1");
  });

  it("rejeita um literal com propriedades extras, mas não uma variável com o mesmo valor", () => {
    // @ts-expect-error - a checagem de propriedades extras vale só para literais inline
    const direto: Identificado = { id: "a", extra: 1 };
    const variavel = { id: "a", extra: 1 };
    const aceito: Identificado = variavel;
    assert.equal(direto.id, "a");
    assert.equal(rotular(aceito), "#a");
  });
});
