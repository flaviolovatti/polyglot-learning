package kotlinpipe

import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.supervisorScope

// <region falha_em_coroutine_scope>
/**
 * Dois filhos num coroutineScope. B falha aos 20 ms; A ainda teria 500 ms de trabalho.
 * A exceção sobe pelo Job: o escopo cancela A e relança a exceção para quem chamou.
 */
suspend fun irmaosEmCoroutineScope(registro: MutableList<String>): String =
    try {
        coroutineScope {
            launch {
                try {
                    delay(500)
                    registro += "A terminou"
                } catch (e: CancellationException) {
                    registro += "A cancelada"
                    throw e // quem captura CancellationException relança
                }
            }
            launch {
                delay(20)
                throw IllegalStateException("B falhou")
            }
        }
        "o escopo terminou normalmente"
    } catch (e: IllegalStateException) {
        "o chamador recebeu: ${e.message}"
    }
// </region>

// <region falha_em_supervisor_scope>
/**
 * O mesmo cenário num supervisorScope: a falha de B não cancela A. Quem trata a exceção de B é o próprio B
 * (um handler instalado nele), porque o supervisor não a repassa para cima.
 */
suspend fun irmaosEmSupervisorScope(registro: MutableList<String>) {
    val handler = CoroutineExceptionHandler { _, e -> registro += "handler viu: ${e.message}" }
    supervisorScope {
        launch {
            delay(100)
            registro += "A terminou"
        }
        launch(handler) {
            delay(20)
            throw IllegalStateException("B falhou")
        }
    }
}
// </region>

// <region async_guarda_a_excecao>
/**
 * async num supervisorScope guarda a exceção no Deferred: ela só aparece em await, e o irmão segue.
 * Num coroutineScope, a mesma falha cancelaria o escopo mesmo sem ninguém chamar await.
 */
suspend fun asyncNoSupervisor(registro: MutableList<String>): String = supervisorScope {
    val falha = async<Int> {
        delay(20)
        throw IllegalStateException("async falhou")
    }
    launch {
        delay(100)
        registro += "irmão terminou"
    }
    delay(50)
    registro += "antes do await: nada foi lançado"
    try {
        falha.await()
        "await devolveu valor"
    } catch (e: IllegalStateException) {
        "await lançou: ${e.message}"
    }
}

suspend fun asyncNoCoroutineScope(): String =
    try {
        coroutineScope {
            async<Int> { throw IllegalStateException("async sem await") } // ninguém chama await
            delay(100)
            "o escopo terminou normalmente"
        }
    } catch (e: IllegalStateException) {
        "o escopo lançou: ${e.message}"
    }
// </region>

// <region handler_so_na_raiz>
/**
 * CoroutineExceptionHandler só vale onde a exceção termina: numa raiz. Um filho de coroutineScope passa a
 * exceção para o pai, e o handler dele nunca é chamado; o filho direto de um supervisorScope é a última parada.
 */
suspend fun handlerNoFilho(registro: MutableList<String>): String {
    val handler = CoroutineExceptionHandler { _, e -> registro += "handler viu: ${e.message}" }
    val doCoroutineScope = try {
        coroutineScope {
            launch(handler) { throw IllegalStateException("filho de coroutineScope") }
        }
        "sem exceção"
    } catch (e: IllegalStateException) {
        "o chamador recebeu: ${e.message}"
    }
    supervisorScope {
        launch(handler) { throw IllegalStateException("filho de supervisorScope") }
    }
    return doCoroutineScope
}
// </region>
