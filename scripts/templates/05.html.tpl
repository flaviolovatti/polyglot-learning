<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Python: GIL, processos, asyncio e tipagem gradual</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=IBM+Plex+Sans:wght@400;500;600&family=JetBrains+Mono:wght@400;600&family=Space+Grotesk:wght@500;700&display=swap">
<style>{{css}}
.barra { background: var(--code-bg); height: 20px; border-radius: 6px; }
.barra > div { height: 100%; border-radius: 6px; transition: width 0.3s; }
</style>
</head>
<body>
<main>
<header>
{{series}}
<span class="eyebrow">Poliglota · exemplo 05 · runtimes dinâmicos</span>
<h1>Python: GIL, processos, asyncio e tipagem gradual</h1>
<p class="lede">O que o GIL impede, o que o build sem GIL muda, como o asyncio espera sem uma thread por tarefa e o que uma anotação de tipo garante num código que roda sem ela.</p>
</header>

<section aria-labelledby="sim-h">
<h2 id="sim-h">A mesma conta de CPU em três mecanismos, com e sem GIL</h2>
<div class="sim">
<p class="nota"><strong>Modelo ilustrativo, não é medição.</strong> A forma das barras segue o comportamento do GIL. A demo não imprime tempos: ela afirma a relação (threads aceleram ou não, processos aceleram) e roda nos dois builds.</p>
<div class="controles">
  <button id="btn-gil" class="primario">Build com GIL</button>
  <button id="btn-sem">Build sem GIL (free-threaded)</button>
</div>
<p class="rotulo">1 thread (referência)</p>
<div class="barra"><div id="b-serial" style="width:100%;background:var(--muted)"></div></div>
<p class="rotulo">4 threads</p>
<div class="barra"><div id="b-threads" style="width:100%;background:var(--accent)"></div></div>
<p class="rotulo">4 processos</p>
<div class="barra"><div id="b-proc" style="width:40%;background:var(--ok)"></div></div>
<p id="texto-gil" class="caixa"></p>
</div>
</section>

<section aria-labelledby="gil-h">
<h2 id="gil-h">O GIL deixa uma thread executar bytecode por vez</h2>
<p>No CPython padrão, o <em>Global Interpreter Lock</em> deixa uma única thread executar bytecode Python por vez. Threads continuam úteis para I/O, porque o GIL é liberado durante a espera, mas não aceleram uma conta feita em Python puro. Para usar vários núcleos com CPU pura, o caminho clássico são processos, cada um com seu próprio interpretador e seu próprio GIL.</p>
<p>A função abaixo não faz I/O e não solta o GIL em nenhum ponto relevante. A demo roda quatro vezes a mesma conta em série, em quatro threads e em quatro processos, e compara os tempos de parede.</p>
{{code:python:carga_cpu}}
<p>No build com GIL, as quatro threads levam o mesmo tempo que a série; os processos não:</p>
{{saida:python:1}}
<p>A conta é grande de propósito. Com <code>spawn</code>, o padrão no macOS e no Windows, iniciar quatro processos custa perto de um décimo de segundo; com uma conta pequena, esse custo decide o resultado, e o processo parece não ajudar.</p>
</section>

<section aria-labelledby="ft-h">
<h2 id="ft-h">No build sem GIL, as threads aceleram</h2>
<p>O build <em>free-threaded</em> é um CPython compilado sem o GIL. A proposta está na <a href="https://peps.python.org/pep-0703/">PEP 703</a>; desde o Python 3.14 ele é oficialmente suportado (<a href="https://peps.python.org/pep-0779/">PEP 779</a>), mas não é o padrão: o executável tem um <code>t</code> no nome (<code>python3.15t</code>), e <code>sys._is_gil_enabled()</code> devolve <code>False</code>.</p>
<p>A mesma demo, no build sem GIL. A afirmação sobre threads se inverte, e o CI roda os dois builds:</p>
{{saida:python-ft:1}}
<p>Sem o GIL, o interpretador passa a proteger os próprios objetos de outro jeito (contagem de referências enviesada por thread, locks por objeto), e uma thread sozinha fica um pouco mais lenta. Uma extensão em C que contava com o GIL para proteger o próprio estado precisa ser revisada: quando ela não declara suporte, o interpretador reativa o GIL ao importá-la e avisa.</p>
</section>

