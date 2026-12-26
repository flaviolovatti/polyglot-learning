// Package pipeline mostra o mecanismo do Go, não um padrão: goroutines, canais,
// select e context.Context. Um padrão (fila limitada, prazo, corrida) mora na
// casa dele; aqui ele só serve de veículo.
//
// Contrato que toda etapa deste pacote segue:
//  1. Quem cria o canal de saída fecha esse canal ao parar de escrever.
//  2. Todo envio que pode ficar esperando é um select com ctx.Done().
package pipeline

import (
	"context"
	"errors"
	"time"
)

// <region produce>
// Produce emite os valores e fecha a saída. Para se o contexto for cancelado.
func Produce(ctx context.Context, values ...int) <-chan int {
	out := make(chan int)
	go func() {
		defer close(out)
		for _, v := range values {
			select {
			case out <- v:
			case <-ctx.Done():
				return
			}
		}
	}()
	return out
}

// </region>

// <region merge>
// Merge junta duas entradas numa saída. Quando uma entrada fecha, a variável
// local vira nil: um canal nil nunca fica pronto, então o select deixa de
// escolher aquele case. Sem isso, um canal fechado seria lido para sempre.
func Merge(a, b <-chan int) <-chan int {
	out := make(chan int)
	go func() {
		defer close(out)
		for a != nil || b != nil {
			select {
			case v, ok := <-a:
				if !ok {
					a = nil
					continue
				}
				out <- v
			case v, ok := <-b:
				if !ok {
					b = nil
					continue
				}
				out <- v
			}
		}
	}()
	return out
}

// </region>

// <region try_send>
// TrySend tenta enviar sem bloquear. O default do select torna o envio opcional.
func TrySend(ch chan<- int, v int) bool {
	select {
	case ch <- v:
		return true
	default:
		return false
	}
}

// </region>

// <region first_of>
// FirstOfLeaky devolve o primeiro resultado. Bug clássico: canal sem buffer e
// sem cancelamento. Os perdedores ficam bloqueados no envio para sempre.
func FirstOfLeaky(calls []func() int) int {
	ch := make(chan int)
	for _, call := range calls {
		go func() {
			ch <- call()
		}()
	}
	return <-ch
}

// FirstOf devolve o primeiro sucesso. Duas correções juntas:
//   - o canal tem buffer de len(calls): envio tardio nunca bloqueia;
//   - os perdedores recebem um contexto cancelado ao retorno.
//
// Se todas as chamadas falharem, os erros são unidos e devolvidos.
func FirstOf(ctx context.Context, calls []func(context.Context) (int, error)) (int, error) {
	ctx, cancel := context.WithCancel(ctx)
	defer cancel()

	type outcome struct {
		value int
		err   error
	}
	ch := make(chan outcome, len(calls))
	for _, call := range calls {
		go func() {
			v, err := call(ctx)
			ch <- outcome{v, err}
		}()
	}

	var errs []error
	for range calls {
		o := <-ch
		if o.err == nil {
			return o.value, nil
		}
		errs = append(errs, o.err)
	}
	return 0, errors.Join(errs...)
}

// </region>

// <region contexto_explicito>
// Esperar espera d ou até o contexto ser cancelado. Devolve ctx.Err() se o cancelamento chegar primeiro.
func Esperar(ctx context.Context, d time.Duration) error {
	select {
	case <-time.After(d):
		return nil
	case <-ctx.Done():
		return ctx.Err()
	}
}

// EtapaQueEsquece recebe o ctx, mas não o repassa: cria um Background. O cancelamento de quem chamou não chega.
func EtapaQueEsquece(ctx context.Context, d time.Duration) error {
	return Esperar(context.Background(), d)
}

// EtapaQueRepassa leva o ctx na assinatura e o repassa. O cancelamento chega à espera.
func EtapaQueRepassa(ctx context.Context, d time.Duration) error {
	return Esperar(ctx, d)
}

// </region>
