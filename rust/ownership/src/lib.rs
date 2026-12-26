//! Ownership, `Send` e `Sync`: o que o compilador recusa e o que continua sendo
//! responsabilidade sua.
//!
//! O pool de `process_all` é só o lugar onde `Send` e `Sync` aparecem. Fila,
//! backpressure e prazo são tema de outras casas.

pub mod borrow;
pub mod deadlock;
pub mod futuro;
pub mod poison;

use std::sync::mpsc::channel;
use std::sync::{Arc, Mutex};
use std::thread;

// <region process_all>
/// Processa `items` em `workers` threads. `Receiver` é `Send` mas não `Sync`,
/// então ele vai dentro de `Arc<Mutex<_>>`: `Arc<Receiver<_>>` nem compila.
pub fn process_all<T, R, F>(items: Vec<T>, workers: usize, f: F) -> Vec<R>
where
    T: Send,
    R: Send,
    F: Fn(T) -> R + Sync,
{
    assert!(workers >= 1, "workers deve ser >= 1");
    let (job_tx, job_rx) = channel::<T>();
    let job_rx = Arc::new(Mutex::new(job_rx));
    let (res_tx, res_rx) = channel::<R>();

    thread::scope(|s| {
        for _ in 0..workers {
            let rx = Arc::clone(&job_rx);
            let tx = res_tx.clone();
            let f = &f;
            s.spawn(move || {
                loop {
                    // O lock só segura durante o recv; o processamento acontece fora dele.
                    let job = rx.lock().expect("lock envenenado").recv();
                    let Ok(item) = job else { break };
                    if tx.send(f(item)).is_err() {
                        break;
                    }
                }
            });
        }
        drop(res_tx);
        for item in items {
            job_tx.send(item).expect("workers pararam cedo");
        }
        drop(job_tx);
    });

    res_rx.iter().collect()
}
// </region>

// <region compile_fail>
/// Exemplos de compilação. Cada bloco `compile_fail` tem de ser recusado pelo rustc.
///
/// Usar um valor depois de movê-lo para uma thread:
/// ```compile_fail
/// let v = vec![1, 2, 3];
/// let h = std::thread::spawn(move || v.len());
/// println!("{:?}", v);
/// h.join().unwrap();
/// ```
///
/// `Rc` não é `Send`, então não cruza a fronteira de uma thread:
/// ```compile_fail
/// use std::rc::Rc;
/// let rc = Rc::new(1);
/// std::thread::spawn(move || println!("{rc}")).join().unwrap();
/// ```
///
/// Duas threads alterando o mesmo inteiro sem sincronização:
/// ```compile_fail
/// let mut n = 0;
/// std::thread::scope(|s| {
///     s.spawn(|| n += 1);
///     s.spawn(|| n += 1);
/// });
/// ```
///
/// `Receiver` é `Send` mas não `Sync`; por isso precisa de `Mutex` para ser compartilhado:
/// ```compile_fail
/// fn exige_sync<T: Sync>() {}
/// exige_sync::<std::sync::mpsc::Receiver<i32>>();
/// ```
///
/// O mesmo `Receiver` dentro de `Arc<Mutex<_>>` é `Sync`, e compila:
/// ```
/// use std::sync::{Arc, Mutex, mpsc::Receiver};
/// fn exige_sync<T: Sync>() {}
/// exige_sync::<Arc<Mutex<Receiver<i32>>>>();
/// ```
///
/// `thread::scope` empresta dados da pilha sem copiar, e compila:
/// ```
/// let dados = vec![1, 2, 3];
/// std::thread::scope(|s| {
///     s.spawn(|| assert_eq!(dados.len(), 3));
/// });
/// ```
// </region>
pub mod compile_time_examples {}

// <region send_await>
/// Uma tarefa assíncrona que vai para outra thread precisa ser `Send`, e o compilador confere
/// isso através de cada `.await`: o que está vivo na pausa vira campo do `Future`.
/// `exige_send` faz o papel do `tokio::spawn`, que pede `F: Future + Send + 'static`.
///
/// Um `Rc` vivo através de um `.await` torna o `Future` não `Send`:
/// ```compile_fail
/// use std::rc::Rc;
/// fn exige_send<F: std::future::Future + Send>(_: F) {}
/// exige_send(async {
///     let rc = Rc::new(1);
///     std::future::ready(()).await;
///     println!("{rc}");
/// });
/// ```
///
/// O `MutexGuard` também não é `Send`; segurar o lock através de um `.await` não compila:
/// ```compile_fail
/// use std::sync::Mutex;
/// fn exige_send<F: std::future::Future + Send>(_: F) {}
/// let m = Mutex::new(0);
/// exige_send(async {
///     let g = m.lock().unwrap();
///     std::future::ready(()).await;
///     drop(g);
/// });
/// ```
///
/// Soltar o `Rc` antes do `.await` resolve, e compila:
/// ```
/// use std::rc::Rc;
/// fn exige_send<F: std::future::Future + Send>(_: F) {}
/// exige_send(async {
///     {
///         let rc = Rc::new(1);
///         println!("{rc}");
///     }
///     std::future::ready(()).await;
/// });
/// ```
// </region>
pub mod send_atraves_do_await {}