<section aria-labelledby="esc-h">
<h2 id="esc-h">Qual mecanismo para qual trabalho</h2>
<div class="table-wrap">
<table>
<thead><tr><th>Trabalho</th><th>Mecanismo</th><th>Por quê</th></tr></thead>
<tbody>
<tr><td>Muitas esperas de rede</td><td><code>asyncio</code> (a seção seguinte)</td><td>Uma thread, muitas tarefas; o custo por tarefa é baixo.</td></tr>
<tr><td>I/O bloqueante de biblioteca síncrona</td><td>Threads (ou <code>asyncio.to_thread</code>)</td><td>O GIL é liberado durante a espera.</td></tr>
<tr><td>CPU pura, build com GIL</td><td>Processos</td><td>Cada processo tem seu interpretador e seu GIL; argumentos e resultados viajam por <code>pickle</code>.</td></tr>
<tr><td>CPU pura, build sem GIL</td><td>Threads</td><td>As threads usam núcleos diferentes e compartilham memória, sem serializar nada.</td></tr>
<tr><td>CPU pura dentro de uma biblioteca nativa</td><td>Threads</td><td>NumPy e afins soltam o GIL durante a conta em C.</td></tr>
</tbody>
</table>
</div>
</section>

<section aria-labelledby="aio-h">
<h2 id="aio-h">A espera: o <code>asyncio</code>, a cor da função e o grupo de tarefas</h2>
<p>A tabela tem um quarto tipo de trabalho, que não é CPU: esperar. O <code>asyncio</code> é um laço de eventos numa thread só. Cada tarefa roda até o próximo <code>await</code> e devolve o controle; enquanto espera, ela não ocupa thread nenhuma. A demo cria mil esperas de 50 ms: terminam juntas, numa thread só, em bem menos que os 50 s de uma depois da outra.</p>
{{code:python:mil_esperas}}
<p><strong>A cor da função.</strong> Uma função <code>async</code> só roda dentro de um laço, e isso se propaga como no Kotlin (<a href="../compilada/03-kotlin-suspend.html">03 · Kotlin</a>). Bloquear o laço com uma chamada comum, como <code>time.sleep</code>, para todas as tarefas: é o mesmo erro do Node (<a href="04-typescript-node.html">04 · TypeScript e Node</a>). O que é próprio do Python são as duas pontes. De dentro do laço para o código bloqueante, <code>asyncio.to_thread</code> leva a chamada para uma thread do pool. No sentido inverso, do código síncrono para o async, <code>asyncio.run</code> existe só na borda: chamada de dentro de um laço que já roda, é erro.</p>
{{code:python:cor_da_funcao}}
<div class="sim">
<p class="nota"><strong>Modelo ilustrativo, não é medição.</strong> Cada quadrado é uma batida de um relógio de 10 ms que roda no mesmo laço. Escolha como a espera de 200 ms é feita.</p>
<div class="controles">
  <button id="btn-direto" class="primario">time.sleep direto</button>
  <button id="btn-thread">asyncio.to_thread</button>
