<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>TypeScript e Node: event loop e tipos apagados</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=IBM+Plex+Sans:wght@400;500;600&family=JetBrains+Mono:wght@400;600&family=Space+Grotesk:wght@500;700&display=swap">
<style>{{css}}</style>
</head>
<body>
<main>
<header>
{{series}}
<span class="eyebrow">Poliglota · exemplo 04 · runtimes dinâmicos</span>
<h1>TypeScript e Node: event loop e tipos apagados</h1>
<p class="lede">O que roda quando, numa thread só, e o que o sistema de tipos garante depois que o código vira JavaScript, ou quando o Node roda o <code>.ts</code> direto.</p>
</header>

<section aria-labelledby="sim-h">
<h2 id="sim-h">As filas de um ciclo do event loop, ao vivo</h2>
<div class="sim">
<p class="nota">Agende callbacks em cada fila e rode um ciclo. Primeiro o código síncrono termina; depois o Node esvazia <code>nextTick</code>, depois as promessas, e só então passa à fase dos timers. Um bloqueio síncrono atrasa tudo o que vem depois dele.</p>
<div class="controles">
  <button id="ag-tick">+ nextTick</button>
  <button id="ag-promise">+ Promise.then</button>
  <button id="ag-timer">+ setTimeout 0</button>
  <button id="ag-bloq">+ bloqueio de 150 ms</button>
  <button id="ciclo" class="primario">Rodar um ciclo</button>
  <button id="limpar">Limpar</button>
</div>
<div class="grid2">
  <div><p class="rotulo">filas agendadas</p><div id="filas" class="caixa"></div></div>
  <div><p class="rotulo">ordem de execução</p><div id="log" class="caixa"></div></div>
</div>
</div>
</section>

<section aria-labelledby="loop-h">
<h2 id="loop-h">Uma thread, e as microtasks depois de cada callback</h2>
<p>O Node roda o seu JavaScript numa thread só, dentro de um <em>event loop</em>. O loop passa por fases (timers, I/O, <code>setImmediate</code>, fechamento), e cada fase executa os callbacks da sua fila. <strong>Depois de cada callback</strong>, o Node esvazia a fila do <code>process.nextTick</code> e depois a de promessas (as microtasks), antes do próximo callback. Desde o Node 11 é assim; antes, as microtasks esperavam o fim da fase.</p>
<p>O código abaixo fixa a ordem observada. Ele agenda o trabalho a partir de <code>setImmediate</code>, e não direto do fluxo principal, porque a ordem entre <code>nextTick</code> e promessa muda conforme o ponto em que o agendamento acontece.</p>
{{code:typescript:ordem}}
<p>A segunda função prova o "depois de cada callback": dois timers da mesma fase ficam intercalados com as promessas que cada um agenda.</p>
{{code:typescript:por_callback}}
{{saida:typescript:1}}
</section>

<section aria-labelledby="bloq-h">
<h2 id="bloq-h">Um laço síncrono segura o processo inteiro</h2>
<p>Enquanto um callback roda, nenhum outro roda: nem timers, nem respostas de I/O, nem as outras requisições do servidor. Uma chamada síncrona de 150 ms atrasa um timer de 0 ms em pelo menos 100 ms, como o primeiro bloco mostrou.</p>
{{code:typescript:bloqueio}}
<p>Para CPU pesada, <code>worker_threads</code> cria outra instância do V8, com loop e heap próprios. Os dados vão por mensagem, copiados, ou por <code>SharedArrayBuffer</code> quando é preciso compartilhar memória; o paralelismo existe, mas cada worker é um mundo à parte, e não uma thread que enxerga os objetos da principal.</p>
</section>

