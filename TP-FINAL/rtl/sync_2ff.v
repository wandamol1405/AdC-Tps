module sync_2ff (
    input clk,
    input reset,
    input i_data,
    output reg o_data
);

(* ASYNC_REG = "TRUE" *) reg rx_meta;
(* ASYNC_REG = "TRUE" *) reg rx_sync;

always @(posedge clk) begin
    if (reset) begin
        rx_meta <= 1'b1;
        rx_sync <= 1'b1;
    end else begin
        rx_meta <= i_data;      // Puede quedar metaestable
        rx_sync <= rx_meta; // Ya estable, alineado con clk
    end
end

assign o_data = rx_sync;

endmodule