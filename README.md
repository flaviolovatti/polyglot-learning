# Caderno Poliglota

Este é um de nove cadernos de estudo. A [Trilha dos cadernos](https://flaviolovatti.github.io/) diz por onde começar e onde um continua o outro.

O que muda quando o runtime ou o sistema de tipos é outro, em Go, Rust, Kotlin, TypeScript e Python, sempre em contraste com a JVM: o que vira erro de compilação, o que vira convenção e o que o runtime faz por você. O caderno não ensina padrões: um padrão aparece só como veículo, com link para a casa dele. Cada exemplo tem:

- uma **demo executável** por linguagem, que imprime cada afirmação com `OK` ou `FALHA` e repete os veredictos no fim;
- uma **página em `docs/`** com simulador, o código marcado, a seção "Na JVM", limites, vizinhos e perguntas de entrevista.

Veja o [caderno publicado](https://flaviolovatti.github.io/polyglot-learning/) ou, localmente, abra `docs/index.html` no navegador.

## Onde cada tema mora

Este caderno é um de vinte e um. Os outros vinte são cadernos em Java, um por tema, com os exemplos em níveis; a [Trilha dos cadernos](https://flaviolovatti.github.io/) lista todos e diz por onde começar. Este trata o que muda quando o runtime ou o sistema de tipos é outro, em Go, Rust, Kotlin, TypeScript e Python, sempre em contraste com a JVM. O vizinho mais próximo é o [concorrencia-e-desempenho](https://github.com/flaviolovatti/concorrencia-e-desempenho), que aponta para cá como o passo seguinte.

Quando um tema aparece em mais de um caderno, ele tem uma casa, onde recebe o tratamento completo. Nos outros fica uma seção curta, com link para a casa. Os vizinhos de cada exemplo, inclusive os de outros cadernos, estão na seção *Vizinhos* de cada página.

## Como rodar

```bash
scripts/run.sh          # lista os exemplos
scripts/run.sh rust     # roda um exemplo, pelo número ou pelo id
scripts/run_all.sh      # roda todos e sai com código 1 se algum falhar
```

Ou, por linguagem:

| Exemplo | Comando |
|---|---|
| 01 Go | `cd go && go run ./cmd/demo` |
| 02 Rust | `cd rust/ownership && cargo run` |
| 03 Kotlin | `cd kotlin && ./mvnw -q compile exec:java` |
| 04 TypeScript | `cd typescript && npm ci && npm run demo` |
| 05 Python | `cd python && python3 -m gilpy.demo` |
| 05 Python, sem GIL | `cd python && python3.15t -m gilpy.demo` |

Os testes nativos ficam ao lado das demos: `go vet ./...` e `go test -race ./...`, `cargo fmt --check`, `cargo test` e `cargo clippy --all-targets -- -D warnings`, `npm test`, e `python3 -m unittest` com `python3 -m mypy` (o `mypy --strict` do projeto).

**Como ler a demo.** Cada demo imprime cada afirmação com `OK` ou `FALHA`, repete o bloco de **Veredictos** no fim e sai com código diferente de zero se algum veredicto falhar. Não há números na saída: quando o tema é medir (o caso de Python), a demo afirma a relação, e não o valor. Num Python com GIL, a demo de Python avisa que o caso sem GIL fica para o `python3.15t`, e não o afirma.

**Versões.** Cada linguagem fixa a sua no próprio projeto:

| Linguagem | Versão | Arquivo |
|---|---|---|
| Go | 1.27 (`go` em `go.mod`; o CI usa a versão do `go.mod`) | `go/go.mod` |
| Rust | stable, edição 2024 | `rust/ownership/rust-toolchain.toml` |
| Kotlin | 2.4.20, kotlinx.coroutines 1.11.0, bytecode para JVM 25 (o CI usa o JDK 25) | `kotlin/pom.xml` |
| TypeScript | 7.1.2; Node 26 (LTS), `@types/node` 26.6.12 | `typescript/package.json`, `typescript/package-lock.json`, `typescript/.nvmrc` |
| Python | 3.11 ou mais novo; o CI roda no 3.15 e no 3.15t (free-threaded); `mypy==2.5.0` (fixado em `python/requirements-dev.txt`); `mypy --strict` | `python/pyproject.toml`, `python/requirements-dev.txt` |

## Conferindo as páginas

As páginas de `docs/` são geradas a partir dos modelos em `scripts/templates/` e do código-fonte: cada bloco de código é cópia de uma região marcada (`// <region nome>`), e cada saída é a da demo, inteira ou só um cenário. O comando regenera tudo em memória e falha se `docs/` estiver diferente:

```bash
python3 scripts/build_pages.py --check   # confere; sem --check, reescreve as páginas
```

Ele roda as cinco demos, então precisa das cinco toolchains, do `mypy` e de um `python3.15t` (ou outro executável em `PYTHON_FT`).

O GitHub Actions (`.github/workflows/check.yml`) roda, a cada push, um job por linguagem (testes nativos e demo, e Python no 3.15 e no 3.15t) e, depois deles, o `build_pages.py --check`.

## Exemplos

| # | Exemplo | Grupo | Cenário | Código | Página |
|---|---|---|---|---|---|
| 01 | Go: goroutines, select e vazamentos | Concorrência compilada | Goroutine sem dono e o perfil `goroutineleak`, canal nil e `default`, `context` que precisa ser repassado, preempção sem chamadas, syscall e cgo × pinning | `go/` | [página](docs/compilada/01-go-goroutines.html) |
| 02 | Rust: ownership e Send/Sync | Concorrência compilada | O que o compilador recusa, `Send` através de um `.await`, `async` como máquina de estados, `RefCell` e `Mutex` envenenado, deadlock que compila | `rust/ownership/` | [página](docs/compilada/02-rust-ownership.html) |
| 03 | Kotlin: suspend, cancelamento e escopo estruturado | Concorrência compilada | Máquina de estados gerada pelo compilador, cancelamento que depende de colaboração, cancelamento engolido, `Thread.sleep` × `delay`, a falha de um filho em `coroutineScope` × `supervisorScope` | `kotlin/` | [página](docs/compilada/03-kotlin-suspend.html) |
| 04 | TypeScript e Node: event loop e tipos apagados | Runtimes dinâmicos | Ordem de `nextTick`, promessas e timers, bloqueio, `as` × parser, tipo com marca, tipagem estrutural, o Node rodando `.ts` sem checar | `typescript/` | [página](docs/dinamica/04-typescript-node.html) |
| 05 | Python: GIL, processos, asyncio e tipagem gradual | Runtimes dinâmicos | Threads × processos com GIL e sem GIL (3.15t), `asyncio` (a espera numa thread só, `to_thread`, `TaskGroup` com `except*`, `timeout`), anotação que não é checada, `Any` que atravessa uma função tipada | `python/` | [página](docs/dinamica/05-python-gil.html) |

A lista única dos exemplos está em [`examples.tsv`](examples.tsv).

## Estrutura

```
go/                      01: pipeline/ (código e testes) e cmd/demo
rust/ownership/          02: lib, borrow, poison, deadlock, futuro, testes e a demo em main.rs
kotlin/                  03: kotlinpipe/ e pom.xml, com o Maven wrapper (./mvnw e .mvn/)
typescript/              04: src/, test/, apagamento/ (o .ts com erro de tipo que o Node roda), package.json, package-lock.json e .nvmrc
python/                  05: gilpy/, tests/, pyproject.toml e requirements-dev.txt (mypy fixado)
docs/
├── index.html           índice do caderno
├── compilada/           01–03
└── dinamica/            04–05
scripts/
├── build_pages.py       gera e confere docs/ a partir de templates/ e do código
├── templates/           um modelo por página, o índice e o caderno.css
├── run.sh               roda um exemplo
└── run_all.sh           roda todos
examples.tsv             a lista única dos exemplos: número, id, título, página e comando
.github/workflows/       check.yml, o CI
```

### Adicionando um exemplo novo

1. Crie o projeto da linguagem na raiz, com uma demo que imprime veredictos `OK`/`FALHA` e cenários `== N. título`.
2. Marque os trechos que a página vai mostrar com `// <region nome>` e `// </region>` (ou `#` em Python) e registre os arquivos em `SOURCES` no `scripts/build_pages.py`.
3. Adicione a linha em `examples.tsv` e em `PAGES` no `build_pages.py`.
4. Escreva `scripts/templates/NN.html.tpl` com `{{code:lang:regiao}}`, `{{saida:lang}}` ou `{{saida:lang:N}}`, e adicione o item na lista de `index.html.tpl`, com o grupo certo e os contadores dos filtros.
5. Adicione a linha na tabela de exemplos e um job no `check.yml`.
6. Rode `python3 scripts/build_pages.py` e depois `--check` antes do commit.

## Notas sobre o caderno

### Temas que já têm casa em outro caderno

| Tema | Casa |
|---|---|
| Fila limitada e produtor-consumidor | concorrencia-e-desempenho, [02](https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-1/02-producer-consumer.html) |
| Backpressure e load shedding | resiliencia, [09](https://flaviolovatti.github.io/resiliencia/nivel-3/09-backpressure-load-shedding.html) |
| Escopo estruturado, corrida e prazo | concorrencia-e-desempenho, [05](https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-2/05-structured-concurrency.html) |
| Virtual threads e pinning | concorrencia-e-desempenho, [04](https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-2/04-virtual-threads.html) |
| Medir antes de otimizar | concorrencia-e-desempenho, [06](https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-3/06-medir-antes-de-otimizar.html) |
| Cancelamento que não interrompe | concorrencia-e-desempenho, [03](https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-1/03-completable-future.html) |
| Concorrência com imutabilidade e confinamento | concorrencia-e-desempenho, [01](https://flaviolovatti.github.io/concorrencia-e-desempenho/nivel-1/01-immutability.html) |
| Tipos algébricos (sealed, records e switch) | principios-e-idiomas, [10](https://flaviolovatti.github.io/principios-e-idiomas/nivel-2/10-algebraic-data-types.html) |
| Tolerant Reader e evolução de API | apis, [05](https://flaviolovatti.github.io/apis/nivel-2/05-tolerant-reader.html) |
| Idempotência e resultado desconhecido | pagamentos-e-bancos, [02](https://flaviolovatti.github.io/pagamentos-e-bancos/nivel-1/02-idempotency.html) |

### Limites deliberados

- A demo não é um benchmark. Ela confirma relações (threads não aceleram CPU com GIL, por exemplo), não tempos absolutos.
- O caso sem GIL depende de um interpretador free-threaded. Sem ele, a demo avisa e não afirma.
- Rust não prova ausência de deadlock. A demo mostra um deadlock de propósito.
- `python/gilpy/legado.py` é código sem anotação de propósito. Ele fica fora do `mypy --strict` do projeto, e a página mostra o que o mypy diz sobre ele.