<section aria-labelledby="borda-h">
<h2 id="borda-h">O tipo some na borda: <code>as</code> × parser</h2>
<p>O TypeScript acrescenta um sistema de tipos que existe só na compilação. Quando o código vira JavaScript, os tipos somem: nada no runtime sabe que uma <code>string</code> era um <code>PaymentId</code>. Sobre um valor <code>unknown</code> ou <code>any</code>, que é o caso de tudo o que chega da rede, uma asserção <code>as</code> aceita qualquer forma e não checa nada. Entre tipos que não se sobrepõem, o compilador recusa o <code>as</code> direto, e o código precisa de <code>as unknown as</code>, o que já denuncia a mentira.</p>
<div class="sim">
<p class="nota">Escolha um valor. O <code>as</code> aceita qualquer coisa e o código segue com o valor errado. O <code>parseEvent</code> recusa o que não atende ao contrato.</p>
<div class="controles" id="valores"></div>
<div class="grid2">
  <div><p class="rotulo">com <code>as</code></p><div id="com-as" class="caixa"></div></div>
  <div><p class="rotulo">com <code>parseEvent</code></p><div id="com-parse" class="caixa"></div></div>
</div>
</div>
<p>A entrada passa por uma função que recebe <code>unknown</code> e devolve um resultado: valor válido ou erro. Dentro dela, o tipo deixa de ser uma promessa do compilador e vira checagem de fato. O <code>PaymentId</code> é um tipo com marca: só <code>toPaymentId</code> produz um, e uma string comum não é aceita onde ele é esperado.</p>
{{code:typescript:marca}}
{{code:typescript:parser}}
{{saida:typescript:2}}
</section>

<section aria-labelledby="uniao-h">
<h2 id="uniao-h">Exaustividade e forma: garantias que valem só na compilação</h2>
<p>A união discriminada diz ao compilador quais casos existem. A função <code>describe</code> é exaustiva: se uma variante nova for adicionada, o <code>never</code> do <code>default</code> deixa de ser aceito e o build quebra.</p>
{{code:typescript:uniao}}
<p>A tipagem é estrutural: um tipo que tem a forma certa serve, mesmo sem declarar que implementa nada. Em Java, a compatibilidade depende de declaração explícita (<code>implements</code>).</p>
{{code:typescript:forma}}
{{saida:typescript:3}}
</section>

<section aria-labelledby="apag-h">
<h2 id="apag-h">O Node roda <code>.ts</code> sem checar os tipos</h2>
<p>O Node atual executa um arquivo <code>.ts</code> direto: ele apaga as anotações (<em>type stripping</em>, ligado por padrão desde o Node 23.6 e o 22.18) e roda o JavaScript que sobra. Apagar não é checar. O arquivo abaixo tem um erro de tipo que o <code>tsc</code> recusa; o Node o roda assim mesmo, e o JavaScript converte <code>"21" * 2</code> em <code>42</code>.</p>
{{code:typescript:apagado}}
<p>A demo roda o arquivo nos dois e confere os dois resultados:</p>
{{code:typescript:roda_sem_checar}}
{{saida:typescript:4}}
<p>O apagamento só funciona com sintaxe que some sem deixar código: <code>enum</code>, <code>namespace</code> com valores e propriedades declaradas no construtor geram JavaScript, e o Node recusa esses arquivos sem a opção de transformação. A opção <code>erasableSyntaxOnly</code> do <code>tsconfig</code> faz o <code>tsc</code> recusar essa sintaxe também. Na prática, o <code>tsc --noEmit</code> continua no CI, e o Node só pula a etapa de gerar JavaScript.</p>
</section>

