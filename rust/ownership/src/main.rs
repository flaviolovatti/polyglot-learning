// Demo de 02 (Rust): ownership, Send/Sync e o que continua sendo responsabilidade sua.
// Imprime cada afirmação e repete o bloco de veredictos no fim.
// Sai com código 1 se algum veredicto falhar.

use std::panic;

use ownership::borrow::{depois_de_liberar_funciona, segundo_emprestimo_recusado};
use ownership::deadlock::impasse_observado;
use ownership::futuro::{tamanho_com_buffer_solto, tamanho_com_buffer_vivo};
use ownership::poison::lock_envenenado_apos_panico;
use ownership::process_all;

fn linha(ok: bool, afirmacao: &str) -> String {
    if ok {
        format!("OK     {afirmacao}")
    } else {
        format!("FALHA  {afirmacao}")
    }
}

fn main() {
    let mut resultados: Vec<(bool, &str)> = Vec::new();
    let mut veredicto = |ok: bool, afirmacao: &'static str| {
        println!("{}", linha(ok, afirmacao));
        resultados.push((ok, afirmacao));
    };

    println!("== 1. Pool com Send e Sync");
    let quadrados = process_all((1..=12u64).collect(), 3, |n| n * n);
    veredicto(
        quadrados.iter().sum::<u64>() == 650,
        "process_all entrega todos os resultados de 3 workers",
    );

    println!("\n== 2. Empréstimo conferido em runtime (RefCell)");
    veredicto(
        segundo_emprestimo_recusado(),
        "segundo borrow_mut recusado em runtime, sem erro de compilação",
    );
    veredicto(
        depois_de_liberar_funciona(),
        "depois de liberar o primeiro empréstimo, a operação funciona",
    );

    println!("\n== 3. Mutex envenenado");
    // O pânico é de propósito: silenciamos a mensagem só durante este cenário.
    let hook = panic::take_hook();
    panic::set_hook(Box::new(|_| {}));
    let envenenado = lock_envenenado_apos_panico();
    panic::set_hook(hook);
    veredicto(
        envenenado,
        "lock fica envenenado quando a thread entra em pânico segurando o lock",
    );

    println!("\n== 4. Deadlock: o compilador não impede");
    veredicto(
        impasse_observado(),
        "ordem invertida de locks deixa as duas threads sem progresso",
    );

    println!("\n== 5. async é uma máquina de estados");
    veredicto(
        tamanho_com_buffer_vivo() >= 1024,
        "um buffer vivo através do .await vira parte do Future (1 KiB ou mais)",
    );
    veredicto(
        tamanho_com_buffer_solto() < 64,
        "solto antes do .await, o buffer não ocupa o Future",
    );

    println!("\n== Veredictos");
    let falhas = resultados.iter().filter(|(ok, _)| !ok).count();
    for (ok, afirmacao) in &resultados {
        println!("{}", linha(*ok, afirmacao));
    }
    if falhas > 0 {
        println!("resultado: FALHOU");
        std::process::exit(1);
    }
    println!("resultado: todos os veredictos conferem");
}
