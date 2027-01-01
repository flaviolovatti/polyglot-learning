<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Go: goroutines, select e vazamentos</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=IBM+Plex+Sans:wght@400;500;600&family=JetBrains+Mono:wght@400;600&family=Space+Grotesk:wght@500;700&display=swap">
<style>{{css}}</style>
</head>
<body>
<main>
<header>
{{series}}
<span class="eyebrow">Poliglota · exemplo 01 · concorrência compilada</span>
<h1>Go: goroutines, select e vazamentos</h1>
<p class="lede">O que acontece com uma goroutine que ninguém espera, como <code>select</code> e <code>context</code> explícito evitam isso, e o que o scheduler do Go faz que o da JVM não faz.</p>
</header>

<section aria-labelledby="sim-h">
<h2 id="sim-h">Goroutines presas, ao vivo</h2>
<div class="sim">
<p class="nota">Cada chamada é uma goroutine. Em <code>FirstOfLeaky</code>, as perdedoras enviam para um canal sem leitor e ficam presas. Em <code>FirstOf</code>, o canal tem buffer e o contexto é cancelado no retorno, então nada fica preso. Reiniciar o processo é o único jeito de limpar as presas.</p>
<div class="controles">
  <button id="btn-leaky" class="primario">Rodar FirstOfLeaky (5 chamadas)</button>
  <button id="btn-fixo">Rodar FirstOf (5 chamadas)</button>
  <button id="btn-reiniciar">Reiniciar processo</button>
</div>
<p class="rotulo">em execução agora</p>
<div id="ativas" class="faixa"></div>
<p class="rotulo">presas, sem volta</p>
<div id="presas" class="faixa"></div>
<p id="contagem" class="caixa">goroutines presas: 0</p>
</div>
</section>

<section aria-labelledby="canal-h">
<h2 id="canal-h">Canal <code>nil</code> e <code>default</code>: as duas peças do <code>select</code></h2>
<p>Uma goroutine é uma função rodando de forma concorrente, com uma pilha pequena que cresce quando precisa. O runtime a multiplexa sobre poucas threads do sistema. Um canal é uma fila tipada: sem buffer, envio e recebimento esperam um pelo outro. O <code>select</code> espera vários canais ao mesmo tempo e escolhe um caso pronto.</p>
<p>Dois detalhes do <code>select</code> resolvem problemas de ciclo de vida sem nenhuma biblioteca. Um caso com canal <code>nil</code> nunca é escolhido: <code>Merge</code> zera a variável da entrada que fechou e continua lendo a outra até o fim. E um <code>default</code> torna a operação não bloqueante: <code>TrySend</code> desiste na hora se ninguém estiver lendo.</p>
{{code:go:merge}}
{{code:go:try_send}}
{{saida:go:1}}
</section>

<section aria-labelledby="leak-h">
<h2 id="leak-h">O vazamento: a goroutine não tem dono</h2>
<p>Criar concorrência custa pouco. O que sobra é o ciclo de vida: nada para uma goroutine automaticamente, e uma goroutine esperando num canal que ninguém mais vai usar fica viva para sempre, ocupando memória. A função abaixo pede o primeiro resultado de várias chamadas e parece correta. Cada chamada envia para <code>ch</code>, mas só uma leitura acontece, e as outras ficam bloqueadas no envio.</p>
<p>A correção tem duas partes. O canal tem buffer do tamanho de <code>calls</code>, então todo envio cabe e nenhuma goroutine bloqueia. E o contexto interno é cancelado quando <code>FirstOf</code> retorna, para que cada chamada possa parar mais cedo.</p>
{{code:go:first_of}}
{{saida:go:2}}
<p><strong>Como medir em produção.</strong> Um vazamento não gera erro nem exceção: o sinal é uma contagem que cresce. Desde o Go 1.27, o perfil <code>goroutineleak</code> vem ligado por padrão (no 1.26 ele era experimental, atrás de <code>GOEXPERIMENT=goroutineleakprofile</code>). Ele usa o coletor de lixo para achar goroutines bloqueadas em canais ou locks que nenhuma goroutine viva consegue mais alcançar, e lista onde cada uma parou. Leia com <code>pprof.Lookup("goroutineleak")</code> ou pelo <code>net/http/pprof</code>. Em teste, o <code>goleak</code> faz o mesmo papel de forma mais simples: falha o teste se sobrar goroutine.</p>
</section>

