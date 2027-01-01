<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Kotlin: suspend, cancelamento e escopo estruturado</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=IBM+Plex+Sans:wght@400;500;600&family=JetBrains+Mono:wght@400;600&family=Space+Grotesk:wght@500;700&display=swap">
<style>{{css}}
.barra { background: var(--code-bg); height: 18px; border-radius: 6px; overflow: hidden; }
.barra > div { height: 100%; width: 0; }
</style>
</head>
<body>
<main>
<header>
{{series}}
<span class="eyebrow">Poliglota · exemplo 03 · concorrência compilada</span>
<h1>Kotlin: suspend, cancelamento e escopo estruturado</h1>
<p class="lede">Como uma função <code>suspend</code> pausa sem bloquear thread nenhuma, por que o cancelamento só funciona se o código colaborar, e o que acontece com os irmãos quando uma coroutine falha.</p>
</header>

<section aria-labelledby="sim-h">
<h2 id="sim-h">O que a continuação guarda em cada pausa</h2>
<div class="sim">
<p class="nota">A função <code>somaComPausas</code> soma 1, 2 e 3 com uma pausa antes de cada soma. A cada clique, ela suspende de novo; a tabela mostra o estado que o objeto de continuação guarda.</p>
<div class="controles">
  <button id="btn-prox" class="primario">Próxima suspensão</button>
  <button id="btn-reset">Reiniciar</button>
</div>
<div class="table-wrap">
<table>
<thead><tr><th>Ponto</th><th>label</th><th>i guardado</th><th>total guardado</th><th>Ação ao retomar</th></tr></thead>
<tbody id="tabela"></tbody>
</table>
</div>
<p id="resultado" class="caixa">Ainda não começou.</p>
</div>
</section>

<section aria-labelledby="maq-h">
<h2 id="maq-h">O compilador transforma a função numa máquina de estados</h2>
<p>Uma função marcada com <code>suspend</code> pode pausar num ponto de suspensão, como <code>delay</code>, e liberar a thread. Ela não é uma thread: é uma coroutine, que o <strong>compilador</strong> corta em pedaços. Cada ponto de suspensão vira um estado (o campo <code>label</code>), e as variáveis locais que atravessam a pausa viram campos de um objeto de continuação. Ao retomar, a função entra de novo pelo começo e pula para o estado guardado.</p>
{{code:kotlin:maquina_de_estados}}
<p>A demo confere o bytecode gerado. Esta é a saída do <code>javap -p</code> sobre a classe da continuação: a superclasse <code>ContinuationImpl</code>, o <code>label</code> e os dois inteiros guardados (<code>I$0</code> e <code>I$1</code>, que são <code>total</code> e <code>i</code>).</p>
{{cmd:javap}}
{{saida:kotlin:3}}
<p>O custo de pausar é o de gravar dois inteiros num objeto, e não o de guardar uma pilha. Em troca, a função ganha "cor": só pode ser chamada de outra <code>suspend</code> ou de um construtor de coroutine, que fornece a continuação, e isso se propaga pelo código.</p>
</section>

<section aria-labelledby="coop-h">
<h2 id="coop-h">O cancelamento só chega a quem pergunta</h2>
<p>Cancelar um job marca um pedido. O efeito só acontece no próximo ponto de suspensão ou numa checagem explícita. Os dois laços abaixo ocupam a thread com contas puras: o primeiro nunca chama nada que suspenda, então o cancelamento é pedido e ignorado até o fim; o segundo chama <code>ensureActive</code> a cada volta, que lança <code>CancellationException</code> assim que o job é cancelado.</p>
{{code:kotlin:laco_sem_checagem}}
<div class="sim">
<div class="controles">
  <button id="btn-cancelar" class="primario">Cancelar em 50 ms</button>
  <button id="btn-cancel-reset">Reiniciar</button>
