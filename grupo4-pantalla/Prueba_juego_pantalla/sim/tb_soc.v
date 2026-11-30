`timescale 1ns/1ps
// Prueba del CPU real ejecutando el firmware: primer menú, después tecla abajo.
module tb_soc;
    reg clk=0,resetn=0,rx=1;
    wire r1,g1,b1,r2,g2,b2,hub_clk,hub_lat,hub_oe;
    wire [4:0] addr;
    localparam N=16;
    always #5 clk=~clk;
    soc_teclado #(.T_BASE(8),.UART_CLKS(N)) dut(
        .clk(clk),.resetn(resetn),.uart_rx(rx),.r1(r1),.g1(g1),.b1(b1),
        .r2(r2),.g2(g2),.b2(b2),.addr(addr),.hub_clk(hub_clk),.hub_lat(hub_lat),.hub_oe(hub_oe));
    integer writes=0,published=0,changed=0,reads=0;
    reg [2:0] first_image[0:4095];
    reg saw_down=0;
    task send_byte(input [7:0] data);
        integer i;
        begin
            @(negedge clk); rx=0; repeat(N) @(negedge clk);
            for(i=0;i<8;i=i+1) begin rx=data[i]; repeat(N) @(negedge clk); end
            rx=1; repeat(N) @(negedge clk);
        end
    endtask
    always @(posedge clk) if(resetn) begin
        if(dut.display.we) begin
            if(dut.mem_addr!==32'h00480000+4*writes) $fatal(1,"Dirección inesperada %h (pixel %0d)",dut.mem_addr,writes);
            if(published==0) first_image[writes]=dut.mem_wdata[2:0];
            else if(published==1 && first_image[writes]!==dut.mem_wdata[2:0]) changed=changed+1;
            writes=writes+1;
        end
        if(dut.wr && dut.mem_addr==32'h004c0000 && dut.mem_wdata==3) begin
            if(writes!=4096) $fatal(1,"START con %0d escrituras",writes);
            writes=0; published=published+1;
            $display("CPU publicó cuadro %0d",published);
        end
        if(dut.rd && dut.mem_addr==32'h00400000) begin
            reads=reads+1;
            if(dut.keyboard.keys1[2]) saw_down=1;
        end
    end
    initial begin
        repeat(10) @(negedge clk); resetn=1;
        wait(published==1); @(negedge clk); wait(dut.display.done && !dut.display.busy);
        $display("Primer cuadro visible; enviando DOWN por UART");
        send_byte(8'h84); // J1 abajo; selecciona Snake desde PAC-MAN
        wait(published==2); @(negedge clk); wait(dut.display.done && !dut.display.busy);
        if(!saw_down || changed==0) $fatal(1,"No cambió el menú; down=%b changed=%0d",saw_down,changed);
        $display("PASS: CPU, UART, MMIO y doble buffer; %0d píxeles distintos, %0d lecturas teclado",changed,reads);
        $finish;
    end
    initial begin repeat(20000000) @(posedge clk); $fatal(1,"Timeout SoC; frames=%0d writes=%0d",published,writes); end
endmodule
