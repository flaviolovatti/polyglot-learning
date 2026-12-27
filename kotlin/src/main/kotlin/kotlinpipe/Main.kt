package kotlinpipe

import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.system.exitProcess
import kotlin.system.measureTimeMillis

// Demo de 03 (Kotlin): suspend, cancelamento cooperativo, despacho e escopo estruturado.
// Imprime cada afirmação e repete o bloco de veredictos no fim.
// Sai com código 1 se algum veredicto falhar.

private val resultados = mutableListOf<Pair<Boolean, String>>()

private fun linha(ok: Boolean, afirmacao: String): String =
    if (ok) "OK     $afirmacao" else "FALHA  $afirmacao"

private fun veredicto(ok: Boolean, afirmacao: String) {
    resultados += ok to afirmacao
    println(linha(ok, afirmacao))
}

fun main() = runBlocking {
    println("== 1. Cancelamento cooperativo")
    val semChecagem = measureTimeMillis { withTimeoutOrNull(50) { ocupadoSemChecagem(300) } }
    veredicto(semChecagem >= 280, "laço sem checagem ignora o prazo e só para quando termina")
    val comChecagem = measureTimeMillis { withTimeoutOrNull(50) { ocupadoComChecagem(300) } }
    veredicto(comChecagem < 200, "laço com ensureActive para perto do prazo")

    val registro = mutableListOf<String>()
    withTimeoutOrNull(30) { trabalhoComLimpeza(registro) }
    veredicto(registro == listOf("liberado"), "limpeza com NonCancellable roda depois do cancelamento")

    println("\n== 2. Cancelamento engolido")
    val registroEngolido = mutableListOf<String>()
    withTimeoutOrNull(50) { engoleComRunCatching(registroEngolido) }
    veredicto(
        registroEngolido == listOf("executou depois do runCatching"),
        "runCatching engole o cancelamento e o código seguinte executa",
    )
    val resultado = withTimeoutOrNull(50) { engoleComCatch() }
    veredicto(resultado == null, "o chamador vê o timeout mesmo com o catch engolindo")

    println("\n== 3. suspend como máquina de estados")
    // A classe da continuação é gerada pelo compilador para a função suspend.
    val continuacao = Class.forName("kotlinpipe.MaquinaKt\$somaComPausas\$1")
    veredicto(
        // ContinuationImpl é interna da biblioteca padrão; comparamos pelo nome da superclasse.
        continuacao.superclass.name == "kotlin.coroutines.jvm.internal.ContinuationImpl",
        "o compilador gerou uma classe de continuação para a função suspend",
    )
    veredicto(
        continuacao.declaredFields.any { it.name == "label" },
        "a continuação tem um label: o estado em que a função parou",
    )
    veredicto(
        continuacao.declaredFields.count { it.name.startsWith("I$") } == 2,
        "as duas variáveis locais (total e i) viram campos da continuação",
    )
    veredicto(somaComPausas() == 6, "e o resultado continua certo")

    println("\n== 4. Despacho de uma thread")
    veredicto(
        !outraCoroutineRodaDurante(usarSleepBloqueante = true),
        "Thread.sleep impede a outra coroutine de rodar na mesma thread",
    )
    veredicto(
        outraCoroutineRodaDurante(usarSleepBloqueante = false),
        "delay libera a thread e a outra coroutine roda durante a espera",
    )

    println("\n== 5. A falha de um filho")
    val regCoroutineScope = mutableListOf<String>()
    val vistoPeloChamador = irmaosEmCoroutineScope(regCoroutineScope)
    println("coroutineScope: $vistoPeloChamador; registro = $regCoroutineScope")
    veredicto(
        regCoroutineScope == listOf("A cancelada") && vistoPeloChamador == "o chamador recebeu: B falhou",
        "no coroutineScope, a falha de um filho cancela o irmão e chega ao chamador",
    )
    val regSupervisor = mutableListOf<String>()
    irmaosEmSupervisorScope(regSupervisor)
    println("supervisorScope: registro = $regSupervisor")
    veredicto(
        regSupervisor == listOf("handler viu: B falhou", "A terminou"),
        "no supervisorScope, o irmão termina e o handler do próprio filho trata a falha",
    )
    val regAsync = mutableListOf<String>()
    val doAwait = asyncNoSupervisor(regAsync)
    println("async no supervisorScope: $doAwait; registro = $regAsync")
    veredicto(
        doAwait == "await lançou: async falhou" && regAsync == listOf("antes do await: nada foi lançado", "irmão terminou"),
        "a exceção de um async não lido só aparece no await, e o irmão segue",
    )
    val semAwait = asyncNoCoroutineScope()
    println("async no coroutineScope, sem await: $semAwait")
    veredicto(
        semAwait == "o escopo lançou: async sem await",
        "num coroutineScope, o async que falha derruba o escopo mesmo sem await",
    )
    val regHandler = mutableListOf<String>()
    val doFilho = handlerNoFilho(regHandler)
    println("handler: $doFilho; registro = $regHandler")
    veredicto(
        regHandler == listOf("handler viu: filho de supervisorScope") && doFilho == "o chamador recebeu: filho de coroutineScope",
        "um handler instalado num filho de coroutineScope não é chamado; o de um filho de supervisorScope é",
    )

    println("\n== Veredictos")
    resultados.forEach { (ok, afirmacao) -> println(linha(ok, afirmacao)) }
    if (resultados.any { !it.first }) {
        println("resultado: FALHOU")
        exitProcess(1)
    }
    println("resultado: todos os veredictos conferem")
}
