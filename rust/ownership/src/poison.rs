//! Mutex envenenado: a thread que entra em pânico segurando o lock deixa o
//! estado possivelmente inconsistente, e o Rust marca o lock como envenenado.

use std::sync::{Arc, Mutex};
use std::thread;

// <region poison>
/// Uma thread entra em pânico com o lock travado. Devolve se a próxima tentativa
/// de lock vem marcada como envenenada.
pub fn lock_envenenado_apos_panico() -> bool {
    let m = Arc::new(Mutex::new(0));
    let m2 = Arc::clone(&m);
    let _ = thread::spawn(move || {
        let _guard = m2.lock().unwrap();
        panic!("falha no meio da atualização");
    })
    .join();
    m.lock().is_err()
}
// </region>
