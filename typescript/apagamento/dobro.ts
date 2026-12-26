// Erro de tipo de propósito. O tsc recusa este arquivo (TS2345: string não é number).
// O Node roda o .ts direto: ele só apaga as anotações, sem checá-las, e o JavaScript que sobra
// converte "21" * 2 em 42. Fica fora do tsconfig.json, para não quebrar o build do projeto.
// <region apagado>
function dobro(x: number): number {
  return x * 2;
}

const resultado: number = dobro("21");
console.log(resultado);
// </region>
