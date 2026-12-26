package pipeline

import (
	"context"
	"runtime"
	"strings"
	"sync"
	"testing"
	"time"
)

// eventually faz polling: goroutines saem de forma assíncrona.
func eventually(t *testing.T, what string, cond func() bool) {
	t.Helper()
	deadline := time.Now().Add(2 * time.Second)
	for !cond() {
		if time.Now().After(deadline) {
			t.Fatalf("tempo esgotado esperando: %s (goroutines=%d)", what, runtime.NumGoroutine())
		}
		time.Sleep(5 * time.Millisecond)
	}
}

func TestProduceDeliversEveryValueInOrder(t *testing.T) {
	var got []int
	for v := range Produce(context.Background(), 1, 2, 3) {
		got = append(got, v)
	}
	if len(got) != 3 || got[0] != 1 || got[2] != 3 {
		t.Fatalf("got %v", got)
	}
}

func TestMergeDrainsBothInputsAndStops(t *testing.T) {
	a := make(chan int)
	b := make(chan int)
	go func() { defer close(a); a <- 1; a <- 2 }()
	go func() { defer close(b); b <- 10 }()
	sum, n := 0, 0
	for v := range Merge(a, b) {
		sum += v
		n++
	}
	if n != 3 || sum != 13 {
		t.Fatalf("n=%d sum=%d, want n=3 sum=13", n, sum)
	}
}

func TestTrySendNeverBlocks(t *testing.T) {
	ch := make(chan int)
	done := make(chan bool, 1)
	go func() { done <- TrySend(ch, 1) }()
	select {
	case ok := <-done:
		if ok {
			t.Fatal("TrySend informou sucesso sem nenhum receptor")
		}
	case <-time.After(time.Second):
		t.Fatal("TrySend blocked")
	}
}

func TestCancellationStopsProducer(t *testing.T) {
	base := runtime.NumGoroutine()
	ctx, cancel := context.WithCancel(context.Background())
	out := Produce(ctx, make([]int, 1000)...)
	<-out
	cancel()
	eventually(t, "produtor sair após cancel", func() bool {
		return runtime.NumGoroutine() <= base
	})
}

func TestFirstOfReturnsFirstSuccess(t *testing.T) {
	calls := []func(context.Context) (int, error){
		func(ctx context.Context) (int, error) {
			select {
			case <-time.After(time.Second):
				return 1, nil
			case <-ctx.Done():
				return 0, ctx.Err()
			}
		},
		func(context.Context) (int, error) { return 42, nil },
	}
	got, err := FirstOf(context.Background(), calls)
	if err != nil || got != 42 {
		t.Fatalf("FirstOf = (%d, %v), want (42, nil)", got, err)
	}
}

func TestFirstOfJoinsErrorsWhenAllFail(t *testing.T) {
	failing := func(msg string) func(context.Context) (int, error) {
		return func(context.Context) (int, error) { return 0, &testErr{msg} }
	}
	_, err := FirstOf(context.Background(), []func(context.Context) (int, error){failing("a"), failing("b")})
	if err == nil || !strings.Contains(err.Error(), "a") || !strings.Contains(err.Error(), "b") {
		t.Fatalf("err = %v, want both messages", err)
	}
}

type testErr struct{ msg string }

func (e *testErr) Error() string { return e.msg }

// TestFirstOfLeakyLeaks documenta o bug. As goroutines presas nunca acordam,
// então a contagem fica elevada até o fim do binário; o baseline é tirado depois.
func TestFirstOfLeakyLeaks(t *testing.T) {
	base := runtime.NumGoroutine()
	calls := make([]func() int, 5)
	for i := range calls {
		calls[i] = func() int { return 1 }
	}
	FirstOfLeaky(calls)
	eventually(t, "quatro perdedoras bloqueadas no envio", func() bool {
		return runtime.NumGoroutine() == base+4
	})
}

func TestFirstOfDoesNotLeak(t *testing.T) {
	base := runtime.NumGoroutine()
	var wg sync.WaitGroup
	wg.Add(1)
	go func() {
		defer wg.Done()
		calls := make([]func(context.Context) (int, error), 5)
		for i := range calls {
			calls[i] = func(context.Context) (int, error) { return 1, nil }
		}
		if _, err := FirstOf(context.Background(), calls); err != nil {
			t.Errorf("erro inesperado: %v", err)
		}
	}()
	wg.Wait()
	eventually(t, "nenhuma goroutine esquecida", func() bool {
		return runtime.NumGoroutine() <= base
	})
}
