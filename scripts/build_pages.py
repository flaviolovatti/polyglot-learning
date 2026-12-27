#!/usr/bin/env python3
"""Gera as páginas de docs/ a partir dos modelos em scripts/templates/.

Uso, a partir da raiz do repositório:

    python3 scripts/build_pages.py           # escreve docs/
    python3 scripts/build_pages.py --check   # não escreve; sai com 1 se docs/ estiver fora de sincronia

Nada é digitado à mão nas páginas:
- {{code:LINGUAGEM:REGIAO}} copia a região marcada no fonte, sem a indentação comum, com o nome do arquivo acima;
- {{saida:LINGUAGEM}} roda a demo e copia a saída real; {{saida:LINGUAGEM:N}} copia só o cenário "== N." dela.
  Cada demo roda uma vez por geração, e todos os recortes vêm da mesma execução;
- {{saida:python-ft}} roda a demo do Python no build sem GIL (o executável vem de PYTHON_FT, padrão python3.15t);
- {{cmd:ID}} roda um comando de inspeção (javap, mypy) e copia a saída;
- {{series}} e {{css}} são montados aqui.

O Kotlin é compilado e rodado pelo Maven wrapper (kotlin/mvnw), com as versões do pom.xml.
"""
import html
import os
import pathlib
import re
import subprocess
import sys
import textwrap

ROOT = pathlib.Path(__file__).resolve().parent.parent
TPL = ROOT / "scripts" / "templates"
DOCS = ROOT / "docs"

SOURCES = {
    "go": ["go/pipeline/pipeline.go", "go/cmd/demo/main.go"],
    "rust": ["rust/ownership/src/lib.rs", "rust/ownership/src/borrow.rs",
             "rust/ownership/src/poison.rs", "rust/ownership/src/deadlock.rs", "rust/ownership/src/futuro.rs"],
    "kotlin": [f"kotlin/src/main/kotlin/kotlinpipe/{n}.kt" for n in ("Cancelamento", "Maquina", "Despacho", "Escopo")],
    "typescript": ["typescript/src/eventloop.ts", "typescript/src/events.ts", "typescript/src/structural.ts",
                   "typescript/src/apagamento.ts", "typescript/apagamento/dobro.ts"],
    "python": ["python/gilpy/bench.py", "python/gilpy/espera.py", "python/gilpy/tipos.py", "python/gilpy/legado.py"],
}

PAGES = [
    ("01", "compilada/01-go-goroutines.html", "Go"),
    ("02", "compilada/02-rust-ownership.html", "Rust"),
    ("03", "compilada/03-kotlin-suspend.html", "Kotlin"),
    ("04", "dinamica/04-typescript-node.html", "TypeScript"),
    ("05", "dinamica/05-python-gil.html", "Python"),
]

_kotlin_pronto = False


def region(lang, name):
    """Devolve (arquivo relativo, texto) da região marcada com `// <region name>`."""
    pat = re.compile(r"^\s*(?://|#) <region " + re.escape(name) + r">\s*$")
    for rel in SOURCES[lang]:
        lines = (ROOT / rel).read_text(encoding="utf-8").split("\n")
        for i, line in enumerate(lines):
            if pat.match(line):
                out = []
                for l in lines[i + 1:]:
                    if re.match(r"^\s*(?://|#) </region>\s*$", l):
                        break
                    out.append(l)
                else:
                    raise SystemExit(f"região {lang}:{name} sem fechamento em {rel}")
                while out and not out[-1].strip():
                    out.pop()
                while out and not out[0].strip():
                    out.pop(0)
                return rel, textwrap.dedent("\n".join(out))
    raise SystemExit(f"região não encontrada: {lang}:{name}")


def run(cmd, cwd, env=None, allow_nonzero=False):
    e = dict(os.environ, **(env or {}))
    p = subprocess.run(cmd, cwd=cwd, env=e, capture_output=True, text=True)
    if p.returncode != 0 and not allow_nonzero:
        raise SystemExit(f"comando falhou ({p.returncode}): {' '.join(cmd)}\n{p.stderr}")
    lines = [l for l in p.stdout.splitlines()
             if not l.startswith("Picked up") and not l.startswith("Compiled from")]
    return "\n".join(lines).strip(), p.returncode