</div>
<p class="rotulo">sem checagem</p>
<div class="barra"><div id="barra-sem" style="background:var(--bad)"></div></div>
<p class="rotulo">com ensureActive</p>
<div class="barra"><div id="barra-com" style="background:var(--ok)"></div></div>
<p id="status-cancel" class="caixa">Clique em cancelar: o relógio conta 300 ms de trabalho em cada laço.</p>
</div>
<p>Uma limpeza que precisa suspender, como um <code>delay</code> dentro do <code>finally</code>, encontra a coroutine já cancelada, e o próximo <code>delay</code> lançaria de novo. O <code>NonCancellable</code> protege só esse trecho:</p>
{{code:kotlin:limpeza_nao_cancelavel}}
{{saida:kotlin:1}}
</section>

<section aria-labelledby="eng-h">
<h2 id="eng-h">O catch que engole o cancelamento</h2>
<p>O cancelamento viaja como exceção: <code>CancellationException</code>. Ela é uma subclasse de <code>Exception</code>, então um <code>catch</code> genérico, ou um <code>runCatching</code>, a captura, e o código seguinte roda como se o job estivesse vivo.</p>
{{code:kotlin:engolir_cancelamento}}
<p>O chamador ainda vê o timeout, porque o job foi marcado como cancelado; quem errou é o trecho depois do <code>catch</code>, que fez trabalho que ninguém mais espera. A regra é relançar a <code>CancellationException</code> ou checar <code>ensureActive</code> depois de capturar.</p>
{{saida:kotlin:2}}
</section>

<section aria-labelledby="desp-h">
<h2 id="desp-h">Numa thread só, <code>Thread.sleep</code> prende todo mundo</h2>
<p>O despacho decide em qual thread a coroutine roda. Com um dispatcher de uma thread só, <code>delay</code> suspende e libera a thread para a outra coroutine; <code>Thread.sleep</code> bloqueia a thread inteira, e ninguém mais roda.</p>
{{code:kotlin:despacho_uma_thread}}
{{saida:kotlin:4}}
<p>Por isso código bloqueante dentro de coroutine vai para <code>Dispatchers.IO</code>, um pool que cresce para isso. Sobre a JVM atual, há outra saída: um dispatcher em cima de um executor de virtual threads (<code>Executors.newVirtualThreadPerTaskExecutor().asCoroutineDispatcher()</code>), onde o bloqueio passa a ser barato.</p>
</section>