<section aria-labelledby="ctx-h">
<h2 id="ctx-h">O <code>context</code> só chega se cada assinatura o carregar</h2>
<p>O pacote segue dois contratos, escritos no próprio código: quem cria o canal de saída fecha esse canal ao parar de escrever, e todo envio que pode ficar esperando é um <code>select</code> com <code>ctx.Done()</code>. <code>Produce</code> mostra os dois.</p>
{{code:go:produce}}
<p>O cancelamento é um valor passado de mão em mão. A primeira etapa abaixo recebe o <code>ctx</code> e cria um <code>context.Background()</code> no meio do caminho: o cancelamento de quem chamou não chega à espera, e a demo mede isso pelo tempo. A segunda leva o <code>ctx</code> na assinatura, e o cancelamento chega.</p>
{{code:go:contexto_explicito}}
{{saida:go:3}}
</section>

<section aria-labelledby="sched-h">
<h2 id="sched-h">O scheduler interrompe um laço que nunca chama nada</h2>
<p>Desde o Go 1.14, a preempção é assíncrona: o monitor do runtime (<code>sysmon</code>) manda um sinal para a thread de uma goroutine que roda há tempo demais, e o scheduler troca de goroutine mesmo sem nenhuma chamada no laço. A demo prova isso com um único processador lógico: a goroutine gira num laço vazio, e o <code>main</code> só volta a rodar porque foi preemptada. Sem preempção, a demo travaria antes do veredicto, e o timeout do CI pegaria.</p>
{{code:go:preempcao}}
{{saida:go:4}}
</section>

<section aria-labelledby="jvm-h">
<h2 id="jvm-h">Na JVM</h2>
<p><strong>A chamada que prende a thread.</strong> Goroutine e virtual thread usam o mesmo modelo: muitas unidades leves sobre poucas threads do sistema. A diferença aparece quando a unidade leve bloqueia de verdade. No Go, I/O de rede passa pelo <em>netpoller</em> e a goroutine sai da thread enquanto espera. Numa syscall bloqueante ou numa chamada cgo, a goroutine continua presa à thread do sistema (o M), mas o runtime entrega o processador lógico (o P) para outra thread, e as outras goroutines seguem rodando. Na JVM, uma virtual thread numa chamada nativa ou num <code>synchronized</code> antigo fica <em>pinned</em> e leva o carrier junto. O JEP 491 tirou o caso do <code>synchronized</code> no JDK 24, e o pool compensa só em algumas operações bloqueantes. O resto do mecanismo está em <a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-2/04-virtual-threads.html">Virtual threads a fundo (concorrencia-e-desempenho, 04)</a>.</p>
<p><strong>Context explícito e <code>ScopedValue</code>.</strong> O <code>ScopedValue</code> chega sozinho a quem está dentro do escopo; o <code>context.Context</code> só chega se cada assinatura o carregar. A escolha explícita deixa o cancelamento visível na assinatura e fácil de esquecer, como na etapa que cria um <code>Background()</code>. A implícita reduz o ruído de parâmetros e esconde a dependência. O escopo estruturado da JVM está em <a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-2/05-structured-concurrency.html">Structured concurrency e scoped values (concorrencia-e-desempenho, 05)</a>.</p>
<p><strong>Sem dono, sem coleta.</strong> No <code>StructuredTaskScope</code>, uma subtarefa não sobrevive ao escopo que a criou. No Go, nada amarra a goroutine a quem a criou: o dono é uma convenção (o <code>context</code>, o fechamento do canal), e o vazamento é o preço quando a convenção falha.</p>
</section>

