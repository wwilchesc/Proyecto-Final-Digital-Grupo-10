// Receptor 8N1. Adaptado del receptor UART del prototipo de video G4:
// sincronizador, muestreo al centro del bit y registro de desplazamiento.
module uart_keyboard_rx #(
    parameter CLKS_PER_BIT = 234 // 27 MHz / 115200, redondeado
)(input wire clk, rst, rx, output reg valid, output reg [7:0] data);
    reg [1:0] sync;
    reg [1:0] state;
    reg [15:0] count;
    reg [2:0] bitn;
    reg [7:0] shift;
    localparam IDLE=2'd0, START=2'd1, DATA=2'd2, STOP=2'd3;
    always @(posedge clk) begin
        if (rst) begin
            sync<=2'b11; state<=IDLE; count<=0; bitn<=0;
            shift<=0; valid<=0; data<=0;
        end else begin
            sync<={sync[0],rx}; valid<=0;
            case(state)
                IDLE: if (!sync[1]) begin count<=CLKS_PER_BIT/2-1; state<=START; end
                START: if (count==0) begin
                    if (!sync[1]) begin count<=CLKS_PER_BIT-1; bitn<=0; state<=DATA; end
                    else state<=IDLE;
                end else count<=count-1'b1;
                DATA: if (count==0) begin
                    shift<={sync[1],shift[7:1]}; count<=CLKS_PER_BIT-1;
                    bitn<=bitn+1'b1; if (bitn==7) state<=STOP;
                end else count<=count-1'b1;
                STOP: if (count==0) begin
                    if (sync[1]) begin data<=shift; valid<=1; end
                    state<=IDLE;
                end else count<=count-1'b1;
                default: state<=IDLE;
            endcase
        end
    end
endmodule
