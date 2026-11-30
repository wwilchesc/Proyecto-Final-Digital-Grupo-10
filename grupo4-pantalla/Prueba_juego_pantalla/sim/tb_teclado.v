`timescale 1ns/1ps
module tb_teclado;
    reg clk=0,rst=1,rx=1,cs=0,rd=0;
    reg [15:0] addr=0;
    wire [31:0] d_out;
    localparam N=16;
    always #5 clk=~clk;
    perip_teclado #(.UART_CLKS(N),.WATCHDOG(2000)) dut(.clk(clk),.rst(rst),.rx(rx),.cs(cs),.rd(rd),.addr(addr),.d_out(d_out));
    task send_byte(input [7:0] data);
        integer i;
        begin
            @(negedge clk); rx=0; repeat(N) @(negedge clk);
            for(i=0;i<8;i=i+1) begin rx=data[i]; repeat(N) @(negedge clk); end
            rx=1; repeat(N) @(negedge clk);
        end
    endtask
    task check_keys(input [9:0] expected);
        begin
            @(negedge clk); cs=1; rd=1; addr=0;
            @(posedge clk); #1;
            if(d_out!=={22'b0,expected}) $fatal(1,"keys expected %h got %h",expected,d_out);
            @(negedge clk); cs=0; rd=0;
        end
    endtask
    initial begin
        repeat(5) @(negedge clk); rst=0;
        check_keys(0);
        send_byte(8'h82); send_byte(8'hc1); check_keys({5'b00001,5'b00010});
        send_byte(8'h80); send_byte(8'hc0); check_keys(0);
        send_byte(8'h90); send_byte(8'h80); // Enter breve entre dos lecturas
        check_keys({5'b0,5'b10000}); check_keys(0);
        send_byte(8'h84); send_byte(8'h80); // Down breve entre dos lecturas
        check_keys({5'b0,5'b00100}); check_keys(0);
        send_byte(8'hc8); repeat(2100) @(negedge clk); check_keys(0);
        $display("PASS: UART, dos jugadores, pulsaciones breves y watchdog"); $finish;
    end
    initial begin #1000000; $fatal(1,"timeout"); end
endmodule
