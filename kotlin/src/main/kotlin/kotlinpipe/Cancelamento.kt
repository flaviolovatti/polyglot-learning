package kotlinpipe

import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext
import kotlin.coroutines.coroutineContext

// <region laco_sem_checagem>
/** Laço de CPU que nunca suspende. O cancelamento é pedido e ignorado. */
fun ocupadoSemChecagem(ms: Long) {
    val fim = System.nanoTime() + ms * 1_000_000
    while (System.nanoTime() < fim) {
        // gira
    }
}

/** O mesmo laço, cooperativo: ensureActive lança CancellationException assim que o job é cancelado. */
suspend fun ocupadoComChecagem(ms: Long) {
    val fim = System.nanoTime() + ms * 1_000_000
    while (System.nanoTime() < fim) {
        coroutineContext.ensureActive()
    }
}
// </region>

// <region limpeza_nao_cancelavel>
/** Limpeza que precisa suspender exige NonCancellable; sem isso o delay no finally lança de novo. */
suspend fun trabalhoComLimpeza(registro: MutableList<String>) {
    try {
        delay(10_000)
    } finally {
        withContext(NonCancellable) {
            delay(5)
            registro += "liberado"
        }
    }
}
// </region>

// <region engolir_cancelamento>
/** Anti-padrão: catch genérico engole o cancelamento e o código seguinte continua rodando. */
suspend fun engoleComRunCatching(registro: MutableList<String>) {
    runCatching { delay(10_000) }
    registro += "executou depois do runCatching"
}

/** Anti-padrão com catch explícito: CancellationException capturada, sem relançar. */
suspend fun engoleComCatch(): String =
    try {
        delay(10_000)
        "terminou"
    } catch (e: CancellationException) {
        "cancelamento engolido"
    }
// </region>
