module top(input wire clk,s1,uart_rx,
    output wire r1,g1,b1,r2,g2,b2,
    output wire [4:0] addr,
    output wire hub_clk,hub_lat,hub_oe);
    reg [15:0] por=0;
    always @(posedge clk) begin
        if(!s1) por<=0;
        else if(!(&por)) por<=por+1'b1;
    end
    soc_teclado soc(.clk(clk),.resetn(&por),.uart_rx(uart_rx),
        .r1(r1),.g1(g1),.b1(b1),.r2(r2),.g2(g2),.b2(b2),.addr(addr),
        .hub_clk(hub_clk),.hub_lat(hub_lat),.hub_oe(hub_oe));
endmodule
