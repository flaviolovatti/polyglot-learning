package kotlinpipe

import kotlinx.coroutines.delay

// <region maquina_de_estados>
/**
 * `suspend` é uma transformação do compilador: a função vira uma máquina de estados
 * com um `label` e um objeto de continuação. Variáveis locais que atravessam um ponto
 * de suspensão são guardadas nesse objeto. O comportamento abaixo só funciona se a
 * continuação estiver guardando `total` e `i` corretamente.
 */
suspend fun somaComPausas(): Int {
    var total = 0
    for (i in 1..3) {
        delay(1) // ponto de suspensão: a função é guardada e retomada aqui
        total += i
    }
    return total
}
// </region>
