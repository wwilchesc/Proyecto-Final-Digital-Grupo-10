// ============================================================================
// SOC_tb_eeprom.v : prueba de los récords con la EEPROM 24LC256 conectada
// ----------------------------------------------------------------------------
// Usa el modelo de la EEPROM del Grupo 1 (grupo1-memoria-externa/sim/eeprom_model.v)
// en el bus I2C, con pull-ups. La EEPROM arranca con el récord de PAC-MAN = 0x1234
// (bytes 0x34, 0x12 en las direcciones 0 y 1).
// Criterio de PASS:
//   - el firmware lee los 4 bytes de récords al arrancar (4 lecturas de RX_DATA),
//   - la EEPROM responde (ACK) y su contenido no cambia al arrancar,
//   - el juego llega a dibujar un cuadro completo en el framebuffer.
// Uso: make sim-eeprom CICLOS=2000000
// ============================================================================
`timescale 1ns/1ps

module SOC_tb_eeprom;

    reg         clk     = 1'b0;
    reg         resetn  = 1'b0;
    wire [5:0]  LEDS;
    wire        TXD;
    wire        hub_r1, hub_g1, hub_b1, hub_r2, hub_g2, hub_b2;
    wire [4:0]  hub_addr;
    wire        hub_clk, hub_lat, hub_oe;
    wire        mcp_cs_n, mcp_sck, mcp_mosi;
    wire        audio_bclk, audio_lrck, audio_sdin;

    wire        i2c_scl, i2c_sda;
    pullup (i2c_scl);
    pullup (i2c_sda);

    integer ciclos = 2000000;
    integer n_wr   = 0;   // escrituras válidas al framebuffer
    integer n_rx   = 0;   // lecturas de RX_DATA de la EEPROM (0x0046_0008)

    always #5 clk = ~clk;

    eeprom_model #(.MEM_BYTES(32768)) ee (
        .scl(i2c_scl),
        .sda(i2c_sda)
    );

    SOC uut (
        .clk     (clk),
        .resetn  (resetn),
        .botones (2'b00),
        .LEDS    (LEDS),
        .RXD     (1'b1),
        .TXD     (TXD),
        .hub_r1  (hub_r1), .hub_g1 (hub_g1), .hub_b1 (hub_b1),
        .hub_r2  (hub_r2), .hub_g2 (hub_g2), .hub_b2 (hub_b2),
        .hub_addr(hub_addr),
        .hub_clk (hub_clk),
        .hub_lat (hub_lat),
        .hub_oe  (hub_oe),
        .mcp_cs_n(mcp_cs_n), .mcp_sck(mcp_sck), .mcp_mosi(mcp_mosi),
        .mcp_miso(1'b0), .joy_sw_n(2'b11),
        .audio_bclk(audio_bclk), .audio_lrck(audio_lrck), .audio_sdin(audio_sdin),
        .i2c_scl (i2c_scl), .i2c_sda (i2c_sda)
    );

    always @(posedge clk) begin
        if (resetn && uut.fb_we) n_wr = n_wr + 1;
        if (resetn && uut.mem_addr == 32'h00460008 && uut.mem_rstrb) n_rx = n_rx + 1;
    end

    initial begin
        if ($value$plusargs("ciclos=%d", ciclos)) ;
        ee.mem[0] = 8'h34;    // récord PAC-MAN = 0x1234 (little-endian)
        ee.mem[1] = 8'h12;
        repeat (20) @(posedge clk);
        resetn = 1'b1;
        repeat (ciclos) @(posedge clk);

        $display("EEPROM: lecturas RX = %0d, byte0 = %h, byte1 = %h", n_rx, ee.mem[0], ee.mem[1]);
        $display("FRAMEBUFFER: escrituras = %0d", n_wr);
        if (n_rx >= 4 && ee.mem[0] == 8'h34 && ee.mem[1] == 8'h12 && n_wr >= 4096)
            $display("PASS");
        else
            $display("FAIL");
        $finish;
    end

endmodule
