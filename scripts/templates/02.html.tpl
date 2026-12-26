<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Rust: ownership e Send/Sync</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=IBM+Plex+Sans:wght@400;500;600&family=JetBrains+Mono:wght@400;600&family=Space+Grotesk:wght@500;700&display=swap">
<style>{{css}}</style>
</head>
<body>
<main>
<header>
{{series}}
<span class="eyebrow">Poliglota · exemplo 02 · concorrência compilada</span>
<h1>Rust: ownership e Send/Sync</h1>
<p class="lede">Quais bugs de concorrência o compilador recusa antes de rodar, inclusive através de um <code>.await</code>, e o que continua sendo responsabilidade sua.</p>
</header>

<section aria-labelledby="sim-h">
<h2 id="sim-h">O que o compilador decide, e o que fica para o runtime</h2>
<div class="sim">
<p class="nota">Escolha um caso. À esquerda, o que o compilador responde; à direita, o que acontece depois que o código compila.</p>
<div class="controles" id="casos"></div>
<div class="grid2">
  <div><p class="rotulo">compilação</p><div id="compila" class="caixa"></div></div>
  <div><p class="rotulo">execução</p><div id="execucao" class="caixa"></div></div>
</div>
</div>
</section>

<section aria-labelledby="recusa-h">
<h2 id="recusa-h">Quatro programas que o compilador recusa</h2>
<p>Cada valor em Rust tem um dono. Mover um valor transfere a propriedade, e usar o valor depois disso é erro de compilação. Empréstimos seguem uma regra: muitas referências imutáveis ou uma mutável, nunca as duas. Sobre isso, duas <em>traits</em> automáticas dizem o que pode cruzar threads: <code>Send</code> é o que pode ser movido para outra thread, e <code>Sync</code> é o que pode ser referenciado de várias threads ao mesmo tempo. Uma corrida de dados exige compartilhar e escrever ao mesmo tempo, e isso, sem sincronização, não compila.</p>
<p>Os quatro primeiros exemplos abaixo são <code>compile_fail</code>: o <code>rustdoc</code> verifica que cada um <em>não compila</em>, e o teste falha se algum passar a compilar. Os dois últimos são o contraste: compilam, e o teste confirma.</p>
{{code:rust:compile_fail}}
</section>

<section aria-labelledby="pool-h">
<h2 id="pool-h">Um pool de workers que compila</h2>
<p>O código correto usa <code>Arc&lt;Mutex&lt;Receiver&gt;&gt;</code>. O <code>Receiver</code> é <code>Send</code>, mas não <code>Sync</code>, então precisa de um mutex para ser compartilhado entre os workers. <code>thread::scope</code> deixa as threads usarem dados da pilha sem copiar, porque o escopo garante que elas terminam antes.</p>
{{code:rust:process_all}}
{{saida:rust:1}}
</section>

<section aria-labelledby="await-h">
<h2 id="await-h">O <code>Send</code> através de um <code>.await</code></h2>
<p>Um <code>async</code> em Rust é uma máquina de estados gerada pelo compilador, como a <code>suspend</code> do Kotlin: o que está vivo numa pausa vira campo do <code>Future</code>. Um executor que move tarefas entre threads, como o <code>tokio::spawn</code>, exige que o <code>Future</code> seja <code>Send</code>, e o compilador confere isso campo a campo. É onde mais gente encontra o <code>Send</code> na prática.</p>
{{code:rust:send_await}}
<p>O tamanho do <code>Future</code> mostra a máquina de estados sem precisar de executor: o buffer que atravessa a pausa vira parte dele, e o que é solto antes não.</p>
{{code:rust:futuro_maquina}}
{{saida:rust:5}}
</section>

<section aria-labelledby="runtime-h">
<h2 id="runtime-h">Quando a regra vai para o runtime: <code>RefCell</code> e lock envenenado</h2>
<p>O <code>RefCell</code> leva a mesma regra de empréstimo para a execução. Ele não recusa o código na compilação: recusa o segundo empréstimo mutável quando ele acontece, e o <code>try_borrow_mut</code> devolve o erro em vez de entrar em pânico.</p>
{{code:rust:refcell}}
<p>Um <code>Mutex</code> também guarda um estado de falha. Se uma thread entra em pânico segurando o lock, o lock fica envenenado (<em>poisoned</em>), e a próxima tentativa de lock devolve erro: quem pega o lock fica sabendo que o dado pode ter ficado pela metade. A demo silencia a mensagem de pânico só durante esse cenário.</p>
{{code:rust:poison}}
{{saida:rust:2}}
{{saida:rust:3}}
</section>

<section aria-labelledby="dead-h">
<h2 id="dead-h">O deadlock que compila</h2>
<p>O Rust não impede deadlock. O exemplo abaixo compila, roda e trava, porque as duas threads pegam os locks em ordem invertida. A demo usa um prazo de espera para observar o impasse sem travar a execução.</p>
{{code:rust:impasse}}
{{saida:rust:4}}
</section>