</div>
<div id="relogio" class="caixa" style="display:flex;flex-wrap:wrap;gap:3px;min-height:28px"></div>
<p id="texto-relogio" class="caixa"></p>
</div>
<p><strong>O grupo de tarefas.</strong> Desde o Python 3.11, o <code>TaskGroup</code> é o escopo estruturado do <code>asyncio</code>: as tarefas filhas terminam antes do bloco, e a falha de uma cancela as outras, como o <code>coroutineScope</code> do Kotlin e o <code>StructuredTaskScope</code> do Java (<a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-2/05-structured-concurrency.html">Structured concurrency e scoped values (concorrencia-e-desempenho, 05)</a>). O que é próprio do Python é o que chega ao chamador quando <em>duas</em> filhas falham juntas. No Kotlin, a segunda falha vira exceção suprimida da primeira. Aqui chegam as duas, de igual para igual, num <code>ExceptionGroup</code>, e o <code>except*</code> trata cada tipo no seu bloco. O <code>asyncio.gather</code> comum devolve só a primeira exceção e não cancela as outras tarefas.</p>
{{code:python:taskgroup_duas_falhas}}
<p>O <code>asyncio.timeout</code> cancela o bloco inteiro, grupo incluído, e o chamador vê <code>TimeoutError</code>. A regra do cancelamento é a do Kotlin: quem captura <code>CancelledError</code> precisa relançá-la.</p>
{{code:python:timeout_cancela_o_grupo}}
{{saida:python:3}}
<p>E o build sem GIL? O <code>to_thread</code> usa as mesmas threads do pool, então o ganho de CPU pura é o da seção anterior: com GIL, <code>to_thread</code> mantém o laço livre mas não acelera a conta; sem GIL, as contas passam a usar núcleos diferentes. A última linha do cenário muda de build para build:</p>
{{saida:python-ft:3}}
</section>

<section aria-labelledby="any-h">
<h2 id="any-h">O <code>Any</code> que atravessa uma função tipada</h2>
<p>A tipagem do Python é <strong>gradual</strong>: as anotações são opcionais e o interpretador não as checa. Quem confere é uma ferramenta externa, como o <code>mypy</code>. Uma função sem anotação devolve <code>Any</code> para o <code>mypy</code>, e o <code>Any</code> se espalha: quem depende dela deixa de ser conferido.</p>
<p>A função <code>cobranca</code> tem anotação, mas o retorno vem de uma função sem anotação. O <code>mypy --strict</code> aponta a linha; em runtime, nada aponta, e um texto atravessa a função tipada como <code>int</code>.</p>
{{code:python:any_se_espalha}}
<p>Saída do <code>mypy --strict</code> sobre esse arquivo, que o projeto deixa de fora do <code>strict</code> de propósito:</p>
{{cmd:mypy-legado}}
<p>Quando a chamada tem tipo conhecido, o <code>mypy</code> pega o erro direto; em runtime, a anotação continua sem efeito:</p>
{{code:python:dobro}}
{{saida:python:2}}
</section>

<section aria-labelledby="jvm-h">
<h2 id="jvm-h">Na JVM</h2>
<p><strong>A JVM nunca teve GIL.</strong> Threads em Java aceleram CPU pura sem processo separado. O custo é outro: memória compartilhada de verdade, com locks, modelo de memória e a disciplina para não corrompê-la, que o <a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-1/01-immutability.html">Imutabilidade, confinamento e locks (concorrencia-e-desempenho, 01)</a> trata. O build sem GIL leva o Python para esse mesmo mundo: o paralelismo aparece, e com ele as corridas que o GIL escondia.</p>
<p><strong>O <code>Any</code> do Java é o tipo cru.</strong> Um <code>List</code> sem parâmetro aceita qualquer coisa, e um cast para <code>List&lt;String&gt;</code> compila com um aviso <code>unchecked</code>. Por causa do apagamento de genéricos, o erro só aparece longe dali, como <code>ClassCastException</code> na linha que lê o valor (<em>heap pollution</em>). É o mesmo "a checagem some e o erro aparece em outro lugar"; a diferença é que o <code>javac</code> avisa, e o Python sem <code>mypy</code> não avisa nada.</p>
<p>No resto, o tipo em Java é obrigatório e existe em runtime: um <code>int</code> anotado nunca recebe uma <code>String</code>.</p>
</section>

<section aria-labelledby="lim-h">
<h2 id="lim-h">Limites</h2>
<ul>
<li>O <code>asyncio</code> não acelera CPU pura: é uma thread só. Uma tarefa que não faz <code>await</code> segura o laço inteiro, e a única saída é levá-la para uma thread ou um processo.</li>
<li>Com um núcleo só, o teste de paralelismo não é conclusivo, e a demo avisa em vez de afirmar.</li>
<li>Uma execução só afirma sobre o build em que roda: no build com GIL, a demo avisa que o caso sem GIL fica para o <code>python3.15t</code>. O CI roda os dois.</li>
<li>Sem GIL, operações compostas (<code>x += 1</code> num atributo, verificar e inserir num dicionário) continuam sem ser atômicas, como já não eram com GIL entre dois bytecodes.</li>
<li>O <code>mypy</code> só confere o que está anotado e só quando roda. Um <code>Any</code> que entra por uma biblioteca sem tipos desliga a checagem em silêncio, a menos que <code>--strict</code> (ou <code>warn_return_any</code>) esteja ligado.</li>
</ul>
</section>

<section aria-labelledby="near-h">
<h2 id="near-h">Vizinhos</h2>
<ul>
<li><a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-1/01-immutability.html">Imutabilidade, confinamento e locks (concorrencia-e-desempenho, 01)</a>: o estado compartilhado que o build sem GIL passa a expor.</li>
<li><a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-3/06-medir-antes-de-otimizar.html">Medir antes de otimizar (concorrencia-e-desempenho, 06)</a>: medir antes de concluir que a thread não ajudou.</li>
<li><a href="../dinamica/04-typescript-node.html">04 · TypeScript e Node</a>: outro sistema de tipos que existe só fora do runtime, e o mesmo erro de bloquear o laço de eventos.</li>
<li><a href="../compilada/03-kotlin-suspend.html">03 · Kotlin</a>: a falha de um filho, o cancelamento que precisa ser relançado e a segunda exceção suprimida, em contraste com o <code>ExceptionGroup</code>.</li>
</ul>
</section>

<section aria-labelledby="mkt-h">
<h2 id="mkt-h">Como o mercado usa</h2>
<div class="cases">
<div class="case"><span class="who">Dropbox</span><h3>Milhões de linhas tipadas aos poucos</h3><p>A Dropbox anotou um código Python de milhões de linhas com o <code>mypy</code>, módulo por módulo, e escreveu sobre isso em "Our journey to type checking 4 million lines of Python". É o caso clássico de tipagem gradual: o código sem anotação continua rodando, e o <code>Any</code> marca a fronteira do que ainda não foi conferido.</p></div>
<div class="case"><span class="who">Meta</span><h3>O GIL opcional</h3><p>A PEP 703 foi escrita por Sam Gross, na Meta, a partir de um fork do CPython sem GIL, e a empresa se comprometeu a manter engenheiros no trabalho de levá-lo ao CPython. A motivação era aprendizado de máquina: CPU pura em Python, com memória compartilhada entre threads.</p></div>
<div class="case"><span class="who">Bibliotecas científicas</span><h3>Wheels para o build sem GIL</h3><p>NumPy, entre outras, publica wheels para o build free-threaded (<code>cp3XXt</code>). O build sem GIL só serve quando cada extensão C da aplicação também foi adaptada; uma que não foi reativa o GIL ao ser importada.</p></div>
</div>
<p class="nota">Para ler: <a href="https://peps.python.org/pep-0703/">PEP 703</a> (o GIL opcional), <a href="https://peps.python.org/pep-0779/">PEP 779</a> (o build sem GIL suportado) e a <a href="https://docs.python.org/3/howto/free-threading-python.html">documentação do Python sobre free-threading</a>.</p>
</section>

<section aria-labelledby="iv-h">
<h2 id="iv-h">Perguntas que aparecem em entrevista</h2>
<details><summary>Por que threads não aceleram CPU pura num build com GIL?</summary><p>Porque só uma thread executa bytecode por vez. As outras esperam o GIL, e o tempo total não cai. Threads ainda ajudam em I/O, porque o GIL é liberado durante a espera.</p></details>
<details><summary>Quando processos são melhores que threads?</summary><p>Quando o trabalho é CPU pura e o build tem GIL. O custo é iniciar os processos e serializar argumentos e resultados; o ganho só compensa se a conta for longa o suficiente. A demo usa uma conta grande justamente por isso.</p></details>
<details><summary>O que o build sem GIL muda, e o que ele quebra?</summary><p>As threads passam a rodar bytecode em paralelo. Uma thread sozinha fica um pouco mais lenta, e extensões em C que contavam com o GIL para proteger o próprio estado precisam ser revisadas; sem declaração de suporte, o interpretador reativa o GIL ao importá-las.</p></details>
<details><summary>O GIL torna <code>contador += 1</code> seguro entre threads?</summary><p>Não. A operação são vários bytecodes (ler, somar, gravar), e a troca de thread pode acontecer entre eles. O GIL protege o interpretador, não o seu código. Sem GIL, a corrida fica mais frequente, mas já existia.</p></details>
<details><summary>O que é a "cor" da função no <code>asyncio</code> e como se atravessa a fronteira?</summary><p>Uma função <code>async</code> só roda dentro de um laço e só pode ser esperada por outra <code>async</code>. Do laço para o código bloqueante, usa-se <code>asyncio.to_thread</code>. Do código síncrono para o async, <code>asyncio.run</code> na borda do programa; dentro de um laço que já roda, ele é erro.</p></details>
<details><summary>Qual a diferença entre <code>TaskGroup</code> e <code>asyncio.gather</code>?</summary><p>O <code>TaskGroup</code> é um escopo: as filhas terminam antes do bloco, a falha de uma cancela as outras e todas as exceções chegam num <code>ExceptionGroup</code>. O <code>gather</code> devolve só a primeira exceção e deixa as outras tarefas rodando.</p></details>
<details><summary>Para que serve o <code>except*</code>?</summary><p>Para tratar um <code>ExceptionGroup</code> por tipo: cada bloco <code>except*</code> recebe só as exceções do seu tipo, e o que sobra continua propagando. O <code>except</code> comum trataria o grupo inteiro como uma exceção só.</p></details>
<details><summary>Uma anotação <code>int</code> impede receber <code>str</code> em runtime?</summary><p>Não. O interpretador não checa anotações. O <code>mypy</code> pega o erro antes, se você rodar nele. O runtime só falha se o próprio código falhar.</p></details>
<details><summary>Por que um <code>Any</code> é perigoso numa base tipada?</summary><p>Porque ele é compatível com tudo nos dois sentidos: entra em qualquer lugar e sai como qualquer tipo. Uma função sem anotação devolve <code>Any</code>, e quem usa esse valor deixa de ser conferido sem nenhum aviso, a menos que o <code>--strict</code> esteja ligado.</p></details>
<details><summary>Qual é o equivalente do <code>Any</code> em Java?</summary><p>O tipo cru e o cast não checado. O <code>javac</code> avisa (<code>unchecked</code>), e o erro aparece depois, como <code>ClassCastException</code> na leitura, por causa do apagamento de genéricos. Em Python, sem <code>mypy</code>, nem o aviso existe.</p></details>
</section>

<section aria-labelledby="run-h">
<h2 id="run-h">Rodando o exemplo</h2>
<pre><code>cd python
python3 -m venv .venv &amp;&amp; .venv/bin/pip install -r requirements-dev.txt
.venv/bin/python -m unittest -q
.venv/bin/python -m mypy           # mypy --strict do projeto
.venv/bin/python -m gilpy.demo
python3.15t -m gilpy.demo          # o build sem GIL, se estiver instalado</code></pre>
<p class="nota">Saída real da demo no build com GIL (Python 3.15):</p>
{{saida:python}}
<p class="nota">E no build sem GIL (Python 3.15t):</p>
{{saida:python-ft}}
</section>
</main>
<script>
(function () {
  var gil = true;
  var threads = document.getElementById('b-threads');
  var texto = document.getElementById('texto-gil');
  var btnGil = document.getElementById('btn-gil');
  var btnSem = document.getElementById('btn-sem');

  function render() {
    // Modelo: com GIL, threads ficam perto da referência; sem GIL, perto dos processos.
    threads.style.width = gil ? '100%' : '35%';
    texto.textContent = gil
      ? 'Com GIL: as quatro threads levam o mesmo tempo que a série, e os processos são o caminho para usar vários núcleos.'
      : 'Sem GIL: as threads usam núcleos diferentes e ficam perto dos processos, sem serializar nada entre eles.';
    btnGil.classList.toggle('primario', gil);
    btnSem.classList.toggle('primario', !gil);
  }
  btnGil.addEventListener('click', function () { gil = true; render(); });
  btnSem.addEventListener('click', function () { gil = false; render(); });
  render();
  // Relógio de 10 ms: quantas batidas cabem numa espera de 200 ms, direto ou via to_thread.
  var relogio = document.getElementById('relogio');
  var textoRelogio = document.getElementById('texto-relogio');
  var btnDireto = document.getElementById('btn-direto');
  var btnThread = document.getElementById('btn-thread');
  function renderRelogio(direto) {
    relogio.innerHTML = '';
    var n = direto ? 1 : 20;
    for (var i = 0; i < n; i++) {
      var q = document.createElement('span');
      q.style.cssText = 'width:12px;height:12px;border-radius:3px;background:var(--' + (direto ? 'bad' : 'ok') + ')';
      relogio.appendChild(q);
    }
    textoRelogio.textContent = direto
      ? 'time.sleep direto: o laço parou por 200 ms e o relógio só bateu quando a espera acabou. Todas as outras tarefas esperaram junto.'
      : 'asyncio.to_thread: a espera foi para uma thread do pool, e o relógio bateu cerca de 20 vezes no mesmo intervalo.';
    btnDireto.classList.toggle('primario', direto);
    btnThread.classList.toggle('primario', !direto);
  }
  btnDireto.addEventListener('click', function () { renderRelogio(true); });
  btnThread.addEventListener('click', function () { renderRelogio(false); });
  renderRelogio(true);
})();
</script>
</body>
</html>
