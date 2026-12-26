// Command demo roda os cenários de 01 (Go) e imprime os veredictos.
// Imprime cada afirmação e repete o bloco de veredictos no fim.
// Sai com código 1 se algum veredicto falhar.
package main

import (
	"context"
	"fmt"
	"os"
	"runtime"
	"sync/atomic"
	"time"

	"github.com/flaviolovatti/polyglot-learning/go/pipeline"
)

type resultado struct {
	ok        bool
	afirmacao string
}

var resultados []resultado

func linha(r resultado) string {
	if r.ok {
		return "OK     " + r.afirmacao
	}
	return "FALHA  " + r.afirmacao
}

func veredicto(ok bool, afirmacao string) {
	r := resultado{ok, afirmacao}
	resultados = append(resultados, r)
	fmt.Println(linha(r))
}

func main() {
	fmt.Println("== 1. select com canal nil e com default")
	a, b := make(chan int), make(chan int)
	go func() { defer close(a); a <- 1 }()
	go func() { defer close(b); b <- 2; b <- 3 }()
	soma, n := 0, 0
	for v := range pipeline.Merge(a, b) {
		soma += v
		n++
	}
	veredicto(n == 3 && soma == 6, "Merge com canal nil lê as duas entradas até o fim")
	veredicto(!pipeline.TrySend(make(chan int), 1), "TrySend sem leitor retorna sem bloquear")

	fmt.Println("\n== 2. Vazamento: FirstOfLeaky × FirstOf")
	base := runtime.NumGoroutine()
	leaky := make([]func() int, 5)
	for i := range leaky {
		leaky[i] = func() int { return 1 }
	}
	pipeline.FirstOfLeaky(leaky)
	veredicto(esperar(func() bool { return runtime.NumGoroutine() == base+4 }),
		"FirstOfLeaky deixa as perdedoras presas para sempre")

	base = runtime.NumGoroutine()
	fixed := make([]func(context.Context) (int, error), 5)
	for i := range fixed {
		fixed[i] = func(context.Context) (int, error) { return 1, nil }
	}
	_, err := pipeline.FirstOf(context.Background(), fixed)
	veredicto(err == nil && esperar(func() bool { return runtime.NumGoroutine() <= base }),
		"FirstOf não deixa goroutine presa")

	fmt.Println("\n== 3. context como parâmetro explícito")
	// Cancela depois de 20 ms; a etapa de espera dura 300 ms.
	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Millisecond)
	defer cancel()
	inicio := time.Now()
	errEsquece := pipeline.EtapaQueEsquece(ctx, 300*time.Millisecond)
	veredicto(errEsquece == nil && time.Since(inicio) >= 250*time.Millisecond,
		"sem repassar o ctx, o cancelamento não chega")

	ctx2, cancel2 := context.WithTimeout(context.Background(), 20*time.Millisecond)
	defer cancel2()
	inicio = time.Now()
	errRepassa := pipeline.EtapaQueRepassa(ctx2, 300*time.Millisecond)
	veredicto(errRepassa == context.DeadlineExceeded && time.Since(inicio) < 200*time.Millisecond,
		"com o ctx na assinatura, o cancelamento chega")

	fmt.Println("\n== 4. Preempção: laço sem nenhuma chamada")
	// O laço não tem chamadas de função nem pontos de troca: só lê uma variável atômica.
	// Com GOMAXPROCS(1), o main só volta a rodar se o scheduler interromper o laço
	// (preempção assíncrona, Go 1.14 ou mais novo). Não usamos select com default:
	// cada volta chamaria runtime.selectnbrecv, e essa chamada já seria um ponto de troca.
	// <region preempcao>
	prev := runtime.GOMAXPROCS(1)
	var parar atomic.Bool
	comecou := make(chan struct{})
	go func() {
		close(comecou) // avisa e entra no laço sem soltar a única thread
		for !parar.Load() {
		}
	}()
	<-comecou
	// Sem preempção assíncrona, a demo trava nesta linha; o timeout do CI pega esse caso.
	veredicto(true, "o scheduler interrompe um laço de CPU sem chamadas e devolve a thread")
	parar.Store(true)
	runtime.GOMAXPROCS(prev)
	// </region>

	fmt.Println("\n== Veredictos")
	falhas := 0
	for _, r := range resultados {
		fmt.Println(linha(r))
		if !r.ok {
			falhas++
		}
	}
	if falhas > 0 {
		fmt.Println("resultado: FALHOU")
		os.Exit(1)
	}
	fmt.Println("resultado: todos os veredictos conferem")
}

func esperar(cond func() bool) bool {
	fim := time.Now().Add(2 * time.Second)
	for !cond() {
		if time.Now().After(fim) {
			return false
		}
		time.Sleep(5 * time.Millisecond)
	}
	return true
}
