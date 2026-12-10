// ============================================================================
// menu_test_top.v : prueba del menú 64x64 en la matriz HUB75 (Grupo 6)
// ----------------------------------------------------------------------------
// Une menu_render (Grupo 5) con hub75_panel (Grupo 4 + hub75_fb, Grupo 6).
// Reloj de 27 MHz del pin 52. S1 (pin 4) reinicia el dibujo (activo en bajo).
// Selección fija: CONFIG / JOY.
// ============================================================================
module menu_test_top (
    input  wire       clk,       // 27 MHz (pin 52)
    input  wire       s1,        // S1 (pin 4), 0 = pulsado

    output wire       r1, g1, b1,
    output wire       r2, g2, b2,
    output wire [4:0] addr,
    output wire       hub_clk,
    output wire       hub_lat,
    output wire       hub_oe
);

    // Reset de encendido (~15 ciclos) y reset por S1
    reg [3:0] por_cnt = 4'd0;
    wire      por_n   = &por_cnt;
    always @(posedge clk)
        if (!por_n) por_cnt <= por_cnt + 4'd1;

    wire rst_n = por_n & s1;

    wire        fb_we;
    wire [11:0] fb_wa;
    wire [2:0]  fb_wd;

    menu_render u_menu (
        .clk           (clk),
        .rst_n         (rst_n),
        .menu_col      (1'b0),
        .menu_row      (3'd0),
        .exit_selected (1'b0),
        .fb_we         (fb_we),
        .fb_wa         (fb_wa),
        .fb_wd         (fb_wd)
    );

    hub75_panel panel (
        .clk     (clk),
        .rst     (~rst_n),
        .fb_we   (fb_we),
        .fb_wa   (fb_wa),
        .fb_wd   (fb_wd),
        .r1      (r1),
        .g1      (g1),
        .b1      (b1),
        .r2      (r2),
        .g2      (g2),
        .b2      (b2),
        .addr    (addr),
        .hub_clk (hub_clk),
        .hub_lat (hub_lat),
        .hub_oe  (hub_oe)
    );

endmodule
