// ============================================================================
// hub75_panel.v : controlador HUB75 64x64 para el SoC (Grupo 6)
// ----------------------------------------------------------------------------
// Basado en hub75_top.v del Grupo 4 (PRUEBA_2). Diferencias:
//   - el framebuffer se instancia aquí como hub75_fb (con puerto de escritura
//     para el bus), en lugar de framebuffer con INIT_FILE;
//   - no hay botón S1 de reset: el reset viene del SoC (resetn).
// Datapath y control son los del Grupo 4 sin cambios.
// ============================================================================
module hub75_panel #(
    parameter COLS      = 64,
    parameter HALF_ROWS = 32,
    parameter PLANES    = 8,
    parameter T_BASE    = 8,
    parameter TIMER_W   = 16
) (
    input  wire       clk,       // 27 MHz
    input  wire       rst,       // reset externo, activo en alto

    // escritura de píxeles desde el bus
    input  wire       fb_we,
    input  wire [11:0] fb_wa,
    input  wire [2:0]  fb_wd,

    // pines HUB75
    output wire       r1, g1, b1,
    output wire       r2, g2, b2,
    output wire [4:0] addr,
    output wire       hub_clk,
    output wire       hub_lat,
    output wire       hub_oe
);

    localparam CW = (COLS      > 1) ? $clog2(COLS)      : 1;   // 6
    localparam RW = (HALF_ROWS > 1) ? $clog2(HALF_ROWS) : 1;   // 5
    localparam PW = (PLANES    > 1) ? $clog2(PLANES)    : 1;   // 3
    localparam AW = 1 + RW + CW;                               // 12

    // Reset de encendido interno (15 ciclos)
    reg [3:0] por_cnt = 4'd0;
    wire      por     = ~&por_cnt;
    always @(posedge clk)
        if (por) por_cnt <= por_cnt + 4'd1;

    wire rst_i = rst | por;

    wire          load_rgb, inc_col, clr_col, inc_row, clr_row;
    wire          inc_plane, clr_plane, load_addr, clr_timer, inc_timer;
    wire          col_last, row_last, plane_last, timer_done;
    wire [AW-1:0] fb_addr_top, fb_addr_bot;
    wire [23:0]   pix_top, pix_bot;
    wire [RW-1:0] addr_dp;

    assign addr = addr_dp;

    hub75_fb #(
        .ADDR_W (AW)
    ) fb (
        .clk      (clk),
        .we       (fb_we),
        .wa       (fb_wa),
        .wd       (fb_wd),
        .addr_top (fb_addr_top),
        .addr_bot (fb_addr_bot),
        .pix_top  (pix_top),
        .pix_bot  (pix_bot)
    );

    hub75_datapath #(
        .COLS      (COLS),
        .HALF_ROWS (HALF_ROWS),
        .PLANES    (PLANES),
        .T_BASE    (T_BASE),
        .TIMER_W   (TIMER_W),
        .CW        (CW),
        .RW        (RW),
        .PW        (PW)
    ) datapath (
        .clk         (clk),
        .rst         (rst_i),
        .load_rgb    (load_rgb),
        .inc_col     (inc_col),
        .clr_col     (clr_col),
        .inc_row     (inc_row),
        .clr_row     (clr_row),
        .inc_plane   (inc_plane),
        .clr_plane   (clr_plane),
        .load_addr   (load_addr),
        .clr_timer   (clr_timer),
        .inc_timer   (inc_timer),
        .fb_addr_top (fb_addr_top),
        .fb_addr_bot (fb_addr_bot),
        .pix_top     (pix_top),
        .pix_bot     (pix_bot),
        .col_last    (col_last),
        .row_last    (row_last),
        .plane_last  (plane_last),
        .timer_done  (timer_done),
        .r1 (r1), .g1 (g1), .b1 (b1),
        .r2 (r2), .g2 (g2), .b2 (b2),
        .addr        (addr_dp)
    );

    hub75_control controller (
        .clk        (clk),
        .rst        (rst_i),
        .col_last   (col_last),
        .row_last   (row_last),
        .plane_last (plane_last),
        .timer_done (timer_done),
        .load_rgb   (load_rgb),
        .inc_col    (inc_col),
        .clr_col    (clr_col),
        .inc_row    (inc_row),
        .clr_row    (clr_row),
        .inc_plane  (inc_plane),
        .clr_plane  (clr_plane),
        .load_addr  (load_addr),
        .clr_timer  (clr_timer),
        .inc_timer  (inc_timer),
        .hub_clk    (hub_clk),
        .hub_lat    (hub_lat),
        .hub_oe     (hub_oe)
    );

endmodule
