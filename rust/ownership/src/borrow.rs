//! O empréstimo que o compilador não confere: `RefCell` checa em runtime.

use std::cell::RefCell;

// <region refcell>
/// Tenta um segundo empréstimo mutável enquanto o primeiro está vivo.
/// Devolve `true` se o runtime recusou (BorrowMutError), sem pânico.
pub fn segundo_emprestimo_recusado() -> bool {
    let celula = RefCell::new(0);
    let _primeiro = celula.borrow_mut();
    celula.try_borrow_mut().is_err()
}

/// Com o empréstimo liberado, a mesma operação funciona.
pub fn depois_de_liberar_funciona() -> bool {
    let celula = RefCell::new(0);
    {
        let mut v = celula.borrow_mut();
        *v += 1;
    }
    celula.try_borrow_mut().is_ok()
}
// </region>