<section aria-labelledby="falha-h">
<h2 id="falha-h">A falha de um filho: no Kotlin, o escopo estruturado é o padrão</h2>
<p>No Java, o escopo estruturado é uma API que se abre quando se quer: um <code>StructuredTaskScope</code> garante que as subtarefas terminam antes do bloco, e fora dele as tarefas são independentes (<a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-2/05-structured-concurrency.html">Structured concurrency e scoped values (concorrencia-e-desempenho, 05)</a> é a casa do conceito). No Kotlin é o contrário: toda coroutine nasce dentro de um <code>Job</code> pai, e a falha sobe pela hierarquia. Sem pai, só pedindo (o <code>GlobalScope</code>, que fica fora desta página de propósito). As regras cabem em quatro linhas.</p>
<ul>
<li>Num <code>coroutineScope</code>, a falha de um filho cancela os irmãos e a exceção chega a quem chamou o escopo.</li>
<li>Um <code>supervisorScope</code> não repassa: os irmãos seguem, e quem trata a falha é o próprio filho.</li>
<li>O <code>launch</code> que falha avisa o pai na hora. O <code>async</code> também avisa o pai, a menos que o pai seja um supervisor; aí a exceção fica guardada no <code>Deferred</code> e só aparece no <code>await</code>.</li>
<li>O <code>CoroutineExceptionHandler</code> só vale onde a exceção termina: numa raiz, ou num filho direto de um <code>supervisorScope</code>. Instalado num filho de <code>coroutineScope</code>, nunca é chamado.</li>
</ul>
{{code:kotlin:falha_em_coroutine_scope}}
{{code:kotlin:falha_em_supervisor_scope}}
<div class="sim">
<p class="nota">Três filhos, e o B falha. Escolha o tipo de escopo, como o B foi lançado e se alguém chama <code>await</code>.</p>
<div class="controles">
  <label>Escopo <select id="sel-escopo"><option value="cs">coroutineScope</option><option value="sup">supervisorScope</option></select></label>
  <label>B é <select id="sel-tipo"><option value="launch">launch</option><option value="async">async</option></select></label>
  <label>Handler no B <select id="sel-handler"><option value="nao">não</option><option value="sim">sim</option></select></label>
  <label>Chama await <select id="sel-await"><option value="nao">não</option><option value="sim">sim</option></select></label>
</div>
<div class="table-wrap">
<table>
<thead><tr><th>Quem</th><th>O que acontece</th></tr></thead>
<tbody id="tabela-falha"></tbody>
</table>
</div>
</div>
{{code:kotlin:async_guarda_a_excecao}}
{{code:kotlin:handler_so_na_raiz}}
{{saida:kotlin:5}}
<p>O contraste com o Java está no padrão, não na capacidade. O <code>StructuredTaskScope</code> também cancela os irmãos quando um falha, mas só dentro do bloco que o abriu e com a política que o <code>Joiner</code> escolhe. No Kotlin a política padrão é a do <code>coroutineScope</code>, e o <code>supervisorScope</code> é a exceção declarada. O que o Kotlin não dá de graça é a obrigação de relançar: o <code>catch</code> de <code>CancellationException</code> que não relança (seção anterior) quebra a hierarquia por dentro.</p>
</section>

<section aria-labelledby="jvm-h">
<h2 id="jvm-h">Na JVM</h2>
<p><strong>O mesmo problema, resolvido em lugares diferentes.</strong> Este é o contraste mais forte do caderno. No Kotlin, o <strong>compilador</strong> corta a função em pedaços e guarda o estado num objeto. No Java com virtual threads, o <strong>runtime</strong> guarda a pilha inteira quando a thread bloqueia, e a função é escrita como código comum (<a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-2/04-virtual-threads.html">Virtual threads a fundo (concorrencia-e-desempenho, 04)</a>). O Kotlin colore as funções e pausa barato; as virtual threads não colorem nada, mas uma chamada nativa ainda prende o carrier.</p>
<p><strong>Dono e espera.</strong> O <code>coroutineScope</code> do Kotlin e o <code>StructuredTaskScope</code> do Java seguem a mesma ideia: as tarefas filhas terminam antes do escopo, e a falha de uma cancela as outras. No Kotlin isso é o padrão de toda coroutine, como mostra a seção da falha de um filho (<a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-2/05-structured-concurrency.html">Structured concurrency e scoped values (concorrencia-e-desempenho, 05)</a>).</p>
<p><strong>Cancelamento.</strong> Na JVM, <code>Thread.interrupt</code> acorda uma thread parada numa espera, mas um laço de CPU também precisa checar a flag: é a mesma cooperação, com outro nome. O <code>Future.cancel(true)</code> que não interrompe nada está em <a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-1/03-completable-future.html">Future e CompletableFuture (concorrencia-e-desempenho, 03)</a>.</p>
</section>

<section aria-labelledby="lim-h">
<h2 id="lim-h">Limites</h2>
<ul>
<li>O <code>supervisorScope</code> não é um "ignorar erro": quem não trata a falha do filho perde a exceção, ou a vê no handler de exceções não capturadas da thread.</li>
<li>O compilador não avisa quando um laço nunca suspende. A checagem de cancelamento é uma convenção sua.</li>
<li>Código bloqueante dentro de coroutine (JDBC, <code>Thread.sleep</code>, I/O de arquivo) prende a thread do dispatcher; ele vai para <code>Dispatchers.IO</code> ou para um dispatcher sobre virtual threads.</li>
<li><code>runBlocking</code> dentro de uma coroutine bloqueia a thread em que ela roda; ele existe para a fronteira entre código comum e coroutines, como o <code>main</code> e os testes.</li>
<li>Vista do Java, uma função <code>suspend</code> tem um parâmetro <code>Continuation</code> a mais e devolve <code>Object</code>. Chamar coroutines a partir de Java exige uma ponte, como <code>future { }</code>.</li>
</ul>
</section>

<section aria-labelledby="near-h">
<h2 id="near-h">Vizinhos</h2>
<ul>
<li><a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-2/04-virtual-threads.html">Virtual threads a fundo (concorrencia-e-desempenho, 04)</a>: a pausa guardada pelo runtime, e não pelo compilador.</li>
<li><a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-2/05-structured-concurrency.html">Structured concurrency e scoped values (concorrencia-e-desempenho, 05)</a>: o escopo estruturado como API que se abre, em contraste com o padrão do Kotlin.</li>
<li><a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-1/03-completable-future.html">Future e CompletableFuture (concorrencia-e-desempenho, 03)</a>: cancelamento que não interrompe.</li>
<li><a href="02-rust-ownership.html">02 · Rust</a>: o <code>Future</code> do Rust também é uma máquina de estados gerada pelo compilador.</li>
</ul>
</section>

<section aria-labelledby="mkt-h">
<h2 id="mkt-h">Como o mercado usa</h2>
<div class="cases">
<div class="case"><span class="who">Android</span><h3>O escopo preso ao ciclo de vida</h3><p>O <code>viewModelScope</code> cancela tudo o que a tela lançou quando o <code>ViewModel</code> é descartado. É onde o cancelamento cooperativo vira comportamento de produto: um laço que não checa continua gastando bateria e rede depois que o usuário saiu da tela.</p></div>
<div class="case"><span class="who">Spring</span><h3><code>suspend</code> no controller</h3><p>O Spring aceita funções <code>suspend</code> em controllers e repositórios reativos, convertendo-as para o modelo reativo por baixo. O mesmo serviço pode escolher entre coroutines e virtual threads, e a escolha muda o que bloquear custa.</p></div>
<div class="case"><span class="who">Ktor</span><h3>Um servidor escrito sobre coroutines</h3><p>O framework de servidor da JetBrains trata cada requisição como uma coroutine. Um <code>Thread.sleep</code> ou uma chamada JDBC no lugar errado ocupa uma das poucas threads do dispatcher, como na seção do despacho.</p></div>
</div>
<p class="nota">Para ler: o guia de <a href="https://kotlinlang.org/docs/cancellation-and-timeouts.html">cancelamento e timeouts</a> e o de <a href="https://kotlinlang.org/docs/coroutine-context-and-dispatchers.html">contexto e dispatchers</a> do Kotlin.</p>
</section>

<section aria-labelledby="iv-h">
<h2 id="iv-h">Perguntas que aparecem em entrevista</h2>
<details><summary>Como uma função <code>suspend</code> pausa sem bloquear a thread?</summary><p>O compilador a transforma numa máquina de estados: cada ponto de suspensão vira um <code>label</code>, e as variáveis vivas vão para um objeto de continuação. Pausar é gravar esse estado e devolver a thread; retomar é chamar a função de novo com a continuação.</p></details>
<details><summary>Por que uma função <code>suspend</code> não pode ser chamada de uma função comum?</summary><p>Porque ela precisa de uma continuação para retomar, e quem fornece a continuação é um construtor de coroutine (<code>launch</code>, <code>async</code>, <code>runBlocking</code>). Uma função comum não tem onde pendurá-la.</p></details>
<details><summary>Por que o <code>catch (e: Exception)</code> pode quebrar o cancelamento?</summary><p><code>CancellationException</code> é uma subclasse de <code>Exception</code>. Um catch genérico a captura, e o código seguinte continua rodando como se o job estivesse vivo. É preciso relançá-la.</p></details>
<details><summary>Por que um laço de CPU não para quando o job é cancelado?</summary><p>Porque o cancelamento é cooperativo: ele só tem efeito num ponto de suspensão ou numa checagem (<code>ensureActive</code>, <code>isActive</code>, <code>yield</code>). Um laço que não chama nenhum deles ignora o pedido até o fim.</p></details>
<details><summary>Qual a diferença entre <code>Thread.sleep</code> e <code>delay</code> num dispatcher de uma thread?</summary><p><code>Thread.sleep</code> bloqueia a thread inteira, então nenhuma outra coroutine desse dispatcher roda. <code>delay</code> suspende a coroutine e libera a thread.</p></details>
<details><summary>Para que serve o <code>NonCancellable</code>?</summary><p>Para a limpeza que precisa suspender num <code>finally</code> de uma coroutine já cancelada. Sem ele, o primeiro <code>delay</code> da limpeza lança <code>CancellationException</code> de novo, e a limpeza não termina.</p></details>
<details><summary>O que acontece com as outras coroutines quando uma filha lança uma exceção?</summary><p>Depende do escopo. Num <code>coroutineScope</code>, a falha cancela os irmãos e a exceção chega a quem chamou. Num <code>supervisorScope</code>, os irmãos seguem, e a falha fica com o próprio filho.</p></details>
<details><summary>Por que o <code>CoroutineExceptionHandler</code> instalado num <code>launch</code> às vezes não é chamado?</summary><p>Porque um filho de <code>coroutineScope</code> repassa a exceção ao pai, e o handler só vale onde a exceção termina: numa coroutine raiz ou num filho direto de um <code>supervisorScope</code>.</p></details>
<details><summary>Onde aparece a exceção de um <code>async</code> cujo resultado ninguém lê?</summary><p>Num <code>coroutineScope</code>, ela cancela o escopo e é lançada para o chamador, com ou sem <code>await</code>. Só num <code>supervisorScope</code> (ou numa raiz) ela fica guardada no <code>Deferred</code> até o <code>await</code>, e, se ninguém chamar, some sem aviso.</p></details>
<details><summary>Kotlin com coroutines ou Java com virtual threads: o que cada um custa numa base que já existe?</summary><p>Coroutines exigem marcar as funções com <code>suspend</code> de baixo para cima e trocar bibliotecas bloqueantes por versões que suspendem. Virtual threads aceitam o código bloqueante como está, mas cada chamada nativa ainda prende o carrier, e a pausa guarda uma pilha inteira em vez de alguns campos.</p></details>
</section>

<section aria-labelledby="run-h">
<h2 id="run-h">Rodando o exemplo</h2>
<pre><code>cd kotlin
./mvnw -q compile exec:java</code></pre>
<p class="nota">Saída real da demo, com Kotlin 2.4.20 e kotlinx-coroutines 1.11.0 (versões do <code>pom.xml</code>):</p>
{{saida:kotlin}}
</section>
</main>
<script>
(function () {
  // Máquina de estados de somaComPausas: label, i e total guardados em cada pausa.
  var passos = [
    { label: 0, i: '—', total: 0, acao: 'Início. Nenhuma pausa ainda.' },
    { label: 1, i: 1, total: 0, acao: 'Suspende em delay(1). Ao retomar: total += 1.' },
    { label: 2, i: 2, total: 1, acao: 'Suspende em delay(1). Ao retomar: total += 2.' },
    { label: 3, i: 3, total: 3, acao: 'Suspende em delay(1). Ao retomar: total += 3.' }
  ];
  var passo = 0;
  var tabela = document.getElementById('tabela');
  var resultado = document.getElementById('resultado');
  var btn = document.getElementById('btn-prox');

  function render() {
    tabela.innerHTML = '';
    passos.slice(1).forEach(function (p, idx) {
      var tr = document.createElement('tr');
      if (idx + 1 === passo) tr.style.background = 'var(--accent-soft)';
      tr.innerHTML = '<td>' + (idx + 1) + 'ª pausa</td><td>' + p.label + '</td><td>' + p.i + '</td><td>' + p.total + '</td><td>' + p.acao + '</td>';
      if (idx + 1 > passo) tr.style.opacity = '0.45';
      tabela.appendChild(tr);
    });
    if (passo === 0) resultado.textContent = 'Ainda não começou. Clique em "Próxima suspensão".';
    else if (passo < 3) resultado.textContent = 'Suspenso. As variáveis estão guardadas no objeto de continuação.';
    else resultado.textContent = 'Retornou 6. Cada variável sobreviveu às pausas porque a máquina de estados as guardou.';
    btn.disabled = passo >= 3;
  }

  btn.addEventListener('click', function () { passo = Math.min(passo + 1, 3); render(); });
  document.getElementById('btn-reset').addEventListener('click', function () { passo = 0; render(); });
  render();

  // Cancelamento em 50 ms: um laço sem checagem segue; um com checagem para.
  var t = 0, timer = null, cancelado = false;
  var barraSem = document.getElementById('barra-sem');
  var barraCom = document.getElementById('barra-com');
  var status = document.getElementById('status-cancel');
  var btnC = document.getElementById('btn-cancelar');
  function resetCancel() {
    if (timer) clearInterval(timer);
    t = 0; cancelado = false; timer = null;
    barraSem.style.width = '0'; barraCom.style.width = '0';
    status.textContent = 'Clique em cancelar: o relógio conta 300 ms de trabalho em cada laço.';
    btnC.disabled = false;
  }
  btnC.addEventListener('click', function () {
    resetCancel();
    btnC.disabled = true;
    timer = setInterval(function () {
      t += 10;
      if (t === 50) cancelado = true;
      barraSem.style.width = Math.min(t / 300 * 100, 100) + '%';
      if (!cancelado) barraCom.style.width = Math.min(t / 300 * 100, 100) + '%';
      if (cancelado) status.textContent = 'Cancelado em 50 ms. O laço com ensureActive parou; o laço sem checagem segue até o fim.';
      if (t >= 300) {
        clearInterval(timer); timer = null;
        status.textContent = 'O laço sem checagem terminou em 300 ms, ignorando o cancelamento. O com ensureActive parou em 50 ms.';
        btnC.disabled = false;
      }
    }, 10);
  });
  document.getElementById('btn-cancel-reset').addEventListener('click', resetCancel);
  // Falha de um filho: o que acontece com A, B e C em cada combinação.
  var selEscopo = document.getElementById('sel-escopo'), selTipo = document.getElementById('sel-tipo');
  var selHandler = document.getElementById('sel-handler'), selAwait = document.getElementById('sel-await');
  var tabFalha = document.getElementById('tabela-falha');
  function renderFalha() {
    var sup = selEscopo.value === 'sup', asy = selTipo.value === 'async';
    var handler = selHandler.value === 'sim', aw = selAwait.value === 'sim';
    var linhas = [];
    if (!sup) {
      linhas.push(['A e C', 'cancelados: o pai cancela os irmãos assim que B falha']);
      linhas.push(['B', asy ? 'a exceção avisa o pai na hora, mesmo sem await' : 'a exceção sobe para o pai']);
      linhas.push(['Quem chamou o escopo', 'recebe a exceção de B']);
      linhas.push(['Handler no B', handler ? 'não é chamado: B não é uma raiz' : '—']);
    } else {
      linhas.push(['A e C', 'terminam normalmente: o supervisor não cancela os irmãos']);
      if (asy) {
        linhas.push(['B', aw ? 'a exceção estava guardada no Deferred e aparece no await' : 'a exceção fica guardada no Deferred e ninguém a vê']);
        linhas.push(['Quem chamou o escopo', aw ? 'recebe a exceção só se não tratar o await' : 'o escopo termina normalmente']);
        linhas.push(['Handler no B', handler ? 'não é chamado: com async, a exceção vai para o await' : '—']);
      } else {
        linhas.push(['B', handler ? 'o handler dele recebe a exceção' : 'sem handler, a exceção vai para o handler de exceções não capturadas da thread']);
        linhas.push(['Quem chamou o escopo', 'o escopo termina normalmente']);
        linhas.push(['Handler no B', handler ? 'é chamado: B é filho direto de um supervisorScope' : '—']);
      }
    }
    tabFalha.innerHTML = '';
    linhas.forEach(function (l) {
      var tr = document.createElement('tr');
      tr.innerHTML = '<td>' + l[0] + '</td><td>' + l[1] + '</td>';
      tabFalha.appendChild(tr);
    });
    selAwait.disabled = !(sup && asy);
  }
  [selEscopo, selTipo, selHandler, selAwait].forEach(function (s) { s.addEventListener('change', renderFalha); });
  renderFalha();
})();
</script>
</body>
</html>
