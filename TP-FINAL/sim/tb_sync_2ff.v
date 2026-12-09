`timescale 1ns / 1ps

// =============================================================================
// TESTBENCH: tb_sync_2ff.v
//
// ¿QUE HACE ESTE TESTBENCH?
// Verifica el sincronizador de 2 flip-flops: valor de reset, demora de
// exactamente 2 ciclos y que un cambio de la entrada entre flancos (como
// llega rx desde la PC) también aparezca a la salida.
//
// CASOS QUE VERIFICA:
// - Caso 1: Durante y después del reset la salida vale RESET_VALUE (1).
// - Caso 2: Un 0 en la entrada aparece a la salida recién en el 2do flanco.
// - Caso 3: Un 1 en la entrada aparece a la salida recién en el 2do flanco.
// - Caso 4: Un cambio asincrónico (lejos del flanco) se ve a los 2 flancos.
// - Caso 5: Reset con la entrada en 0 vuelve la salida a 1.
// =============================================================================

module tb_sync_2ff;

    reg  clk;
    reg  reset;
    reg  i_data;
    wire o_data;

    integer errors;

    sync_2ff #(
        .RESET_VALUE(1'b1)
    ) dut (
        .clk(clk),
        .reset(reset),
        .i_data(i_data),
        .o_data(o_data)
    );

    // Reloj de 100 MHz
    always #5 clk = ~clk;

    // -------------------------------------------------------------------------
    // Tarea auxiliar: compara o_data contra lo esperado
    // -------------------------------------------------------------------------
    task check(
        input         expected,
        input [511:0] test_name
    );
        begin
            if (o_data === expected) begin
                $display("[OK]    %0s -> o_data=%b", test_name, o_data);
            end else begin
                $display("[ERROR] %0s -> se esperaba o_data=%b, se obtuvo %b",
                         test_name, expected, o_data);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        $display("==============================================");
        $display(" Testbench sync_2ff");
        $display("==============================================");

        errors = 0;
        clk    = 0;
        reset  = 1;
        i_data = 0;

        // Caso 1: reset
        @(posedge clk); #1;
        check(1'b1, "Caso 1a: durante el reset la salida vale 1");
        reset = 0;
        @(posedge clk); #1;
        check(1'b1, "Caso 1b: 1er flanco tras el reset, todavia 1");

        // Caso 2: 0 en la entrada (ya puesto desde antes del 1er flanco sin reset)
        @(posedge clk); #1;
        check(1'b0, "Caso 2: el 0 aparece en el 2do flanco");

        // Caso 3: 1 en la entrada, demora de 2 flancos
        i_data = 1;
        @(posedge clk); #1;
        check(1'b0, "Caso 3a: 1er flanco, la salida sigue en 0");
        @(posedge clk); #1;
        check(1'b1, "Caso 3b: 2do flanco, la salida pasa a 1");

        // Caso 4: cambio asincrónico a mitad de ciclo
        #3 i_data = 0;
        @(posedge clk); #1;
        check(1'b1, "Caso 4a: cambio asincronico, 1er flanco sigue en 1");
        @(posedge clk); #1;
        check(1'b0, "Caso 4b: cambio asincronico, 2do flanco pasa a 0");

        // Caso 5: reset con la entrada en 0
        reset = 1;
        @(posedge clk); #1;
        check(1'b1, "Caso 5: reset con entrada en 0 vuelve la salida a 1");
        reset = 0;

        $display("==============================================");
        if (errors == 0)
            $display(" RESULTADO: TODOS LOS CASOS PASARON");
        else
            $display(" RESULTADO: %0d ERROR(ES)", errors);
        $display("==============================================");
        $finish;
    end

endmodule
