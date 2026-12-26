//! Um `async` é uma máquina de estados gerada pelo compilador: o que está vivo num `.await`
//! vira campo do `Future`. O tamanho do `Future` mostra isso sem precisar de executor.

// <region futuro_maquina>
/// Um buffer de 1 KiB vivo através do `.await`: o `Future` precisa guardá-lo.
pub fn tamanho_com_buffer_vivo() -> usize {
    let futuro = async {
        let buf = [7u8; 1024];
        std::future::ready(()).await;
        buf[0]
    };
    std::mem::size_of_val(&futuro)
}

/// O mesmo buffer, usado e solto antes do `.await`: só o resultado atravessa a pausa.
pub fn tamanho_com_buffer_solto() -> usize {
    let futuro = async {
        let x = {
            let buf = [7u8; 1024];
            buf[0]
        };
        std::future::ready(()).await;
        x
    };
    std::mem::size_of_val(&futuro)
}
// </region>
