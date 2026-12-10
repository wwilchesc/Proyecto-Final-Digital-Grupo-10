// ============================================================================
// hub75_fb.v : framebuffer 64x64 con puerto de escritura del bus (Grupo 6)
// ----------------------------------------------------------------------------
// Origen: framebuffer.v del Grupo 4 (PRUEBA_2), con un puerto de escritura
// añadido para que el procesador FemtoRV32 dibuje por MMIO.
//
// - Cada píxel se guarda como índice de color de 3 bits {R,G,B} (formato
//   lógico del Grupo 5) en una palabra de 4 bits. Así cada copia del framebuffer
//   ocupa un único bloque BSRAM de la GW1N-9 (el RGB888 de 24 bits agotaba
//   las BSRAM del SoC). La expansión a RGB888 es lógica combinacional:
//   bit = 1 -> 0xFF, bit = 0 -> 0x00.
// - Dos lecturas síncronas para el barrido (mitad superior e inferior), con
//   latencia de 1 ciclo, igual que en el Grupo 4.
// - Una escritura síncrona desde el bus.
// - Organización de la dirección: pixel (x,y) -> y*64 + x (0..4095), misma
//   convención que el motor de juego del Grupo 5.
//   La mitad superior/inferior sale de {mitad, fila, columna} del Grupo 4.
// - Sin imagen inicial: la CPU limpia la pantalla al arrancar.
// ============================================================================
module hub75_fb #(
    parameter ADDR_W = 12                       // 2^12 = 4096 píxeles
) (
    input  wire              clk,
    // escritura desde el bus MMIO
    input  wire              we,
    input  wire [ADDR_W-1:0] wa,
    input  wire [2:0]        wd,                // índice de color {R,G,B}
    // lectura para el barrido
    input  wire [ADDR_W-1:0] addr_top,
    input  wire [ADDR_W-1:0] addr_bot,
    output wire [23:0]       pix_top,
    output wire [23:0]       pix_bot
);

    // Palabra de 4 bits: bit 3 sin uso (ancho de BSRAM)
    reg [3:0] mem [0:(1 << ADDR_W) - 1];
    reg [3:0] rd_top, rd_bot;

    always @(posedge clk) begin
        if (we) mem[wa] <= {1'b0, wd};
        rd_top <= mem[addr_top];
        rd_bot <= mem[addr_bot];
    end

    assign pix_top = {{8{rd_top[2]}}, {8{rd_top[1]}}, {8{rd_top[0]}}};
    assign pix_bot = {{8{rd_bot[2]}}, {8{rd_bot[1]}}, {8{rd_bot[0]}}};

endmodule