def preparar_kotlin():
    """Garante que kotlin/target/classes existe, compilado pelo Maven com as versões do pom.xml."""
    global _kotlin_pronto
    if _kotlin_pronto:
        return
    run(["./mvnw", "-q", "compile"], ROOT / "kotlin")
    _kotlin_pronto = True


PYTHON_FT = os.environ.get("PYTHON_FT", "python3.15t")
_saidas = {}


def saida(lang):
    """Roda a demo uma vez e guarda a saída: os recortes por cenário vêm todos da mesma execução."""
    if lang not in _saidas:
        _saidas[lang] = _rodar_demo(lang)
    return _saidas[lang]


def cenario(texto, n):
    """Recorta o bloco "== n. ..." da saída, até a linha em branco antes do próximo bloco."""
    blocos = texto.split("\n\n")
    for b in blocos:
        if b.startswith(f"== {n}."):
            return b.strip()
    raise SystemExit(f"cenário {n} não encontrado na saída")


def _rodar_demo(lang):
    if lang == "go":
        return run(["go", "run", "./cmd/demo"], ROOT / "go")
    if lang == "rust":
        return run(["cargo", "run", "--quiet"], ROOT / "rust" / "ownership")
    if lang == "kotlin":
        preparar_kotlin()
        return run(["./mvnw", "-q", "exec:java"], ROOT / "kotlin")
    if lang == "typescript":
        # Compila uma cópia em diretório temporário, para não deixar node_modules no repositório.
        return run(["node", str(TS_BUILD / "dist" / "src" / "demo.js")], TS_BUILD)
    if lang == "python":
        return run(["python3", "-m", "gilpy.demo"], ROOT / "python")
    if lang == "python-ft":
        texto, rc = run([PYTHON_FT, "-m", "gilpy.demo"], ROOT / "python")
        if "sem GIL (free-threaded)" not in texto:
            raise SystemExit(f"{PYTHON_FT} não é um build sem GIL")
        return texto, rc
    raise SystemExit(lang)


def comando(ident):
    if ident == "javap":
        preparar_kotlin()
        return run(["javap", "-p", "-cp", "target/classes", "kotlinpipe.MaquinaKt$somaComPausas$1"], ROOT / "kotlin")
    if ident == "mypy-legado":
        # --config-file /dev/null: o pyproject do projeto relaxa o strict para legado.py. Aqui queremos o strict puro.
        texto, rc = run(["python3", "-m", "mypy", "--config-file", "/dev/null", "--strict", "gilpy/legado.py"],
                        ROOT / "python", allow_nonzero=True)
        # Código 1 é o esperado (o mypy aponta o legado). Sem saída, ou com erro de ambiente, falha aqui:
        # não grava um bloco vazio na página.
        if not texto or "No module named" in texto or "command not found" in texto:
            raise SystemExit("mypy-legado: sem saída do mypy (instale python/requirements-dev.txt): " + texto)
        if rc not in (0, 1):
            raise SystemExit(f"mypy-legado: código inesperado {rc}:\n{texto}")
        return texto, rc
    raise SystemExit("comando desconhecido: " + ident)


def esc(s):
    return html.escape(s, quote=False)


def bloco_codigo(lang, name):
    rel, texto = region(lang, name)
    return f'<span class="file-tag">{esc(rel)}</span>\n<pre><code class="lang-{lang}">{esc(texto)}</code></pre>'


def fill(tpl_text, here_dir, current_idx, css):
    text = re.sub(r"\{\{code:([a-z]+):([a-z_0-9]+)\}\}", lambda m: bloco_codigo(m.group(1), m.group(2)), tpl_text)

    def saida_block(m):
        texto, rc = saida(m.group(1))
        if rc != 0:
            raise SystemExit(f"demo {m.group(1)} saiu com código {rc}:\n{texto}")
        if m.group(2):
            texto = cenario(texto, m.group(2))
        return f'<pre class="saida"><code>{esc(texto)}</code></pre>'

    text = re.sub(r"\{\{saida:([a-z-]+)(?::([0-9]+))?\}\}", saida_block, text)

    def cmd_block(m):
        texto, _ = comando(m.group(1))
        return f'<pre class="saida"><code>{esc(texto)}</code></pre>'

    text = re.sub(r"\{\{cmd:([a-z-]+)\}\}", cmd_block, text)

    links = []
    for idx, rel, lang in PAGES:
        href = os.path.relpath(DOCS / rel, here_dir)
        atual = ' aria-current="page"' if idx == current_idx else ""
        links.append(f'<a href="{href}"{atual}>{idx} · {lang}</a>')
    index_href = os.path.relpath(DOCS / "index.html", here_dir)
    series = (f'<nav class="series" aria-label="Exemplos"><a href="{index_href}">Todos os exemplos</a>'
              + "".join(links) + "</nav>")
    return text.replace("{{series}}", series).replace("{{css}}", css)