<section aria-labelledby="lim-h">
<h2 id="lim-h">Limites</h2>
<ul>
<li>A goroutine não tem identidade acessível, então não há <code>ThreadLocal</code> para guardar contexto. Por isso o <code>context</code> viaja como parâmetro.</li>
<li>O detector de corrida (<code>go test -race</code>) só pega o que de fato roda durante o teste. Ele não prova a ausência de corrida.</li>
<li>O perfil <code>goroutineleak</code> só acha goroutines que ficaram inalcançáveis. Uma goroutine presa num canal que ainda tem referência viva, como um campo global, não aparece nele.</li>
<li>Canal com buffer evita o bloqueio do <code>FirstOf</code>, mas em geral esconde a latência e pode fazer a memória crescer se o consumidor atrasar.</li>
</ul>
</section>

<section aria-labelledby="near-h">
<h2 id="near-h">Vizinhos</h2>
<ul>
<li><a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-2/04-virtual-threads.html">Virtual threads a fundo (concorrencia-e-desempenho, 04)</a>: virtual threads e pinning.</li>
<li><a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-2/05-structured-concurrency.html">Structured concurrency e scoped values (concorrencia-e-desempenho, 05)</a>: escopo estruturado e <code>ScopedValue</code>.</li>
<li><a href="https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-1/02-producer-consumer.html">Producer-Consumer (concorrencia-e-desempenho, 02)</a>: produtor e consumidor, o padrão por trás do <code>Produce</code>.</li>
<li><a href="03-kotlin-suspend.html">03 · Kotlin</a>: o cancelamento cooperativo do outro lado, com escopo de corrotina.</li>
<li><a href="../dinamica/04-typescript-node.html">04 · TypeScript</a>: onde um laço síncrono segura o event loop inteiro, sem preempção.</li>
</ul>
</section>

<section aria-labelledby="mkt-h">
<h2 id="mkt-h">Como o mercado usa</h2>
<div class="cases">
<div class="case"><span class="who">Uber</span><h3>goleak nos testes</h3><p>A Uber publicou o <a href="https://github.com/uber-go/goleak">goleak</a>, que falha um teste quando sobram goroutines depois dele. Basta um <code>goleak.VerifyNone(t)</code> ou um <code>VerifyTestMain</code> no pacote para pegar o vazamento no CI, antes que vire memória crescendo em produção.</p></div>
<div class="case"><span class="who">Kubernetes</span><h3>Context de ponta a ponta</h3><p>Os clientes do Kubernetes recebem um <code>context.Context</code> em cada chamada à API. O prazo e o cancelamento de quem chama atravessam o cliente até a requisição HTTP, no mesmo modelo explícito da etapa que repassa o <code>ctx</code>.</p></div>
<div class="case"><span class="who">Go</span><h3>Perfil de vazamento no runtime</h3><p>O próprio Go passou a achar vazamentos sem biblioteca: o perfil <code>goroutineleak</code> nasceu experimental no 1.26 e veio ligado no 1.27, legível pelo mesmo <code>pprof</code> que os serviços já expõem.</p></div>
</div>
<p class="nota">Para ler: a documentação do pacote <a href="https://pkg.go.dev/context"><code>context</code></a>, o artigo <a href="https://go.dev/blog/pipelines">Go Concurrency Patterns: Pipelines and cancellation</a> e as notas de release do Go 1.14 (preempção assíncrona).</p>
</section>