<section aria-labelledby="jvm-h">
<h2 id="jvm-h">Na JVM</h2>
<p><strong>O tipo existe em runtime.</strong> Um tipo selado em Java também é conferido pelo compilador, e um <code>instanceof</code> ou um <em>pattern matching</em> sobre ele funciona sem ajuda extra; um <code>.class</code> com erro de tipo nem chega a existir, porque o <code>javac</code> não gera bytecode. Em TypeScript, o tipo some e a validação na borda passa a ser obrigatória, e não uma boa prática. O lado JVM dos tipos com variantes está em <a href="https://flaviolovatti.github.io/design-pattern-learning/idioms/55-algebraic-data-types.html">Tipos algébricos (sealed, records e switch) (design-pattern-learning, 55)</a>, e o que o <code>parseEvent</code> faz com campos que não conhece está em <a href="https://flaviolovatti.github.io/design-pattern-learning/api/50-tolerant-reader.html">Tolerant Reader e evolução de API (design-pattern-learning, 50)</a>.</p>
<p><strong>Um event loop só contra virtual threads.</strong> O primeiro não tem paralelismo de CPU e atrasa tudo quando bloqueia; uma virtual thread que bloqueia segura só a própria execução, e as outras seguem nos carriers (<a href="https://flaviolovatti.github.io/modern-java-learning/concorrencia/01-virtual-threads.html">Virtual threads a fundo (modern-java-learning, 01)</a>). Em troca, o event loop dispensa locks: numa thread só, não há corrida entre dois callbacks.</p>
</section>

<section aria-labelledby="lim-h">
<h2 id="lim-h">Limites</h2>
<ul>
<li>A ordem entre <code>setTimeout(0)</code> e <code>setImmediate</code> no módulo principal não é especificada. Por isso a demo não afirma nada sobre ela.</li>
<li>A exaustividade vale enquanto o dado fica dentro do sistema de tipos. Um JSON recebido de fora não passa por ela sem o parser.</li>
<li><code>any</code> desliga o compilador naquele trecho e se espalha pelo código que o usa; <code>unknown</code> obriga a checar antes de usar.</li>
<li>Rodar <code>.ts</code> direto no Node não substitui o <code>tsc</code>: sem o <code>tsc --noEmit</code> no CI, um erro de tipo vai para produção.</li>
</ul>
</section>

<section aria-labelledby="near-h">
<h2 id="near-h">Vizinhos</h2>
<ul>
<li><a href="https://flaviolovatti.github.io/design-pattern-learning/idioms/55-algebraic-data-types.html">Tipos algébricos (sealed, records e switch) (design-pattern-learning, 55)</a>: tipos com variantes do lado da JVM, onde o tipo existe em runtime.</li>
<li><a href="https://flaviolovatti.github.io/design-pattern-learning/api/50-tolerant-reader.html">Tolerant Reader e evolução de API (design-pattern-learning, 50)</a>: ler um dado que tem campos que você não conhece.</li>
<li><a href="https://flaviolovatti.github.io/modern-java-learning/concorrencia/01-virtual-threads.html">Virtual threads a fundo (modern-java-learning, 01)</a>: virtual threads e o contraste com um event loop só.</li>
<li><a href="../dinamica/05-python-gil.html">05 · Python</a>: outro sistema de tipos que só existe fora do runtime.</li>
</ul>
</section>

<section aria-labelledby="mkt-h">
<h2 id="mkt-h">Como o mercado usa</h2>
<div class="cases">
<div class="case"><span class="who">npm</span><h3>ReDoS: o bloqueio escondido numa regex</h3><p>Uma expressão regular com backtracking catastrófico é um laço síncrono que o autor não vê. Pacotes muito usados do npm já receberam alertas de ReDoS, como o <code>semver</code> (CVE-2022-25883): uma entrada maliciosa ocupa a thread, e o servidor inteiro para de responder.</p></div>
<div class="case"><span class="who">Validação na borda</span><h3>O tipo derivado do schema</h3><p>Bibliotecas de schema como Zod e Valibot invertem a ordem: o schema é escrito primeiro, valida em runtime, e o tipo estático sai dele (<code>z.infer</code>). É o <code>parseEvent</code> desta página como padrão de mercado.</p></div>
<div class="case"><span class="who">Node, Deno e Bun</span><h3>TypeScript sem etapa de build</h3><p>Os três runtimes executam <code>.ts</code> direto, apagando os tipos. O TypeScript respondeu com a opção <code>erasableSyntaxOnly</code>, e a checagem de tipos virou uma etapa separada, feita pelo editor e pelo CI.</p></div>
</div>
<p class="nota">Para ler: o guia do Node sobre <a href="https://nodejs.org/en/learn/asynchronous-work/event-loop-timers-and-nexttick">event loop, timers e nextTick</a>, o guia <a href="https://nodejs.org/en/learn/asynchronous-work/dont-block-the-event-loop">não bloqueie o event loop</a>, a documentação de <a href="https://nodejs.org/api/typescript.html">TypeScript no Node</a> e o capítulo <a href="https://www.typescriptlang.org/docs/handbook/type-compatibility.html">Type Compatibility</a> do Handbook.</p>
</section>

