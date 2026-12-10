// ============================================================================
// top.v : envoltorio para la Tang Nano 9K (Grupo 6, consola integrada)
// ----------------------------------------------------------------------------
// - Reloj de 27 MHz (pin 52), sin PLL.
// - Botones S1 (pin 4) y S2 (pin 3): activos en bajo -> se invierten para que
//   el GPIO vea 1 cuando el botón está presionado.
// - LEDs (pines 10, 11, 13, 14, 15, 16): activos en bajo -> se invierten.
// - Panel HUB75 64x64 (pines en top.cst; el panel necesita 5 V y adaptación
//   de nivel, ver docs/documento-de-integracion.md).
// - Reset: de encendido (2^16 ciclos, ~2,4 ms a 27 MHz).
// ============================================================================
module top (
    input        clk,       // 27 MHz (pin 52)
    input  [1:0] btn,       // btn[0] = S1 (pin 4), btn[1] = S2 (pin 3); activos en bajo
    output [5:0] led,       // LEDs activos en bajo
    output       uart_tx,   // pin 17
    input        uart_rx,   // pin 18

    // HUB75 (ver top.cst)
    output       hub_r1, hub_g1, hub_b1,
    output       hub_r2, hub_g2, hub_b2,
    output [4:0] hub_addr,
    output       hub_clk,
    output       hub_lat,
    output       hub_oe,

    // Joystick MCP3008 (Grupo 2): ver top.cst
    output       mcp_cs_n,
    output       mcp_sck,
    output       mcp_mosi,
    input        mcp_miso,
    input  [1:0] joy_sw_n,   // activos en bajo, sin negar

    // Audio I2S (Grupo 3): ver top.cst
    output       audio_bclk,
    output       audio_lrck,
    output       audio_sdin,

    // EEPROM I2C 24LC256 (Grupo 1): bidireccional, ver top.cst (pines 31 y 32)
    inout        i2c_scl,
    inout        i2c_sda
);

    // Reset de encendido: resetn = 0 hasta que el contador se llene
    reg [15:0] rst_cnt = 16'd0;
    wire resetn = &rst_cnt;
    always @(posedge clk) begin
        if (!resetn) rst_cnt <= rst_cnt + 16'd1;
    end

    wire [5:0] leds_pos;

    SOC soc (
        .clk     (clk),
        .resetn  (resetn),
        .botones (~btn),        // 1 = presionado
        .LEDS    (leds_pos),
        .RXD     (uart_rx),
        .TXD     (uart_tx),
        .hub_r1  (hub_r1),
        .hub_g1  (hub_g1),
        .hub_b1  (hub_b1),
        .hub_r2  (hub_r2),
        .hub_g2  (hub_g2),
        .hub_b2  (hub_b2),
        .hub_addr(hub_addr),
        .hub_clk (hub_clk),
        .hub_lat (hub_lat),
        .hub_oe  (hub_oe),
        .mcp_cs_n(mcp_cs_n),
        .mcp_sck (mcp_sck),
        .mcp_mosi(mcp_mosi),
        .mcp_miso(mcp_miso),
        .joy_sw_n(joy_sw_n),
        .audio_bclk(audio_bclk),
        .audio_lrck(audio_lrck),
        .audio_sdin(audio_sdin),
        .i2c_scl(i2c_scl),
        .i2c_sda(i2c_sda)
    );

    assign led = ~leds_pos;     // LED encendido = 0 (activo en bajo)

endmodule
