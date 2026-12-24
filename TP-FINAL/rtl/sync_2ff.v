// =============================================================================
// MODULO: Sincronizador de 2 flip-flops (sync_2ff.v)
//
// ¿QUE HACE ESTE MODULO?
// Pasa una señal de 1 bit que viene de afuera (asincrónica respecto de clk)
// al dominio de clk. Se usa para la línea rx de la UART: la PC no conoce
// nuestro clock, así que rx puede cambiar justo en un flanco y dejar al
// flip-flop que la lee "indeciso" (metaestabilidad).
//
// ¿COMO LO RESUELVE?
// Dos flip-flops en fila: el primero (meta_reg) puede quedar metaestable,
// pero tiene un ciclo entero para estabilizarse antes de que el segundo
// (sync_reg) lo lea. La salida queda demorada 2 ciclos, despreciable frente
// a los 864 ciclos que dura un bit a 115200 baud.
//
// ASYNC_REG le avisa a Vivado que los dos registros forman un sincronizador:
// los ubica juntos en el mismo slice y no los optimiza.
//
// Antes este par de flip-flops estaba escrito dentro de TP2/rtl/top.v; se
// extrajo acá para no perderlo al reutilizar uart_rx en el TP final.
// =============================================================================

module sync_2ff #(
    parameter RESET_VALUE = 1'b1 // Valor en reset (1 = línea UART en reposo, no simula un start bit)
) (
    input  wire clk,    // Reloj del sistema (100 MHz)
    input  wire reset,  // Reset sincrónico: carga RESET_VALUE en los dos flip-flops
    input  wire i_data, // Señal asincrónica (ej. rx de la PC)
    output wire o_data  // Señal sincronizada con clk (2 ciclos de demora)
);

    // -------------------------------------------------------------------------
    // REGISTROS DEL SINCRONIZADOR
    // -------------------------------------------------------------------------
    (* ASYNC_REG = "TRUE" *) reg meta_reg; // Primer FF: puede quedar metaestable
    (* ASYNC_REG = "TRUE" *) reg sync_reg; // Segundo FF: ya estable, alineado con clk

    always @(posedge clk) begin
        if (reset) begin
            meta_reg <= RESET_VALUE;
            sync_reg <= RESET_VALUE;
        end else begin
            meta_reg <= i_data;
            sync_reg <= meta_reg;
        end
    end

    // -------------------------------------------------------------------------
    // SALIDA
    // -------------------------------------------------------------------------
    assign o_data = sync_reg;

endmodule
