//! Deadlock por ordem invertida de locks. O compilador aceita; o programa trava.
//! Aqui a espera é limitada por um prazo para o teste poder observar o impasse.

use std::sync::{Arc, Barrier, Mutex, MutexGuard};
use std::thread;
use std::time::{Duration, Instant};

fn tentar_por(m: &Mutex<i32>, prazo: Duration) -> Option<MutexGuard<'_, i32>> {
    let fim = Instant::now() + prazo;
    loop {
        if let Ok(g) = m.try_lock() {
            return Some(g);
        }
        if Instant::now() >= fim {
            return None;
        }
        thread::sleep(Duration::from_millis(1));
    }
}

// <region impasse>
/// Duas threads pegam locks em ordens opostas. Devolve `true` se ambas ficaram
/// sem conseguir o segundo lock dentro do prazo (impasse observado).
///
/// As duas seguram o primeiro lock até que as duas tentativas terminem (segunda
/// barreira). Sem isso, uma thread soltaria o lock e a outra conseguiria pegá-lo.
pub fn impasse_observado() -> bool {
    let a = Arc::new(Mutex::new(0));
    let b = Arc::new(Mutex::new(0));
    let antes_de_tentar = Arc::new(Barrier::new(2));
    let depois_de_tentar = Arc::new(Barrier::new(2));

    let (a1, b1) = (Arc::clone(&a), Arc::clone(&b));
    let (ia, fa) = (Arc::clone(&antes_de_tentar), Arc::clone(&depois_de_tentar));
    let t1 = thread::spawn(move || {
        let _primeiro = a1.lock().unwrap();
        ia.wait();
        let conseguiu = tentar_por(&b1, Duration::from_millis(300)).is_some();
        fa.wait();
        conseguiu
    });

    let (a2, b2) = (Arc::clone(&a), Arc::clone(&b));
    let (ib, fb) = (Arc::clone(&antes_de_tentar), Arc::clone(&depois_de_tentar));
    let t2 = thread::spawn(move || {
        let _primeiro = b2.lock().unwrap();
        ib.wait();
        let conseguiu = tentar_por(&a2, Duration::from_millis(300)).is_some();
        fb.wait();
        conseguiu
    });

    let conseguiu1 = t1.join().unwrap();
    let conseguiu2 = t2.join().unwrap();
    !conseguiu1 && !conseguiu2
}
// </region>

#[cfg(test)]
mod tests {
    #[test]
    fn inverted_lock_order_deadlocks() {
        for _ in 0..3 {
            assert!(super::impasse_observado());
        }
    }
}