<section aria-labelledby="jvm-h">
<h2 id="jvm-h">Na JVM</h2>
<p><strong>A mesma corrida compila sem aviso.</strong> Em Java, <code>synchronized</code> e <code>ReentrantLock</code> são convenção: se você esquecer o bloco, o compilador não diz nada, e a corrida aparece em produção, quando aparece. O <code>synchronized</code> libera o monitor mesmo quando há exceção; o <code>ReentrantLock</code> exige um <code>finally</code>. Em nenhum dos dois o estado parcialmente atualizado vira uma marcação de falha, como o envenenamento.</p>
<p><strong>A disciplina, em Java, é de projeto.</strong> Imutabilidade e confinamento resolvem o mesmo problema sem ajuda do compilador: <a href="https://flaviolovatti.github.io/design-pattern-learning/concurrency/46-immutability.html">Imutabilidade, confinamento e locks (design-pattern-learning, 46)</a>. Em Rust, o compilador força a disciplina; em troca, o código fica mais verboso e o aprendizado demora mais.</p>
<p><strong>Sem coletor de lixo.</strong> Quem libera a memória é o dono, no fim do escopo. Não há pausa de GC, e também não há como compartilhar um objeto entre threads sem dizer, no tipo, quem é o dono (<code>Arc</code>) e como se sincroniza (<code>Mutex</code>, <code>RwLock</code>, atômicos).</p>
</section>

<section aria-labelledby="lim-h">
<h2 id="lim-h">Limites</h2>
<ul>
<li>Deadlock, ordem de locks e lógica errada continuam sendo responsabilidade sua.</li>
<li><code>unsafe</code> desliga parte das garantias por design. Não aparece aqui, mas é a saída de emergência que a própria biblioteca padrão usa por baixo de <code>Mutex</code> e <code>Arc</code>.</li>
<li>O envenenamento é uma marcação, não uma proteção: quem chama <code>unwrap</code> no lock transforma a marcação em pânico.</li>
<li>O compilador recusa também código correto que não consegue provar. Às vezes a saída é reestruturar os dados, e não convencer o compilador.</li>
</ul>
</section>

<section aria-labelledby="near-h">
<h2 id="near-h">Vizinhos</h2>
<ul>
<li><a href="https://flaviolovatti.github.io/design-pattern-learning/concurrency/46-immutability.html">Imutabilidade, confinamento e locks (design-pattern-learning, 46)</a>: a mesma disciplina, sem o compilador para cobrar.</li>
<li><a href="03-kotlin-suspend.html">03 · Kotlin</a>: outra máquina de estados gerada pelo compilador, a da função <code>suspend</code>.</li>
<li><a href="../dinamica/05-python-gil.html">05 · Python</a>: o paralelismo sem GIL e as corridas que ele passa a expor.</li>
</ul>
</section>

<section aria-labelledby="mkt-h">
<h2 id="mkt-h">Como o mercado usa</h2>
<div class="cases">
<div class="case"><span class="who">Mozilla</span><h3>Estilo de CSS em paralelo no Firefox</h3><p>O Stylo, o sistema de estilos do Firefox Quantum, calcula o estilo da página em paralelo, em Rust. Tentativas anteriores de paralelizar esse código em C++ foram abandonadas pela dificuldade de evitar corridas; com <code>Send</code> e <code>Sync</code>, o compilador passou a recusar as que antes só apareciam em produção.</p></div>
<div class="case"><span class="who">Discord</span><h3>Sem coletor, sem pausa</h3><p>O serviço que guarda quais mensagens cada usuário leu saiu do Go para o Rust. Em Go, o coletor de lixo causava picos de latência periódicos num cache enorme em memória; em Rust, a memória é liberada pelo dono, e os picos sumiram.</p></div>
<div class="case"><span class="who">Android</span><h3>Menos falhas de memória no código novo</h3><p>O Google passou a escrever código novo do Android em linguagens com segurança de memória, Rust entre elas, e publicou que a fatia de vulnerabilidades de memória caiu de 76% em 2019 para 24% em 2024. O código antigo em C++ ficou; o novo, não, e a média caiu.</p></div>
</div>
<p class="nota">Para ler: o capítulo <a href="https://doc.rust-lang.org/book/ch16-00-concurrency.html">Fearless Concurrency</a> do livro oficial, a documentação de <a href="https://doc.rust-lang.org/std/sync/struct.Mutex.html"><code>std::sync::Mutex</code></a> (envenenamento) e o capítulo de <a href="https://rust-lang.github.io/async-book/">async</a>.</p>
</section>