<section aria-labelledby="iv-h">
<h2 id="iv-h">Perguntas que aparecem em entrevista</h2>
<details><summary>Em que ordem rodam <code>process.nextTick</code>, uma promessa e um <code>setTimeout(0)</code>?</summary><p>O código síncrono termina; depois roda a fila do <code>nextTick</code>, depois a de promessas, e o timer só na fase de timers. As duas primeiras filas são esvaziadas de novo depois de cada callback, então uma promessa agendada dentro de um timer roda antes do próximo timer.</p></details>
<details><summary>Quando um bloqueio síncrono atrasa uma resposta HTTP?</summary><p>Sempre que o trabalho síncrono ocupa o loop. Nenhuma outra fila roda enquanto isso, então timers e callbacks de I/O atrasam pelo tempo do bloqueio, e todas as requisições do processo sentem.</p></details>
<details><summary>Como rodar CPU pesada num servidor Node sem travar o loop?</summary><p>Tirando o trabalho da thread principal: <code>worker_threads</code> (outro V8, com loop e heap próprios, dados por mensagem ou <code>SharedArrayBuffer</code>), um processo separado ou um serviço à parte. Quebrar o trabalho em pedaços com <code>setImmediate</code> também devolve o loop entre um pedaço e outro.</p></details>
<details><summary>Por que <code>as</code> não valida nada?</summary><p>Porque ele é só uma instrução ao compilador. O JavaScript gerado não contém nenhuma checagem, e o valor segue com o formato que tiver. Sobre <code>unknown</code> ou <code>any</code>, ele aceita qualquer forma.</p></details>
<details><summary>O que é um tipo com marca e para que serve?</summary><p>É um tipo que é uma string com uma propriedade fantasma, só para o compilador. Ele impede que uma string comum seja usada onde se espera um id validado, sem custo no runtime.</p></details>
<details><summary>Por que um sealed em Java dispensa o parser, e uma união discriminada em TypeScript não?</summary><p>Porque em Java o tipo existe em runtime: um objeto só é de uma variante se foi construído como ela, e o <code>instanceof</code> confere. Em TypeScript, a união é só uma descrição para o compilador; o objeto que chega da rede pode ter qualquer forma, e só um parser descobre.</p></details>
<details><summary>Se o Node roda <code>.ts</code>, ainda preciso do <code>tsc</code>?</summary><p>Sim. O Node só apaga as anotações e roda o resto, como a demo mostra com o <code>"21" * 2</code>. Quem checa é o <code>tsc --noEmit</code>, no editor e no CI.</p></details>
</section>

