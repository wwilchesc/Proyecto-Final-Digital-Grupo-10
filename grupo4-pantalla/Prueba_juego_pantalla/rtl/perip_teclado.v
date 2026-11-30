// Entrada de prueba: el PC publica instantáneas del teclado, NO imágenes.
// Byte: 1, jugador, 0, botón, izquierda, abajo, derecha, arriba.
// MMIO 0x00400000: bits [4:0] J1, [9:5] J2. Lectura síncrona.
// MMIO 0x00400004: contador libre de ciclos de 32 bits (wrap natural).
module perip_teclado #(
    parameter UART_CLKS=234,
    parameter WATCHDOG=13_500_000
)(input wire clk, rst, rx, cs, rd,
   input wire [15:0] addr, output reg [31:0] d_out);
    wire valid; wire [7:0] data;
    uart_keyboard_rx #(.CLKS_PER_BIT(UART_CLKS)) receiver
        (.clk(clk),.rst(rst),.rx(rx),.valid(valid),.data(data));
    reg [4:0] held1,held2,pending1,pending2;
    reg [23:0] age;
    reg [31:0] cycles;
    wire valid_packet=valid && data[7] && !data[5];
    wire read_keys=cs && rd && (addr==16'h0000);
    wire [3:0] dir1=|held1[3:0] ? held1[3:0] : pending1[3:0];
    wire [3:0] dir2=|held2[3:0] ? held2[3:0] : pending2[3:0];
    wire [4:0] keys1={held1[4]|pending1[4],dir1};
    wire [4:0] keys2={held2[4]|pending2[4],dir2};
    always @(posedge clk) begin
        if(rst) begin
            held1<=0; held2<=0; pending1<=0; pending2<=0;
            age<=0; cycles<=0; d_out<=0;
        end else begin
            cycles<=cycles+1'b1;
            if(cs && rd) begin
                case(addr)
                    16'h0000: d_out<={22'b0,keys2,keys1};
                    16'h0004: d_out<=cycles;
                    default: d_out<=0;
                endcase
            end
            if(read_keys) begin pending1<=0; pending2<=0; end
            if(valid_packet) begin
                age<=0;
                if(data[6]) begin
                    held2<=data[4:0];
                    // Conservar pulsaciones breves hasta que las lea el CPU.
                    if ((|data[3:0]) && (data[3:0]!=held2[3:0])) pending2[3:0]<=data[3:0];
                    if(data[4] && !held2[4]) pending2[4]<=1;
                end else begin
                    held1<=data[4:0];
                    if ((|data[3:0]) && (data[3:0]!=held1[3:0])) pending1[3:0]<=data[3:0];
                    if(data[4] && !held1[4]) pending1[4]<=1;
                end
            end else if(age==WATCHDOG-1) begin
                held1<=0; held2<=0; pending1<=0; pending2<=0;
            end else age<=age+1'b1;
        end
    end
endmodule
