<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Caderno Poliglota</title>
<meta name="description" content="Caderno poliglota: 5 exemplos em Go, Rust, Kotlin, TypeScript e Python sobre o que muda quando o runtime ou o sistema de tipos é outro, sempre em contraste com a JVM, cada um com demo executável que confere o que a página afirma e página com simulador.">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=IBM+Plex+Sans:wght@400;500;600&family=JetBrains+Mono:wght@400;600&family=Space+Grotesk:wght@500;700&display=swap">
<style>{{css}}
main { max-width: 820px; gap: 44px; }
header p { color: var(--muted); max-width: 64ch; }
</style>
</head>
<body>
<main>
  <header>
    <h1>Caderno Poliglota</h1>
    <p class="lede">O mesmo problema, em outros runtimes: o que vira erro de compilação, o que vira convenção e o que o runtime faz por você. Sempre em contraste com a JVM.</p>
    <p>Cada exemplo tem uma demo executável na própria linguagem (Go, Rust, Kotlin, TypeScript e Python), que imprime cada afirmação com <code>OK</code> ou <code>FALHA</code>, e uma página com simulador, o código marcado, a comparação com a JVM e perguntas de entrevista. O padrão de cada exemplo aparece só como veículo, com link para o caderno onde ele mora.</p>
    <p>Este é um de nove cadernos. A <a href="https://flaviolovatti.github.io/">Trilha dos cadernos</a> diz por onde começar e onde um continua o outro.</p>
  </header>

  <section aria-labelledby="cmp-h">
    <h2 id="cmp-h">Mesmo problema, seis respostas</h2>
    <p class="nota">Uma linha por linguagem, e a JVM como referência. Cada célula responde à pergunta da coluna: quem garante, o compilador, o runtime ou a convenção de quem escreve o código.</p>
    <div class="table-wrap">
    <table>
    <thead><tr><th>Linguagem</th><th>Tarefas leves</th><th>Cancelamento</th><th>Corrida de dados</th><th>Tipos em runtime</th></tr></thead>
    <tbody>
    <tr><td><a href="compilada/01-go-goroutines.html">Go</a></td><td>Goroutine, scheduler M:N; sem dono se ninguém a espera</td><td>Convenção: o <code>context</code> precisa ser repassado</td><td>Convenção e race detector; não é provado</td><td>Interfaces carregam o tipo concreto em runtime</td></tr>
    <tr><td><a href="compilada/02-rust-ownership.html">Rust</a></td><td>Threads do sistema; <code>async</code> sem runtime embutido (o executor é uma biblioteca)</td><td>Sem cancelamento embutido nas threads; um <code>Future</code> para quando deixa de ser consultado</td><td>Recusada pelo compilador, também através de um <code>.await</code></td><td>Sem reflexão; <code>dyn Any</code> guarda só o id do tipo</td></tr>
    <tr><td><a href="compilada/03-kotlin-suspend.html">Kotlin</a></td><td>Coroutine como máquina de estados do compilador</td><td>Cooperativo; exige <code>ensureActive</code></td><td>Convenção; o compilador não rastreia estado compartilhado</td><td>Classes existem (JVM); genéricos apagados, exceto <code>reified</code> em função <code>inline</code></td></tr>
    <tr><td><a href="dinamica/04-typescript-node.html">TypeScript e Node</a></td><td>Event loop de uma thread; I/O sem thread por chamada</td><td>Convenção, via <code>AbortSignal</code></td><td>Não existe numa thread; <code>worker_threads</code> não compartilham heap</td><td>Tipos somem, e o Node roda <code>.ts</code> sem checá-los; validação na borda é obrigatória</td></tr>
    <tr><td><a href="dinamica/05-python-gil.html">Python</a></td><td><code>asyncio</code> para I/O; threads em paralelo só no build sem GIL</td><td>Convenção; <code>asyncio</code> cancela na espera</td><td>Convenção; o GIL não torna operações compostas atômicas</td><td>Anotações opcionais; <code>mypy</code> verifica por fora</td></tr>
    <tr><td>JVM (Java)</td><td>Virtual threads sobre carriers; pinning em chamadas nativas</td><td><code>Thread.interrupt</code> e escopos estruturados</td><td>Convenção, com o modelo de memória</td><td>Tipos existem; sealed e <code>instanceof</code> funcionam</td></tr>
    </tbody>
    </table>
    </div>
    <p class="aviso-celular nota">No celular, a tabela rola para o lado dentro do quadro.</p>
  </section>

  <nav class="filters" aria-label="Filtrar por grupo">
    <button type="button" data-g="" aria-pressed="true">Todos <span class="n">5</span></button>
    <button type="button" class="g-cp" data-g="cp" aria-pressed="false">Concorrência compilada <span class="n">3</span></button>
    <button type="button" class="g-dn" data-g="dn" aria-pressed="false">Runtimes dinâmicos <span class="n">2</span></button>
  </nav>

  <section aria-label="Exemplos em ordem crescente">
    <p class="count" id="count" aria-live="polite">5 exemplos</p>
    <ol id="list">
      <li data-g="cp"><a class="item g-cp" href="compilada/01-go-goroutines.html"><span class="num">01</span><span class="name">Go: goroutines, select e vazamentos</span><span class="tag">Concorrência compilada</span><span class="desc">Goroutine sem dono que vaza para sempre, canal nil e default no select, o context que só chega se cada assinatura o carregar, preempção de um laço sem chamadas e a syscall que prende a thread, em contraste com o pinning.</span><span class="pkg">go/</span></a></li>
      <li data-g="cp"><a class="item g-cp" href="compilada/02-rust-ownership.html"><span class="num">02</span><span class="name">Rust: ownership e Send/Sync</span><span class="tag">Concorrência compilada</span><span class="desc">Quatro corridas que o compilador recusa, o Rc que não atravessa um .await, RefCell e lock envenenado como a regra levada ao runtime, e o deadlock que compila.</span><span class="pkg">rust/ownership/</span></a></li>
      <li data-g="cp"><a class="item g-cp" href="compilada/03-kotlin-suspend.html"><span class="num">03</span><span class="name">Kotlin: suspend, cancelamento e escopo estruturado</span><span class="tag">Concorrência compilada</span><span class="desc">A máquina de estados que o compilador gera, conferida no bytecode, o laço que ignora o cancelamento, o catch que o engole, a limpeza com NonCancellable, Thread.sleep × delay numa thread só e a falha de um filho: coroutineScope cancela os irmãos, supervisorScope não.</span><span class="pkg">kotlin/</span></a></li>
      <li data-g="dn"><a class="item g-dn" href="dinamica/04-typescript-node.html"><span class="num">04</span><span class="name">TypeScript e Node: event loop e tipos apagados</span><span class="tag">Runtimes dinâmicos</span><span class="desc">A ordem entre nextTick, promessas e timers, o laço síncrono que atrasa tudo, o as que não valida, o parser na borda, o tipo com marca, a tipagem estrutural e o Node rodando .ts com erro de tipo.</span><span class="pkg">typescript/</span></a></li>
      <li data-g="dn"><a class="item g-dn" href="dinamica/05-python-gil.html"><span class="num">05</span><span class="name">Python: GIL, processos, asyncio e tipagem gradual</span><span class="tag">Runtimes dinâmicos</span><span class="desc">A mesma conta de CPU em threads e processos, com GIL e no build sem GIL, o asyncio (mil esperas numa thread, a cor da função, TaskGroup com except*), a anotação que o runtime não checa e o Any que atravessa uma função tipada.</span><span class="pkg">python/</span></a></li>
    </ol>
  </section>
</main>
<script>
(() => {
  const buttons = [...document.querySelectorAll('.filters button')];
  const items = [...document.querySelectorAll('#list li')];
  const count = document.getElementById('count');
  function apply(g) {
    let n = 0;
    for (const li of items) { const show = !g || li.dataset.g === g; li.hidden = !show; if (show) n++; }
    for (const b of buttons) b.setAttribute('aria-pressed', String(b.dataset.g === g));
    count.textContent = n + (n === 1 ? ' exemplo' : ' exemplos');
    try { if (g) history.replaceState(null, '', '#' + g); else history.replaceState(null, '', location.pathname); } catch (e) {}
  }
  for (const b of buttons) b.addEventListener('click', () => apply(b.getAttribute('aria-pressed') === 'true' && b.dataset.g ? '' : b.dataset.g));
  const h = location.hash.slice(1);
  if (buttons.some(b => b.dataset.g === h && h)) apply(h);
})();
</script>
</body>
</html>