def gerar():
    """Devolve {caminho: conteúdo} de todas as páginas, sem escrever nada."""
    css = (TPL / "caderno.css").read_text(encoding="utf-8")
    saidas = {}
    for idx, rel, lang in PAGES:
        tpl = (TPL / f"{idx}.html.tpl").read_text(encoding="utf-8")
        out = DOCS / rel
        saidas[out] = fill(tpl, out.parent, idx, css)
    indice = (TPL / "index.html.tpl").read_text(encoding="utf-8")
    saidas[DOCS / "index.html"] = indice.replace("{{css}}", css)
    return saidas


def checar_js(caminho, texto):
    for i, js in enumerate(re.findall(r"<script>(.*?)</script>", texto, re.S)):
        tmp = pathlib.Path("/tmp/_check_js.js")
        tmp.write_text(js, encoding="utf-8")
        p = subprocess.run(["node", "--check", str(tmp)], capture_output=True, text=True)
        if p.returncode != 0:
            raise SystemExit(f"JS inválido em {caminho.name} (script {i}):\n{p.stderr}")


TS_BUILD = pathlib.Path(os.environ.get("TS_BUILD", "/tmp/polyglot-ts-build"))


def _pacotes(caminho):
    import json
    dados = json.loads(caminho.read_text(encoding="utf-8"))
    return {k: v.get("version") for k, v in dados.get("packages", {}).items() if k}


def preparar_ts():
    """Compila a demo do TypeScript num diretório temporário, sem deixar node_modules no repositório.

    Instala as dependências só se ainda não estiverem lá; o código é copiado e recompilado sempre.
    """
    import shutil
    TS_BUILD.mkdir(parents=True, exist_ok=True)
    for nome in ("package.json", "package-lock.json", "tsconfig.json"):
        if (ROOT / "typescript" / nome).exists():
            shutil.copy(ROOT / "typescript" / nome, TS_BUILD / nome)
    for nome in ("src", "test", "apagamento"):
        destino = TS_BUILD / nome
        if destino.exists():
            shutil.rmtree(destino)
        shutil.copytree(ROOT / "typescript" / nome, destino)
    # Reinstala quando o lockfile muda: o npm grava em node_modules/.package-lock.json o que instalou.
    lock = TS_BUILD / "package-lock.json"
    instalado = TS_BUILD / "node_modules" / ".package-lock.json"
    if not lock.exists():
        raise SystemExit("typescript/package-lock.json não existe: rode npm install em typescript/ uma vez")
    if not instalado.exists() or _pacotes(instalado) != _pacotes(lock):
        run(["npm", "ci", "--ignore-scripts"], TS_BUILD)
    run(["node", "node_modules/typescript/bin/tsc", "-p", "tsconfig.json"], TS_BUILD)


if __name__ == "__main__":
    preparar_ts()
    gerados = gerar()
    for caminho, texto in gerados.items():
        checar_js(caminho, texto)
    if "--check" in sys.argv:
        fora = [str(c.relative_to(ROOT)) for c, t in gerados.items()
                if not c.exists() or c.read_text(encoding="utf-8") != t]
        if fora:
            print("docs fora de sincronia com os modelos e o código:")
            for f in fora:
                print("  " + f)
            sys.exit(1)
        print("docs sincronizados")
    else:
        for caminho, texto in gerados.items():
            caminho.parent.mkdir(parents=True, exist_ok=True)
            caminho.write_text(texto, encoding="utf-8")
            print("ok", caminho.relative_to(ROOT))
