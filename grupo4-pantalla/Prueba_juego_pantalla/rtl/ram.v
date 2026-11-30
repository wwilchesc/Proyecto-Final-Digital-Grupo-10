// 32 KiB de programa/datos/pila. Accesos por byte en la RAM del CPU.
module ram(input wire clk, rd, input wire [3:0] wmask,
    input wire [12:0] addr, input wire [31:0] wdata, output reg [31:0] rdata);
    reg [31:0] mem[0:8191];
    initial $readmemh("build/firmware.hex",mem);
    always @(posedge clk) begin
        if(rd) rdata<=mem[addr];
        if(wmask[0]) mem[addr][7:0]<=wdata[7:0];
        if(wmask[1]) mem[addr][15:8]<=wdata[15:8];
        if(wmask[2]) mem[addr][23:16]<=wdata[23:16];
        if(wmask[3]) mem[addr][31:24]<=wdata[31:24];
    end
endmodule