<section aria-labelledby="iv-h">
<h2 id="iv-h">Perguntas que aparecem em entrevista</h2>
<details><summary>Qual a diferença entre <code>Send</code> e <code>Sync</code>?</summary><p><code>Send</code> diz que o valor pode ser movido para outra thread. <code>Sync</code> diz que <code>&amp;T</code> pode ser usado de várias threads ao mesmo tempo. <code>Receiver</code> é <code>Send</code>, mas não <code>Sync</code>; <code>Mutex&lt;T&gt;</code> é <code>Sync</code> se <code>T</code> for <code>Send</code>.</p></details>
<details><summary>Por que <code>Rc</code> não pode ser enviado para outra thread?</summary><p>Porque o contador de referências do <code>Rc</code> não é atômico. Duas threads incrementando o contador ao mesmo tempo corrompem a contagem. <code>Arc</code> usa contador atômico e por isso é <code>Send</code>.</p></details>
<details><summary>Por que segurar um <code>MutexGuard</code> através de um <code>.await</code> não compila no <code>tokio::spawn</code>?</summary><p>Porque o guard fica guardado no <code>Future</code> durante a pausa, e o <code>MutexGuard</code> da biblioteca padrão não é <code>Send</code>: o lock precisa ser liberado pela mesma thread que o pegou. A saída é soltar o lock antes do <code>.await</code>, ou usar um mutex assíncrono quando o lock precisa atravessar a pausa.</p></details>
<details><summary>O <code>RefCell</code> viola a regra de empréstimo?</summary><p>Não. Ele move a checagem para a execução. Uma violação gera erro ou pânico em vez de erro de compilação. A regra continua valendo, só que é checada depois.</p></details>
<details><summary>O que é um lock envenenado, e o que fazer com ele?</summary><p>É o <code>Mutex</code> de uma thread que entrou em pânico segurando o lock: o dado pode ter ficado pela metade. O próximo <code>lock()</code> devolve erro; dá para recuperar o dado com <code>into_inner</code> e decidir se ele é válido, ou propagar a falha.</p></details>
<details><summary>Se o código compila, ele está livre de bugs de concorrência?</summary><p>Livre de corrida de dados, sim, fora de <code>unsafe</code>. De deadlock, ordem errada de operações e corrida de lógica (duas operações corretas em sequência errada), não; a demo mostra um deadlock que compila.</p></details>
<details><summary>Como a mesma garantia é obtida em Java?</summary><p>Por disciplina: imutabilidade, confinamento numa thread e locks bem posicionados. Ferramentas ajudam a achar corridas em teste, mas nada impede que um campo compartilhado sem sincronização compile.</p></details>
</section>

<section aria-labelledby="run-h">
<h2 id="run-h">Rodando o exemplo</h2>
<pre><code>cd rust/ownership
cargo test                              # inclui os compile_fail da documentação
cargo clippy --all-targets -- -D warnings
cargo run</code></pre>
<p class="nota">Saída real da demo nesta execução:</p>
{{saida:rust}}
</section>
</main>
<script>
(function () {
  var casos = [
    { rotulo: 'Usar valor depois de mover para thread',
      compila: '<span class="bad">não compila</span>: o valor foi movido para a closure da thread e não pode mais ser usado aqui.',
      execucao: 'Nada roda: o compilador recusou o programa.' },
    { rotulo: 'Enviar Rc para outra thread',
      compila: '<span class="bad">não compila</span>: Rc não implementa Send.',
      execucao: 'Nada roda: o contador de referências do Rc não é atômico.' },
    { rotulo: 'Duas threads alterando o mesmo inteiro',
      compila: '<span class="bad">não compila</span>: duas mutações do mesmo valor, sem sincronização.',
      execucao: 'Nada roda: a corrida nem chega a existir.' },
    { rotulo: 'Rc vivo através de um .await',
      compila: '<span class="bad">não compila</span>: o Future guarda o Rc na pausa, e um Future com Rc não é Send.',
      execucao: 'Nada roda: o executor nunca recebe a tarefa que mudaria de thread no meio.' },
    { rotulo: 'Receiver dentro de Arc<Mutex>',
      compila: '<span class="ok">compila</span>: Mutex torna o Receiver compartilhável.',
      execucao: 'Os workers se revezam no lock, e um job vai para um worker por vez.' },
    { rotulo: 'Segundo borrow_mut no RefCell',
      compila: '<span class="ok">compila</span>: o compilador não conhece a regra em runtime.',
      execucao: '<span class="bad">recusado</span> em runtime: try_borrow_mut devolve BorrowMutError enquanto o primeiro empréstimo vive.' },
    { rotulo: 'Thread panica com o lock travado',
      compila: '<span class="ok">compila</span>.',
      execucao: '<span class="bad">lock envenenado</span>: a próxima tentativa de lock devolve erro.' },
    { rotulo: 'Ordem invertida de locks',
      compila: '<span class="ok">compila</span>: nenhuma regra de compilação fala de ordem de locks.',
      execucao: '<span class="bad">impasse</span>: as duas threads esperam uma pela outra para sempre.' }
  ];
  var box = document.getElementById('casos');
  var compila = document.getElementById('compila');
  var execucao = document.getElementById('execucao');
  casos.forEach(function (c, i) {
    var b = document.createElement('button');
    b.textContent = c.rotulo;
    b.addEventListener('click', function () {
      Array.prototype.forEach.call(box.children, function (x) { x.classList.remove('primario'); });
      b.classList.add('primario');
      compila.innerHTML = c.compila;
      execucao.innerHTML = c.execucao;
    });
    box.appendChild(b);
    if (i === 0) b.click();
  });
})();
</script>
</body>
</html>
