// ============================================================================
// SOC_tb_juego.v : simulación del SoC de la consola (Grupo 6)
// ----------------------------------------------------------------------------
// Ejecuta firmware.hex (motor del Grupo 5 + main.c) y comprueba que el
// framebuffer HUB75 recibe escrituras por el bus y que la imagen no queda vacía.
//
//   +botones=N   pulsadores (bit0 = S1 = J1, bit1 = S2 = J2), N = 0..3
//   +ciclos=N    ciclos de reloj a simular (por defecto 2 000 000)
//
// Criterio de PASS: al menos un cuadro completo escrito (4096 escrituras) y
// al menos un píxel distinto de cero en el framebuffer.
// ============================================================================
`timescale 1ns/1ps

module SOC_tb_juego;

    reg         clk     = 1'b0;
    reg         resetn  = 1'b0;
    reg  [1:0]  botones = 2'b00;
    wire [5:0]  LEDS;
    reg         RXD     = 1'b1;
    wire        TXD;
    wire        hub_r1, hub_g1, hub_b1, hub_r2, hub_g2, hub_b2;
    wire [4:0]  hub_addr;
    wire        hub_clk, hub_lat, hub_oe;
    // Joystick: el ADC no se simula (MISO fijo en 0); SW sueltos (activos en bajo)
    wire        mcp_cs_n, mcp_sck, mcp_mosi;
    reg         mcp_miso = 1'b0;
    reg  [1:0]  joy_sw_n = 2'b11;

    // EEPROM I2C (Grupo 1): pull-ups de 4,7 kOhm de la placa; sin chip conectado
    wire i2c_scl, i2c_sda;
    pullup (i2c_scl);
    pullup (i2c_sda);

    integer bot    = 0;
    integer ciclos = 2000000;
    integer n_wr   = 0;
    integer nz     = 0;
    integer i;

    always #5 clk = ~clk;

    SOC uut (
        .clk     (clk),
        .resetn  (resetn),
        .botones (botones),
        .LEDS    (LEDS),
        .RXD     (RXD),
        .TXD     (TXD),
        .hub_r1  (hub_r1), .hub_g1 (hub_g1), .hub_b1 (hub_b1),
        .hub_r2  (hub_r2), .hub_g2 (hub_g2), .hub_b2 (hub_b2),
        .hub_addr(hub_addr),
        .hub_clk (hub_clk),
        .hub_lat (hub_lat),
        .hub_oe  (hub_oe),
        .mcp_cs_n(mcp_cs_n), .mcp_sck(mcp_sck), .mcp_mosi(mcp_mosi),
        .mcp_miso(mcp_miso), .joy_sw_n(joy_sw_n),
        .i2c_scl (i2c_scl), .i2c_sda (i2c_sda)
    );

    // Cuenta escrituras válidas al framebuffer
    always @(posedge clk)
        if (resetn && uut.fb_we) n_wr = n_wr + 1;

    initial begin
        if ($value$plusargs("botones=%d", bot))   ;
        if ($value$plusargs("ciclos=%d", ciclos)) ;
        botones = bot[1:0];

        repeat (20) @(posedge clk);
        resetn = 1'b1;

        repeat (ciclos) @(posedge clk);

        for (i = 0; i < 4096; i = i + 1)
            if (uut.panel.fb.mem[i] !== 4'd0 && uut.panel.fb.mem[i] !== 4'bxxxx)
                nz = nz + 1;

        $display("FRAMEBUFFER: escrituras = %0d, pixeles no negros = %0d / 4096", n_wr, nz);
        if (n_wr >= 4096 && nz > 0) $display("PASS");
        else                        $display("FAIL");
        $finish;
    end

endmodule