<section aria-labelledby="iv-h">
<h2 id="iv-h">Perguntas que aparecem em entrevista</h2>
<details><summary>Por que um canal sem buffer pode vazar goroutines?</summary><p>Porque o envio bloqueia até alguém receber. Se a única leitura já aconteceu, as outras goroutines ficam paradas no envio para sempre, e nada as acorda.</p></details>
<details><summary>O que um caso com canal <code>nil</code> faz num <code>select</code>?</summary><p>Nunca é escolhido. É o jeito de desligar uma entrada que fechou sem sair do laço, como no <code>Merge</code>: a variável vira <code>nil</code> e o <code>select</code> passa a esperar só pela outra.</p></details>
<details><summary>O que um <code>select</code> com <code>default</code> muda?</summary><p>Torna a operação não bloqueante: se nenhum caso estiver pronto, o <code>default</code> roda na hora. Serve para envios opcionais, como no <code>TrySend</code>. Num laço, também vira uma espera ativa que gasta CPU.</p></details>
<details><summary>Por que o <code>context</code> é o primeiro parâmetro e não um campo da struct?</summary><p>Porque ele pertence à chamada, não ao objeto: cada requisição tem seu prazo e seu cancelamento. Guardado num campo, ele sobrevive à chamada e mistura o cancelamento de uma requisição com o de outra.</p></details>
<details><summary>Um laço de CPU sem chamadas trava o programa?</summary><p>Em Go moderno, não: desde o 1.14 o scheduler preempta goroutines de forma assíncrona. A demo prova isso com <code>GOMAXPROCS(1)</code>. Compare com o 04, onde um laço síncrono segura o event loop do Node inteiro.</p></details>
<details><summary>O que acontece com as outras goroutines quando uma faz uma chamada cgo demorada?</summary><p>A goroutine fica presa à thread do sistema durante a chamada, mas o runtime entrega o processador lógico para outra thread, e as outras goroutines continuam. O custo é uma thread a mais do sistema por chamada bloqueada.</p></details>
<details><summary>Como achar um vazamento de goroutine?</summary><p>Em teste, com o <code>goleak</code>. Em produção, pela contagem de goroutines no <code>pprof</code> ao longo do tempo e, desde o Go 1.27, pelo perfil <code>goroutineleak</code>, que lista as goroutines bloqueadas que ninguém mais alcança.</p></details>
</section>

<section aria-labelledby="run-h">
<h2 id="run-h">Rodando o exemplo</h2>
<pre><code>cd go
go vet ./...
go test -race -count=1 ./...
go run ./cmd/demo</code></pre>
<p class="nota">Saída real da demo nesta execução:</p>
{{saida:go}}
</section>
</main>
<script>
(function () {
  var presas = 0;
  var ativasEl = document.getElementById('ativas');
  var presasEl = document.getElementById('presas');
  var contagem = document.getElementById('contagem');
  var botoes = [document.getElementById('btn-leaky'), document.getElementById('btn-fixo')];

  function faixa(el, n, cls) {
    el.innerHTML = '';
    for (var i = 0; i < Math.min(n, 60); i++) {
      var s = document.createElement('span');
      s.className = 'dot ' + cls;
      el.appendChild(s);
    }
  }

  function render(ativas) {
    faixa(ativasEl, ativas, 'ativa');
    faixa(presasEl, presas, 'viva');
    contagem.textContent = 'goroutines presas: ' + presas + (presas > 60 ? ' (mostrando 60)' : '');
  }

  function rodar(modo) {
    botoes.forEach(function (b) { b.disabled = true; });
    render(5);
    setTimeout(function () {
      if (modo === 'leaky') presas += 4; // as perdedoras ficam presas no envio
      render(0);
      botoes.forEach(function (b) { b.disabled = false; });
    }, 700);
  }

  document.getElementById('btn-leaky').addEventListener('click', function () { rodar('leaky'); });
  document.getElementById('btn-fixo').addEventListener('click', function () { rodar('fixo'); });
  document.getElementById('btn-reiniciar').addEventListener('click', function () { presas = 0; render(0); });
  render(0);
})();
</script>
</body>
</html>
