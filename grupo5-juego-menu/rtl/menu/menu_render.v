// ============================================================================
// menu_render.v : barrido del menú al framebuffer 64x64 (Grupo 5)
// ----------------------------------------------------------------------------
// Recorre los 4096 píxeles cada cuadro y escribe el color de cada uno en el
// framebuffer (puerto de escritura de hub75_fb). Dirección = y*64 + x.
// Un cuadro completo = 4096 ciclos de reloj.
// ============================================================================
module menu_render (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       menu_col,
    input  wire [2:0] menu_row,
    input  wire       exit_selected,

    output wire       fb_we,
    output wire [11:0] fb_wa,
    output wire [2:0] fb_wd
);

    reg [11:0] idx;               // 0..4095
    wire [5:0] x = idx[5:0];
    wire [5:0] y = idx[11:6];
    wire [2:0] color;

    menu_pixel u_pix (
        .x(x),
        .y(y),
        .menu_col(menu_col),
        .menu_row(menu_row),
        .exit_selected(exit_selected),
        .color(color)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) idx <= 12'd0;
        else        idx <= idx + 12'd1;
    end

    assign fb_we = 1'b1;
    assign fb_wa = idx;
    assign fb_wd = color;

endmodule
