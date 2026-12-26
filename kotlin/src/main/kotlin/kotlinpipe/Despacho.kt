package kotlinpipe

import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import java.util.concurrent.Executors

// <region despacho_uma_thread>
/**
 * Dispatcher de uma thread só. Com `delay`, a coroutine suspende e libera a thread.
 * Com `Thread.sleep`, a thread dorme inteira e nenhuma outra coroutine desse dispatcher roda.
 * Devolve se a outra coroutine começou antes de a primeira terminar.
 */
fun outraCoroutineRodaDurante(usarSleepBloqueante: Boolean): Boolean {
    val dispatcher = Executors.newSingleThreadExecutor().asCoroutineDispatcher()
    var primeiroTerminou = 0L
    var outraComecou = 0L
    runBlocking(dispatcher) {
        launch {
            if (usarSleepBloqueante) Thread.sleep(150) else delay(150)
            primeiroTerminou = System.nanoTime()
        }
        launch {
            outraComecou = System.nanoTime()
        }
    }
    dispatcher.close()
    return outraComecou < primeiroTerminou
}
// </region>

