// SoC mínimo de pruebas: CPU auténtico + RAM + teclado UART + pantalla G4.
// No incluye audio, ADC, EEPROM ni Flash de los demás grupos.
module soc_teclado #(
    parameter T_BASE=200, UART_CLKS=234
)(input wire clk, resetn, uart_rx,
   output wire r1,g1,b1,r2,g2,b2,
   output wire [4:0] addr,
   output wire hub_clk,hub_lat,hub_oe);
    wire [31:0] mem_addr,mem_wdata,mem_rdata;
    wire [3:0] mem_wmask;
    wire mem_rstrb;
    wire rst=!resetn;
    FemtoRV32 #(.ADDR_WIDTH(24)) cpu(
        .clk(clk),.reset(resetn),.mem_addr(mem_addr),.mem_wdata(mem_wdata),
        .mem_wmask(mem_wmask),.mem_rdata(mem_rdata),.mem_rstrb(mem_rstrb),
        .mem_rbusy(1'b0),.mem_wbusy(1'b0));
    wire cs_ram=(mem_addr[31:15]==0);
    wire cs_keys=(mem_addr[31:16]==16'h0040);
    wire cs_fb=(mem_addr[31:16]==16'h0048);
    wire cs_ctrl=(mem_addr[31:16]==16'h004c);
    wire rd=resetn && mem_rstrb;
    wire wr=resetn && (mem_wmask==4'b1111);
    wire [31:0] ram_out,keys_out,display_out;
    ram memory(.clk(clk),.rd(rd && cs_ram),.wmask(mem_wmask & {4{cs_ram && resetn}}),
        .addr(mem_addr[14:2]),.wdata(mem_wdata),.rdata(ram_out));
    perip_teclado #(.UART_CLKS(UART_CLKS)) keyboard(
        .clk(clk),.rst(rst),.rx(uart_rx),.cs(cs_keys),.rd(rd),
        .addr(mem_addr[15:0]),.d_out(keys_out));
    perip_hub75 #(.T_BASE(T_BASE)) display(
        .clk(clk),.rst(rst),.cs_fb(cs_fb),.cs_ctrl(cs_ctrl),.rd(rd),.wr(wr),
        .addr(mem_addr[15:0]),.d_in(mem_wdata),.d_out(display_out),
        .r1(r1),.g1(g1),.b1(b1),.r2(r2),.g2(g2),.b2(b2),.hub_addr(addr),
        .hub_clk(hub_clk),.hub_lat(hub_lat),.hub_oe(hub_oe));
    // Etiqueta registrada en el mismo flanco que cada respuesta de lectura.
    // No se pierde el dato al cambiar la dirección después del pulso rd.
    reg [2:0] read_select;
    always @(posedge clk) begin
        if(rst) read_select<=0;
        else if(rd) read_select<={cs_ctrl,cs_keys,cs_ram};
    end
    assign mem_rdata=read_select[0]?ram_out:
                     read_select[1]?keys_out:
                     read_select[2]?display_out:32'b0;
endmodule
