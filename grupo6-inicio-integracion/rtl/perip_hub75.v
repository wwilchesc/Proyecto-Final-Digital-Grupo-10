// ============================================================================
// perip_hub75.v : periférico MMIO del panel HUB75 (Grupo 4 -> SoC Grupo 6)
// ----------------------------------------------------------------------------
// Mapa (dirección completa de 32 bits):
//   0x0048_0000 .. 0x0048_3FFC  FRAMEBUFFER  solo escritura, 1 palabra por píxel
//                               pixel = y*64 + x, dirección = base + 4*pixel
//                               bits [2:0] = color {R,G,B}; el resto se ignora.
//                               Lectura = 0 (no hay puerto de lectura para la CPU).
//   0x004C_0000                 CONTROL  reservado: lectura 0, escritura ignorada
//                               (pendiente del contrato de pantalla del Grupo 4).
//
// Bus: escritura con wr=1 y cs=1 en el flanco de subida (igual que perip_gpio).
// ============================================================================
module perip_hub75 (
    input  wire        clk,
    input  wire        reset,      // activo en alto
    input  wire [31:0] d_in,       // mem_wdata
    input  wire [31:0] addr,       // mem_addr
    input  wire        cs_fb,      // cs[7]: 0x0048_0000
    input  wire        wr,
    input  wire        rd,
    output reg  [31:0] d_out,      // lectura hacia el bus (siempre 0)

    // hacia hub75_panel
    output wire        fb_we,
    output wire [11:0] fb_wa,
    output wire [2:0]  fb_wd
);

    // Escritura de píxel: dirección alineada a palabra, índice = addr[13:2]
    assign fb_we = wr & cs_fb;
    assign fb_wa = addr[13:2];
    assign fb_wd = d_in[2:0];

    // La lectura siempre devuelve 0 (framebuffer y control)
    always @(posedge clk) begin
        if (reset) d_out <= 32'b0;
        else if (rd) d_out <= 32'b0;
    end

endmodule