<section aria-labelledby="run-h">
<h2 id="run-h">Rodando o exemplo</h2>
<pre><code>cd typescript
nvm use            # lê .nvmrc (Node 26)
npm ci
npm test
npm run demo
node apagamento/dobro.ts   # roda, apesar do erro de tipo</code></pre>
<p class="nota">Saída real da demo nesta execução:</p>
{{saida:typescript}}
</section>
</main>
<script>
(function () {
  var filas = { tick: 0, promessa: 0, timer: 0, bloqueio: 0 };
  var logEl = document.getElementById('log');
  var filasEl = document.getElementById('filas');
  var log = [];

  function renderFilas() {
    filasEl.innerHTML =
      'nextTick: ' + filas.tick + '<br>promessas: ' + filas.promessa +
      '<br>timers: ' + filas.timer + (filas.bloqueio ? '<br>bloqueio antes do ciclo: 150 ms' : '');
  }
  function renderLog() {
    logEl.innerHTML = log.length ? log.join('<br>') : 'Nenhum ciclo rodou ainda.';
  }

  document.getElementById('ag-tick').addEventListener('click', function () { filas.tick++; renderFilas(); });
  document.getElementById('ag-promise').addEventListener('click', function () { filas.promessa++; renderFilas(); });
  document.getElementById('ag-timer').addEventListener('click', function () { filas.timer++; renderFilas(); });
  document.getElementById('ag-bloq').addEventListener('click', function () { filas.bloqueio = 1; renderFilas(); });

  document.getElementById('ciclo').addEventListener('click', function () {
    log = [];
    var n;
    for (n = 0; n < filas.tick; n++) log.push('nextTick');
    for (n = 0; n < filas.promessa; n++) log.push('promessa');
    if (filas.bloqueio) log.push('bloqueio de 150 ms (nada mais roda)');
    for (n = 0; n < filas.timer; n++) log.push('timer' + (filas.bloqueio ? ' (atrasado pelo bloqueio)' : ''));
    if (!filas.tick && !filas.promessa && !filas.timer && !filas.bloqueio) log.push('filas vazias');
    filas = { tick: 0, promessa: 0, timer: 0, bloqueio: 0 };
    renderFilas();
    renderLog();
  });
  document.getElementById('limpar').addEventListener('click', function () {
    filas = { tick: 0, promessa: 0, timer: 0, bloqueio: 0 };
    log = [];
    renderFilas(); renderLog();
  });
  renderFilas(); renderLog();

  // Tipo em compilação × validação em runtime.
  var valores = [
    { rotulo: 'valor válido (1000)', raw: { type: 'payment.succeeded', id: 'pay_abc12345', amountCents: 1000 } },
    { rotulo: 'valor negativo (-5)', raw: { type: 'payment.succeeded', id: 'pay_abc12345', amountCents: -5 } },
    { rotulo: 'id mal formado', raw: { type: 'payment.succeeded', id: 'nope', amountCents: 10 } },
    { rotulo: 'texto no lugar do número', raw: { type: 'payment.succeeded', id: 'pay_abc12345', amountCents: 'mil' } }
  ];
  var box = document.getElementById('valores');
  var comAs = document.getElementById('com-as');
  var comParse = document.getElementById('com-parse');
  valores.forEach(function (v, i) {
    var b = document.createElement('button');
    b.textContent = v.rotulo;
    b.addEventListener('click', function () {
      Array.prototype.forEach.call(box.children, function (x) { x.classList.remove('primario'); });
      b.classList.add('primario');
      var amount = v.raw.amountCents;
      var aceito = amount > 0 && typeof amount === 'number';
      comAs.innerHTML = 'O compilador aceita. O código segue com <code>amountCents = ' + JSON.stringify(amount) + '</code>' +
        (aceito ? '' : ' <span class="bad">— valor inválido circulando como se fosse válido</span>');
      var idOk = /^pay_[a-z0-9]{8,}$/.test(v.raw.id);
      var amountOk = typeof amount === 'number' && Number.isInteger(amount) && amount > 0;
      if (!idOk) comParse.innerHTML = '<span class="bad">rejeitado</span>: id inválido';
      else if (!amountOk) comParse.innerHTML = '<span class="bad">rejeitado</span>: amountCents deve ser um inteiro positivo';
      else comParse.innerHTML = '<span class="ok">aceito</span>, e o valor vira um PaymentEvent tipado';
    });
    box.appendChild(b);
    if (i === 0) b.click();
  });
})();
</script>
</body>
</html>
